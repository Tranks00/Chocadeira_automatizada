import 'dart:async';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import '../../shared/models/telemetry_model.dart';

/// Intervalo de tempo [start, end] já sincronizado do Firebase para o cache.
class SyncedRange {
  final DateTime start;
  final DateTime end;
  const SyncedRange(this.start, this.end);
}

/// Cache local (SQLite) dos gráficos.
///
/// - `telemetry`: pontos já reduzidos (1 média por hora).
/// - `synced_ranges`: quais períodos já foram baixados do Firebase.
///   Assim o app sabe exatamente o que falta baixar, mesmo quando o
///   usuário alterna entre 24h / 7 dias / 23 dias / ninhadas passadas.
class LocalDatabaseService {
  static final LocalDatabaseService instance = LocalDatabaseService._init();
  static Database? _database;

  LocalDatabaseService._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('chocadeira_cache.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getApplicationDocumentsDirectory();
    final path = join(dbPath.path, filePath);

    return await openDatabase(
      path,
      // v7: limpeza de ruídos de sensor e precisão de 2 casas no downsampling
      version: 7,
      onCreate: _createDB,
      onUpgrade: (db, oldVersion, newVersion) async {
        await db.execute('DROP TABLE IF EXISTS telemetry');
        await db.execute('DROP TABLE IF EXISTS synced_ranges');
        await _createDB(db, newVersion);
      },
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
CREATE TABLE telemetry (
  timestamp INTEGER PRIMARY KEY,
  temperature REAL NOT NULL,
  humidity REAL NOT NULL
)
''');
    await db.execute('''
CREATE TABLE synced_ranges (
  start_ms INTEGER NOT NULL,
  end_ms INTEGER NOT NULL
)
''');
  }

  // Fila de escrita para evitar conflitos de lock no SQLite
  Future<void> _writeLock = Future.value();

  Future<T> _synchronizedWrite<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _writeLock = _writeLock.then((_) async {
      try {
        final res = await action();
        completer.complete(res);
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  /// Insere múltiplos pontos já reduzidos (downsampled) no banco.
  /// Se já existir um timestamp igual, ele substitui (ConflictAlgorithm.replace).
  Future<void> insertTelemetryBatch(List<TelemetryModel> data) =>
      _synchronizedWrite(() async {
        if (data.isEmpty) return;
        final db = await instance.database;
        final batch = db.batch();

        for (final point in data) {
          batch.insert(
            'telemetry',
            {
              'timestamp': point.timestamp.millisecondsSinceEpoch,
              'temperature': point.temperature,
              'humidity': point.humidity,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        await batch.commit(noResult: true);
      });

  /// Retorna os pontos de telemetria dentro de um período específico
  Future<List<TelemetryModel>> getTelemetryPeriod(DateTime start, DateTime end) async {
    final db = await instance.database;
    final result = await db.query(
      'telemetry',
      where: 'timestamp >= ? AND timestamp <= ?',
      whereArgs: [start.millisecondsSinceEpoch, end.millisecondsSinceEpoch],
      orderBy: 'timestamp ASC',
    );

    return result.map((map) {
      return TelemetryModel(
        timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int),
        temperature: (map['temperature'] as num).toDouble(),
        humidity: (map['humidity'] as num).toDouble(),
      );
    }).toList();
  }

  // ── Controle de períodos sincronizados ────────────────────

  Future<List<SyncedRange>> _getSyncedRanges(DatabaseExecutor db) async {
    final rows = await db.query('synced_ranges', orderBy: 'start_ms ASC');
    return rows
        .map((r) => SyncedRange(
              DateTime.fromMillisecondsSinceEpoch(r['start_ms'] as int),
              DateTime.fromMillisecondsSinceEpoch(r['end_ms'] as int),
            ))
        .toList();
  }

  /// Retorna os trechos de [start, end] que AINDA NÃO foram baixados.
  Future<List<SyncedRange>> getMissingRanges(DateTime start, DateTime end) async {
    final db = await instance.database;
    final ranges = await _getSyncedRanges(db);

    final missing = <SyncedRange>[];
    var cursor = start;
    for (final r in ranges) {
      if (!cursor.isBefore(end)) break;
      if (!r.end.isAfter(cursor)) continue;       // termina antes do cursor
      if (r.start.isAfter(cursor)) {
        final gapEnd = r.start.isBefore(end) ? r.start : end;
        missing.add(SyncedRange(cursor, gapEnd));
      }
      if (r.end.isAfter(cursor)) cursor = r.end;
    }
    if (cursor.isBefore(end)) missing.add(SyncedRange(cursor, end));
    return missing;
  }

  /// Marca [start, end] como sincronizado, unindo com períodos vizinhos.
  Future<void> addSyncedRange(DateTime start, DateTime end) =>
      _synchronizedWrite(() async {
        if (!end.isAfter(start)) return;
        final db = await instance.database;
        await db.transaction((txn) async {
          final ranges = await _getSyncedRanges(txn)..add(SyncedRange(start, end));
          ranges.sort((a, b) => a.start.compareTo(b.start));

          final merged = <SyncedRange>[];
          for (final r in ranges) {
            if (merged.isNotEmpty && !r.start.isAfter(merged.last.end)) {
              final last = merged.removeLast();
              merged.add(SyncedRange(
                last.start,
                r.end.isAfter(last.end) ? r.end : last.end,
              ));
            } else {
              merged.add(r);
            }
          }

          await txn.delete('synced_ranges');
          for (final r in merged) {
            await txn.insert('synced_ranges', {
              'start_ms': r.start.millisecondsSinceEpoch,
              'end_ms': r.end.millisecondsSinceEpoch,
            });
          }
        });
      });

  /// Apaga todo o cache (usado no "puxar para atualizar" dos gráficos).
  Future<void> clearCache() => _synchronizedWrite(() async {
        final db = await instance.database;
        await db.delete('telemetry');
        await db.delete('synced_ranges');
      });
}
