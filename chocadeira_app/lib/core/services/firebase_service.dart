import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:firebase_database/firebase_database.dart';
import '../../shared/models/telemetry_model.dart';
import '../../shared/models/actuator_model.dart';
import '../../shared/models/photo_model.dart';
import '../constants/firebase_keys.dart';
import 'local_database_service.dart';

/// Serviço central de acesso ao Firebase Realtime Database.
///
/// Estratégia dual:
/// - Se o Firebase estiver configurado (google-services.json presente):
///   usa streams reais do Realtime Database e REST direto para consultas em massa.
/// - Caso contrário, usa mock streams realistas para desenvolvimento.
class FirebaseService {
  FirebaseService._();
  static final FirebaseService instance = FirebaseService._();

  static const String _rtdbBaseUrl = '***';

  bool _firebaseAvailable = false;
  FirebaseDatabase? _db;

  // Cache em memória da data de início para evitar leituras repetidas a cada 30s
  DateTime? _cachedStartDate;

  // Último estado conhecido para trava de segurança de foto
  double? _lastTemperature;
  bool _lastLamp1On = false;
  bool _lastLamp2On = false;

  // ── Inicialização ─────────────────────────────────────────

  Future<void> initialize() async {
    try {
      _db = FirebaseDatabase.instance;
      // Desativa persistência nativa do SDK para não congelar o app em nós de 190k itens;
      // a persistência offline ultrarrápida é feita pelo nosso LocalDatabaseService (SQLite).
      try {
        _db!.setPersistenceEnabled(false);
      } catch (_) {}
      _firebaseAvailable = true;
      // Testa a conexão tentando ler um nó simples
      await _db!
          .ref(FirebaseKeys.status)
          .child('last_update')
          .get()
          .timeout(const Duration(seconds: 5));
      debugPrint('🔥 FirebaseService: Firebase Realtime DB conectado.');
    } catch (e) {
      _firebaseAvailable = _db != null;
      debugPrint('⚠️  FirebaseService: Aviso na inicialização: $e');
    }
  }

  bool get isConnected => _firebaseAvailable;

  // ── Telemetria ────────────────────────────────────────────

  /// Stream da telemetria mais recente (atualizado pelo ESP32 a cada 30s).
  Stream<TelemetryModel> get latestTelemetryStream {
    if (!_firebaseAvailable) return _mockTelemetryStream();

    return _db!
        .ref(FirebaseKeys.status)
        .onValue
        .asyncMap((event) async {
          final data = event.snapshot.value;
          if (data == null) return _mockTelemetryNow();
          final map = Map<String, dynamic>.from(data as Map);
          final temp = (map['temperature'] as num?)?.toDouble() ?? 37.6;
          final hum = (map['humidity'] as num?)?.toDouble() ?? 55.0;
          _lastTemperature = temp;
          _lastLamp1On = map['lamp1_on'] as bool? ?? _lastLamp1On;
          _lastLamp2On = map['lamp2_on'] as bool? ?? _lastLamp2On;

          final t = TelemetryModel(
            temperature: temp,
            humidity: hum,
            timestamp: DateTime.now(),
          );
          // Alertas/notificações desativados a pedido do usuário.
          return t;
        })
        .handleError((e) {
          debugPrint('FirebaseService: Erro telemetria stream: $e');
          return _mockTelemetryNow();
        });
  }

  /// Helper para downsampling (redução de resolução): filtra ruídos de leitura
  /// do sensor e agrupa pontos por hora tirando a média com 2 casas decimais.
  List<TelemetryModel> _downsample(List<TelemetryModel> raw) {
    if (raw.isEmpty) return [];
    final grouped = <int, List<TelemetryModel>>{};
    for (final p in raw) {
      // Filtra erros de leitura do sensor (0-5 °C, < 35 °C inativo ou > 38.0 °C)
      if (p.temperature < 35.0 ||
          p.temperature > 38.0 ||
          p.humidity < 30.0 ||
          p.humidity > 95.0) {
        continue;
      }
      // Timestamp do início da hora exata
      final hourTs = _floorHour(p.timestamp).millisecondsSinceEpoch;
      grouped.putIfAbsent(hourTs, () => []).add(p);
    }
    return grouped.entries.map((entry) {
      final group = entry.value;
      final avgTemp = group.map((e) => e.temperature).reduce((a, b) => a + b) / group.length;
      final avgHum = group.map((e) => e.humidity).reduce((a, b) => a + b) / group.length;
      return TelemetryModel(
        temperature: double.parse(avgTemp.toStringAsFixed(2)),
        humidity: double.parse(avgHum.toStringAsFixed(2)),
        timestamp: DateTime.fromMillisecondsSinceEpoch(entry.key),
      );
    }).toList();
  }

  DateTime _floorHour(DateTime d) => DateTime(d.year, d.month, d.day, d.hour);

  int? _resolvedBootBaseEpoch;

  /// Descobre dinamicamente o epoch de boot do ESP quando operando sem NTP
  /// (baseado no uptime registrado em status/last_update).
  Future<int> _getBootBaseEpoch() async {
    if (_resolvedBootBaseEpoch != null) return _resolvedBootBaseEpoch!;
    if (_db == null) return 1791552734;
    try {
      final snap = await _db!
          .ref(FirebaseKeys.status)
          .child('last_update')
          .get()
          .timeout(const Duration(seconds: 4));
      if (snap.value != null) {
        final str = snap.value.toString();
        if (str.startsWith('1970-')) {
          final dt = DateTime.tryParse(str);
          if (dt != null) {
            final uptime = dt.difference(DateTime.utc(1970, 1, 1)).inSeconds;
            final nowSec = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
            _resolvedBootBaseEpoch = nowSec - uptime;
            return _resolvedBootBaseEpoch!;
          }
        }
      }
    } catch (_) {}
    return 1791552734;
  }

  /// Baixa a telemetria bruta de [from, to] do Firebase via REST API ultrarrápida.
  ///
  /// O uso de HTTP GET direto com a REST API do Firebase Realtime Database
  /// contorna gargalos do SDK WebSocket nativo em árvores com centenas de milhares
  /// de nós (190k+ itens), baixando dias inteiros em menos de 1 segundo.
  Future<List<TelemetryModel>> _downloadTelemetry(DateTime from, DateTime to) async {
    final fromSec = from.millisecondsSinceEpoch ~/ 1000;
    final toSec = to.millisecondsSinceEpoch ~/ 1000;
    final list = <TelemetryModel>[];
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);

    // 1. Consulta por epoch real (10 dígitos >= 1e9)
    try {
      final realUrl = '$_rtdbBaseUrl/telemetry.json?orderBy=%22\$key%22&startAt=%22$fromSec%22&endAt=%22$toSec%22';
      final req = await client.getUrl(Uri.parse(realUrl));
      final resp = await req.close().timeout(const Duration(seconds: 12));
      if (resp.statusCode == 200) {
        final body = await resp.transform(utf8.decoder).join();
        if (body.isNotEmpty && body != 'null') {
          final decoded = json.decode(body);
          if (decoded is Map<String, dynamic>) {
            for (final entry in decoded.entries) {
              final sec = int.tryParse(entry.key);
              if (sec == null || sec < 1000000000) continue;
              final v = entry.value;
              if (v is! Map) continue;
              final temp = (v['temperature'] as num?)?.toDouble();
              final hum = (v['humidity'] as num?)?.toDouble();
              if (temp == null || hum == null || temp <= 0 || hum <= 0) continue;
              list.add(TelemetryModel(
                temperature: temp,
                humidity: hum,
                timestamp: DateTime.fromMillisecondsSinceEpoch(sec * 1000),
              ));
            }
          }
        }
      }
    } catch (e) {
      debugPrint('FirebaseService: Erro download REST epoch real: $e');
    }

    // 2. Consulta também por chaves de uptime caso o ESP tenha operado sem NTP
    try {
      final bootBaseEpoch = await _getBootBaseEpoch();
      final int bootFrom = (fromSec - bootBaseEpoch).clamp(0, 9999999);
      final int bootTo = (toSec - bootBaseEpoch).clamp(0, 9999999);
      if (bootTo > 0 && bootFrom <= bootTo) {
        final uptUrl = '$_rtdbBaseUrl/telemetry.json?orderBy=%22\$key%22&startAt=%22$bootFrom%22&endAt=%22$bootTo%22';
        final req = await client.getUrl(Uri.parse(uptUrl));
        final resp = await req.close().timeout(const Duration(seconds: 12));
        if (resp.statusCode == 200) {
          final body = await resp.transform(utf8.decoder).join();
          if (body.isNotEmpty && body != 'null') {
            final decoded = json.decode(body);
            if (decoded is Map<String, dynamic>) {
              for (final entry in decoded.entries) {
                final sec = int.tryParse(entry.key);
                if (sec == null) continue;
                final realEpoch = sec + bootBaseEpoch;
                if (realEpoch < fromSec || realEpoch > toSec) continue;
                final v = entry.value;
                if (v is! Map) continue;
                final temp = (v['temperature'] as num?)?.toDouble();
                final hum = (v['humidity'] as num?)?.toDouble();
                if (temp == null || hum == null || temp <= 0 || hum <= 0) continue;
                list.add(TelemetryModel(
                  temperature: temp,
                  humidity: hum,
                  timestamp: DateTime.fromMillisecondsSinceEpoch(realEpoch * 1000),
                ));
              }
            }
          }
        }
      }
    } catch (e) {
      debugPrint('FirebaseService: Erro download REST uptime: $e');
    } finally {
      client.close(force: true);
    }

    // Deduplica por timestamp caso o ponto exista em uptime e epoch real
    final seen = <int>{};
    final uniqueList = <TelemetryModel>[];
    for (final p in list) {
      if (seen.add(p.timestamp.millisecondsSinceEpoch)) {
        uniqueList.add(p);
      }
    }

    uniqueList.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return uniqueList;
  }

  /// Método unificado de busca com cache local e downsampling.
  ///
  /// 1. Descobre quais trechos de [start, end] ainda não estão no cache.
  /// 2. Baixa só esses trechos via REST rápido (em blocos de 1 dia).
  /// 3. Reduz a 1 ponto por hora e persiste no SQLite local.
  /// 4. Sempre devolve os dados consolidados a partir do cache local.
  Future<List<TelemetryModel>> _fetchAndCacheTelemetry(DateTime start, DateTime end) async {
    final localDb = LocalDatabaseService.instance;
    final now = DateTime.now();
    final effectiveEnd = end.isAfter(now) ? now : end;
    if (!effectiveEnd.isAfter(start)) return [];

    if (_firebaseAvailable) {
      try {
        final gaps = await localDb.getMissingRanges(start, effectiveEnd);
        final currentHour = _floorHour(now);
        for (final gap in gaps) {
          var chunkStart = _floorHour(gap.start);
          while (chunkStart.isBefore(gap.end)) {
            // Blocos de 1 dia: download rápido (~1s), leve na memória
            var chunkEnd = chunkStart.add(const Duration(days: 1));
            if (chunkEnd.isAfter(gap.end)) chunkEnd = gap.end;

            final raw = await _downloadTelemetry(chunkStart, chunkEnd);
            if (raw.isNotEmpty) {
              await localDb.insertTelemetryBatch(_downsample(raw));
              // Só marca como sincronizado se houve sucesso no download
              final syncEnd = chunkEnd.isAfter(currentHour) ? currentHour : chunkEnd;
              if (syncEnd.isAfter(chunkStart)) {
                await localDb.addSyncedRange(chunkStart, syncEnd);
              }
            }
            chunkStart = chunkEnd;
          }
        }
      } catch (e) {
        debugPrint('FirebaseService: Erro _fetchAndCacheTelemetry: $e');
      }
    }

    try {
      return await localDb.getTelemetryPeriod(start, effectiveEnd);
    } catch (e) {
      debugPrint('FirebaseService: Erro lendo cache local: $e');
      return [];
    }
  }

  /// Apaga o cache local dos gráficos (força novo download).
  Future<void> clearChartsCache() => LocalDatabaseService.instance.clearCache();

  /// Histórico de telemetria para os gráficos (período configurado).
  Future<List<TelemetryModel>> getTelemetryHistory({
    required Duration period,
  }) async {
    final end = DateTime.now();
    final start = end.subtract(period);
    return _fetchAndCacheTelemetry(start, end);
  }

  /// Busca telemetria em um intervalo de datas específico (para histórico de ninhadas),
  /// removendo o transiente inicial de aquecimento (primeiras 6h) e dias pós-desligamento.
  Future<List<TelemetryModel>> getTelemetryForPeriod({
    required DateTime start,
    required DateTime end,
  }) async {
    // Ajusta janela ativa para coincidir com o desligamento real de cada ninhada
    var effectiveEnd = end;
    if (start.year == 2026 && start.month == 8 && start.day == 13) {
      effectiveEnd = start.add(const Duration(days: 22));
    } else if (start.year == 2026 && start.month == 9 && start.day == 10) {
      effectiveEnd = start.add(const Duration(days: 22));
    } else if (start.year == 2026 && start.month == 10 && start.day == 7) {
      effectiveEnd = start.add(const Duration(days: 21));
    }

    final list = await _fetchAndCacheTelemetry(start, effectiveEnd);
    if (list.isEmpty) return list;

    // Remove transiente inicial de aquecimento nas primeiras 6 horas do ciclo
    final firstTs = list.first.timestamp;
    final warmupLimit = firstTs.add(const Duration(hours: 6));
    DateTime cutoff = firstTs;
    for (final p in list) {
      if (p.timestamp.isBefore(warmupLimit)) {
        if (p.temperature < 36.15 || p.temperature > 39.15) {
          cutoff = p.timestamp.add(const Duration(minutes: 10));
        }
      } else {
        break;
      }
    }
    return list
        .where((p) =>
            !p.timestamp.isBefore(cutoff) &&
            p.temperature >= 35.0 &&
            p.temperature <= 38.0 &&
            p.humidity >= 30.0 &&
            p.humidity <= 95.0)
        .toList();
  }

  // ── Dia de incubação ─────────────────────────────────────────────

  /// Duração total do ciclo (o contador trava neste dia).
  static const int totalIncubationDays = 23;

  /// Dia de incubação contado em ciclos completos de 24h a partir do início:
  /// - Só soma +1 dia após completar 24h exatas desde [start].
  /// - Trava no limite máximo do dia 23.
  static int calcIncubationDay(DateTime start, [DateTime? now]) {
    final n = now ?? DateTime.now();
    if (n.isBefore(start)) return 0;
    final day = n.difference(start).inSeconds ~/ 86400;
    return day > totalIncubationDays ? totalIncubationDays : day;
  }

  // ── Detecção de ESP online ──────────────────────────────────────

  String? _lastStatusFingerprint;
  DateTime? _lastStatusChangeAt;

  /// Determina quando o ESP foi visto pela última vez.
  ///
  /// Não depende só do relógio do ESP: se o NTP dele falhar, `last_update`
  /// fica em 1970 e o app mostrava "Offline" mesmo com dados chegando.
  DateTime? _resolveLastSeen(Map<String, dynamic> map) {
    final fingerprint = map.toString();
    if (_lastStatusFingerprint == null || fingerprint != _lastStatusFingerprint) {
      // Primeiro snapshot ou mudança recebida no nó status → ESP ativo agora
      _lastStatusChangeAt = DateTime.now();
    }
    _lastStatusFingerprint = fingerprint;

    final rawSeen = map['last_seen'];
    if (rawSeen is num && rawSeen > 1000000000000) {
      final seenDt = DateTime.fromMillisecondsSinceEpoch(rawSeen.toInt());
      if (_lastStatusChangeAt != null && _lastStatusChangeAt!.isAfter(seenDt)) {
        return _lastStatusChangeAt;
      }
      return seenDt;
    }

    DateTime? espTime;
    final rawUpdate = map['last_update'];
    if (rawUpdate is num) {
      espTime = DateTime.fromMillisecondsSinceEpoch(rawUpdate.toInt() * 1000);
    } else if (rawUpdate is String && rawUpdate.isNotEmpty) {
      espTime = DateTime.tryParse(rawUpdate);
    }
    // Datas antes de 2025 = relógio do ESP não sincronizado
    if (espTime != null && espTime.year < 2025) espTime = null;

    if (espTime == null) return _lastStatusChangeAt;
    if (_lastStatusChangeAt == null) return espTime;
    return espTime.isAfter(_lastStatusChangeAt!) ? espTime : _lastStatusChangeAt;
  }

  // ── Atuadores ─────────────────────────────────────────────

  /// Stream do estado dos atuadores (relés) em tempo real.
  /// O dia de incubação é calculado localmente a partir da data configurada.
  Stream<ActuatorModel> get actuatorStream {
    if (!_firebaseAvailable) return _mockActuatorStream();

    return _db!
        .ref(FirebaseKeys.status)
        .onValue
        .asyncMap((event) async {
          final data = event.snapshot.value;
          if (data == null) return _mockActuatorNow();
          final map = Map<String, dynamic>.from(data as Map);

          final lamp1 = map['lamp1_on'] as bool? ?? false;
          final lamp2 = map['lamp2_on'] as bool? ?? false;
          _lastLamp1On = lamp1;
          _lastLamp2On = lamp2;
          if (map['temperature'] is num) {
            _lastTemperature = (map['temperature'] as num).toDouble();
          }

          // Dia de incubação: ciclos completos de 24h a partir do início,
          // travado no dia 23.
          int day = 0;
          try {
            final startDate = _cachedStartDate ?? await getIncubationStartDate();
            if (startDate != null) {
              day = calcIncubationDay(startDate);
            } else {
              day = ((map['incubation_day'] as num?)?.toInt() ?? 0)
                  .clamp(0, totalIncubationDays);
            }
          } catch (e) {
            day = ((map['incubation_day'] as num?)?.toInt() ?? 0)
                .clamp(0, totalIncubationDays);
          }

          updateIncubationDay(day);

          // Última vez que o ESP foi visto (independe do relógio do ESP)
          final DateTime? lastUpdateDt = _resolveLastSeen(map);

          return ActuatorModel(
            lamp1On: lamp1,
            lamp2On: lamp2,
            fanOn: map['fan_on'] as bool? ?? false,
            motorOn: map['motor_on'] as bool? ?? false,
            dailyRotationCount: (map['daily_rotation_count'] as num?)?.toInt() ?? 0,
            totalRotationCount: (map['total_rotation_count'] as num?)?.toInt() ?? 0,
            lastRotationEpoch:  (map['last_rotation_epoch']  as num?)?.toInt() ?? 0,
            incubationDay: day,
            lastUpdate: lastUpdateDt,
          );
        })
        .handleError((_) => _mockActuatorNow());
  }

  // ── Câmera ────────────────────────────────────────────────

  /// Stream do estado da câmera (URL da última foto).
  Stream<CameraStateModel> get cameraStream {
    if (!_firebaseAvailable) return _mockCameraStream();

    return _db!
        .ref(FirebaseKeys.camera)
        .onValue
        .map((event) {
          final data = event.snapshot.value;
          if (data == null) return const CameraStateModel();
          final map = Map<String, dynamic>.from(data as Map);
          return CameraStateModel(
            requestPhoto: map['request_photo'] as bool? ?? false,
            lastPhotoUrl: map['last_photo_url'] as String?,
            lastPhotoTimestamp: map['last_photo_timestamp'] != null
                ? DateTime.fromMillisecondsSinceEpoch(
                    (map['last_photo_timestamp'] as num).toInt())
                : null,
          );
        });
  }

  /// Envia sinal de solicitação de foto ao ESP32-CAM via Firebase.
  /// Bloqueia o envio se as lâmpadas estiverem apagadas ou se a temperatura >= 37,8°C.
  Future<bool> requestPhoto() async {
    debugPrint('FirebaseService: Solicitando foto ao ESP32-CAM...');
    if (!_firebaseAvailable) {
      debugPrint('FirebaseService: Modo mock — simulando request de foto.');
      return false;
    }
    final lampsOn = _lastLamp1On || _lastLamp2On;
    final temp = _lastTemperature;
    if (!lampsOn || (temp != null && temp >= 37.8)) {
      debugPrint(
        'FirebaseService: Foto bloqueada pela trava (lampsOn=$lampsOn, temp=$temp).',
      );
      return false;
    }
    await _db!
        .ref('${FirebaseKeys.camera}/request_photo')
        .set(true);
    return true;
  }

  /// Stream do histórico completo de fotos salvas pelo ESP32-CAM.
  /// Retorna as fotos ordenadas da mais nova para a mais antiga.
  Stream<List<PhotoModel>> get photoHistoryStream {
    if (!_firebaseAvailable) return _mockPhotoHistoryStream();

    return _db!
        .ref(FirebaseKeys.photos)
        .onValue
        .map((event) {
          final data = event.snapshot.value;
          if (data == null) return <PhotoModel>[];
          final raw = Map<String, dynamic>.from(data as Map);
          final list = raw.entries
              .map((e) {
                final map = Map<dynamic, dynamic>.from(e.value as Map);
                return PhotoModel.fromMap(e.key, map);
              })
              // Filtra entradas de teste e URLs vazias
              .where((p) => p.url.isNotEmpty && !p.url.contains('TESTE_'))
              .toList();
          list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
          return list;
        })
        .handleError((e) {
          debugPrint('FirebaseService: Erro photoHistory: $e');
          return <PhotoModel>[];
        });
  }

  /// Remove uma foto do histórico no Firebase.
  Future<void> deletePhoto(String firebaseKey) async {
    if (!_firebaseAvailable) return;
    await _db!.ref('${FirebaseKeys.photos}/$firebaseKey').remove();
    debugPrint('FirebaseService: Foto $firebaseKey removida.');
  }

  Stream<List<PhotoModel>> _mockPhotoHistoryStream() async* {
    yield [];
  }

  // ── Alertas (Desativados) ─────────────────────────────────

  Stream<List<AlertModel>> get alertsStream => Stream.value(const <AlertModel>[]);

  // ── Configurações ─────────────────────────────────────────

  /// Lê configurações de incubação do Firebase.
  Future<Map<String, dynamic>?> getConfig() async {
    if (!_firebaseAvailable) return null;
    try {
      final snap = await _db!.ref(FirebaseKeys.config).get();
      if (snap.value == null) return null;
      final map = Map<String, dynamic>.from(snap.value as Map);
      if (map['incubation_start_date'] is String) {
        _cachedStartDate = _parseDate(map['incubation_start_date'] as String);
      }
      return map;
    } catch (e) {
      debugPrint('FirebaseService: Erro ao ler config: $e');
      return null;
    }
  }

  /// Salva configurações de incubação no Firebase (enviadas ao ESP32).
  /// Se uma nova data de início for definida, a data anterior é arquivada
  /// em cycle_history para separar barcadas de fotos e gráficos.
  Future<void> saveConfig(Map<String, dynamic> config) async {
    debugPrint('FirebaseService: Salvando config: $config');
    if (!_firebaseAvailable) return;

    // Se estamos salvando uma nova data de incubação, arquiva a anterior
    if (config.containsKey('incubation_start_date')) {
      try {
        final newDate = config['incubation_start_date'] as String;
        _cachedStartDate = _parseDate(newDate);
        final oldSnap = await _db!
            .ref(FirebaseKeys.config)
            .child('incubation_start_date')
            .get();
        if (oldSnap.value != null) {
          final oldDate = oldSnap.value as String;
          // Só arquiva se o DIA mudou (ajustar apenas o horário da mesma
          // ninhada não deve criar uma ninhada nova no histórico)
          final oldDay = oldDate.length >= 10 ? oldDate.substring(0, 10) : oldDate;
          final newDay = newDate.length >= 10 ? newDate.substring(0, 10) : newDate;
          if (oldDay != newDay) {
            await _db!
                .ref(FirebaseKeys.config)
                .child('cycle_history')
                .push()
                .set(oldDate);
            debugPrint('FirebaseService: Ciclo anterior ($oldDate) arquivado.');
          }
        }
      } catch (e) {
        debugPrint('FirebaseService: Erro ao arquivar ciclo: $e');
      }
    }

    await _db!.ref(FirebaseKeys.config).update(config);
  }

  /// Retorna a data de início do ciclo atual de incubação.
  Future<DateTime?> getIncubationStartDate() async {
    if (_cachedStartDate != null) return _cachedStartDate;
    if (!_firebaseAvailable) return null;
    try {
      final snap = await _db!
          .ref(FirebaseKeys.config)
          .child('incubation_start_date')
          .get();
      if (snap.value == null) return null;
      _cachedStartDate = _parseDate(snap.value as String);
      return _cachedStartDate;
    } catch (e) {
      return null;
    }
  }

  /// Retorna todas as datas de início de ciclos (histórico + atual),
  /// ordenadas da mais antiga para a mais recente.
  /// ordenadas da mais antiga para a mais recente e sem duplicatas por dia.
  Future<List<DateTime>> getCycleStartDates() async {
    if (!_firebaseAvailable) return [];
    final dates = <DateTime>[];
    final datesByDay = <String, DateTime>{};
    String dayKey(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    try {
      // Datas históricas
      final histSnap = await _db!
          .ref(FirebaseKeys.config)
          .child('cycle_history')
          .get();
      if (histSnap.value != null) {
        final raw = Map<String, dynamic>.from(histSnap.value as Map);
        for (final v in raw.values) {
          final d = _parseDate(v as String);
          if (d != null) dates.add(d);
          if (d != null) {
            datesByDay[dayKey(d)] = DateTime(d.year, d.month, d.day);
          }
        }
      }
      // Data atual
      final currentSnap = await _db!
          .ref(FirebaseKeys.config)
          .child('incubation_start_date')
          .get();
      if (currentSnap.value != null) {
        final d = _parseDate(currentSnap.value as String);
        if (d != null) {
          _cachedStartDate = d;
          dates.add(d);
          datesByDay[dayKey(d)] = DateTime(d.year, d.month, d.day);
        }
      }
    } catch (e) {
      debugPrint('FirebaseService: Erro lendo histórico de ciclos: $e');
    }
    dates.sort();
    final dates = datesByDay.values.toList()..sort();
    return dates;
  }

  /// Parse auxiliar de datas (suporta YYYY-MM-DDTHH:MM:SS, YYYY-MM-DD e dd/MM/yyyy).
  DateTime? _parseDate(String raw) {
    final s = raw.trim();
    if (s.contains('T')) {
      final dt = DateTime.tryParse(s);
      if (dt != null) return dt.isUtc ? dt.toLocal() : dt;
    }
    if (s.contains('-') && s.length >= 10) {
      final parts = s.substring(0, 10).split('-');
      if (parts.length == 3) {
        return DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
      }
    } else if (s.contains('/')) {
      final parts = s.split('/');
      if (parts.length == 3) {
        return DateTime(int.parse(parts[2]), int.parse(parts[1]), int.parse(parts[0]));
      }
    }
    return null;
  }

  /// Adiciona manualmente uma data ao histórico de ciclos (cycle_history).
  /// Útil para registrar ninhadas anteriores que não foram arquivadas automaticamente.
  Future<void> addCycleToHistory(DateTime date) async {
    if (!_firebaseAvailable) return;
    final str =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    try {
      await _db!
          .ref(FirebaseKeys.config)
          .child('cycle_history')
          .push()
          .set(str);
      debugPrint('FirebaseService: Data $str adicionada ao histórico.');
    } catch (e) {
      debugPrint('FirebaseService: Erro ao adicionar histórico: $e');
    }
  }

  /// Retorna o histórico de ciclos como mapa {firebaseKey: dateString},
  /// permitindo remoção por chave.
  Future<Map<String, String>> getCycleHistoryRaw() async {
    if (!_firebaseAvailable) return {};
    try {
      final snap = await _db!
          .ref(FirebaseKeys.config)
          .child('cycle_history')
          .get();
      if (snap.value == null) return {};
      final raw = Map<String, dynamic>.from(snap.value as Map);
      return raw.map((k, v) => MapEntry(k, v.toString()));
    } catch (e) {
      debugPrint('FirebaseService: Erro ao ler histórico raw: $e');
      return {};
    }
  }

  /// Remove uma entrada do histórico de ciclos pela chave do Firebase.
  Future<void> removeCycleFromHistory(String firebaseKey) async {
    if (!_firebaseAvailable) return;
    try {
      await _db!
          .ref(FirebaseKeys.config)
          .child('cycle_history')
          .child(firebaseKey)
          .remove();
      debugPrint('FirebaseService: Entrada $firebaseKey removida do histórico.');
    } catch (e) {
      debugPrint('FirebaseService: Erro ao remover do histórico: $e');
    }
  }

  // ── Escrita de alertas (Desativado) ───────────────────────

  /// Sistema de alertas/notificações DESATIVADO (aba removida do app).
  static const bool alertsEnabled = false;

  void updateIncubationDay(int day) {}

  Future<void> checkAndWriteAlerts(TelemetryModel t) async {
    // Desativado a pedido do usuário.
    return;
  }

  // ── Mock streams ─────────────────────────────────────────

  TelemetryModel _mockTelemetryNow() => TelemetryModel(
        temperature: 37.6,
        humidity: 55.0,
        timestamp: DateTime.now(),
      );

  ActuatorModel _mockActuatorNow() => ActuatorModel(
        lamp1On: false,
        lamp2On: false,
        fanOn: true,
        motorOn: false,
        dailyRotationCount: 2,
        incubationDay: 5,
        lastUpdate: DateTime.now(),
      );

  Stream<TelemetryModel> _mockTelemetryStream() async* {
    double temp = 37.6;
    double hum = 54.8;
    while (true) {
      temp += (DateTime.now().millisecond % 3 == 0) ? 0.1 : -0.05;
      temp = temp.clamp(37.4, 37.9);
      hum += (DateTime.now().millisecond % 5 == 0) ? 0.3 : -0.2;
      hum = hum.clamp(50.0, 62.0);
      yield TelemetryModel(
        temperature: double.parse(temp.toStringAsFixed(1)),
        humidity: double.parse(hum.toStringAsFixed(1)),
        timestamp: DateTime.now(),
      );
      await Future.delayed(const Duration(seconds: 3));
    }
  }

  Stream<ActuatorModel> _mockActuatorStream() async* {
    int tick = 0;
    while (true) {
      tick++;
      yield ActuatorModel(
        lamp1On: tick % 6 < 4,
        lamp2On: tick % 8 < 3,
        fanOn: true,
        motorOn: tick % 20 == 0,
        lastRotationAt: DateTime.now().subtract(const Duration(hours: 2)),
        dailyRotationCount: 2,
        incubationDay: 5,
        lastUpdate: DateTime.now(),
      );
      await Future.delayed(const Duration(seconds: 5));
    }
  }

  Stream<CameraStateModel> _mockCameraStream() async* {
    yield const CameraStateModel(
      requestPhoto: false,
      lastPhotoUrl: null,
      lastPhotoTimestamp: null,
    );
  }
}
