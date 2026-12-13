import 'package:equatable/equatable.dart';

/// Estado dos 4 canais do módulo relé
class ActuatorModel extends Equatable {
  final bool lamp1On;
  final bool lamp2On;
  final bool fanOn;
  final bool motorOn;
  final DateTime? lastRotationAt;
  final int dailyRotationCount;
  final int totalRotationCount;
  final int lastRotationEpoch;    // segundos Unix da última rolagem (vindo do ESP32)
  final int incubationDay;
  final DateTime? lastUpdate;

  const ActuatorModel({
    this.lamp1On = false,
    this.lamp2On = false,
    this.fanOn = false,
    this.motorOn = false,
    this.lastRotationAt,
    this.dailyRotationCount = 0,
    this.totalRotationCount = 0,
    this.lastRotationEpoch = 0,
    this.incubationDay = 0,
    this.lastUpdate,
  });

  factory ActuatorModel.fromMap(Map<dynamic, dynamic> map) {
    return ActuatorModel(
      lamp1On: map['lamp1_on'] as bool? ?? false,
      lamp2On: map['lamp2_on'] as bool? ?? false,
      fanOn: map['fan_on'] as bool? ?? false,
      motorOn: map['motor_on'] as bool? ?? false,
      lastRotationAt: map['last_rotation_at'] != null
          ? DateTime.tryParse(map['last_rotation_at'] as String)
          : null,
      dailyRotationCount: (map['daily_rotation_count'] as num?)?.toInt() ?? 0,
      totalRotationCount: (map['total_rotation_count'] as num?)?.toInt() ?? 0,
      lastRotationEpoch:  (map['last_rotation_epoch']  as num?)?.toInt() ?? 0,
      incubationDay: ((map['incubation_day'] as num?)?.toInt() ?? 0).clamp(0, 23),
      lastUpdate: map['last_update'] != null
          ? DateTime.tryParse(map['last_update'] as String)
          : null,
    );
  }

  /// Verifica se o dispositivo está online (visto nos últimos 3 minutos).
  /// [lastUpdate] é atualizado sempre que o nó `/chocadeira/status` emite
  /// uma nova leitura do ESP32 (a cada 30 s).
  bool get isOnline {
    if (lastUpdate == null) return false;
    final diff = DateTime.now().difference(lastUpdate!);
    return diff.inSeconds < 180;
  }

  /// Indica se pelo menos uma lâmpada de aquecimento está acesa
  bool get anyLampOn => lamp1On || lamp2On;

  /// Rolagem está bloqueada (após dia 18 - trava no Dia 19)
  bool get isRotationLocked => incubationDay >= 19;

  /// Progresso do ciclo de 23 dias (0.0 a 1.0) — trava em 100% no limite do dia 23
  double get cycleProgress => (incubationDay.clamp(0, 23) / 23.0).clamp(0.0, 1.0);

  /// Horário da próxima rolagem programada (baseado no epoch da última + 8h)
  DateTime? get nextRotationAt {
    if (isRotationLocked) return null;
    if (lastRotationEpoch <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(lastRotationEpoch * 1000)
        .add(const Duration(hours: 8));
  }

  ActuatorModel copyWith({
    bool? lamp1On,
    bool? lamp2On,
    bool? fanOn,
    bool? motorOn,
    DateTime? lastRotationAt,
    int? dailyRotationCount,
    int? totalRotationCount,
    int? lastRotationEpoch,
    int? incubationDay,
    DateTime? lastUpdate,
  }) =>
      ActuatorModel(
        lamp1On: lamp1On ?? this.lamp1On,
        lamp2On: lamp2On ?? this.lamp2On,
        fanOn: fanOn ?? this.fanOn,
        motorOn: motorOn ?? this.motorOn,
        lastRotationAt: lastRotationAt ?? this.lastRotationAt,
        dailyRotationCount: dailyRotationCount ?? this.dailyRotationCount,
        totalRotationCount: totalRotationCount ?? this.totalRotationCount,
        lastRotationEpoch: lastRotationEpoch ?? this.lastRotationEpoch,
        incubationDay: (incubationDay ?? this.incubationDay).clamp(0, 23),
        lastUpdate: lastUpdate ?? this.lastUpdate,
      );

  @override
  List<Object?> get props => [
        lamp1On,
        lamp2On,
        fanOn,
        motorOn,
        lastRotationAt,
        dailyRotationCount,
        totalRotationCount,
        lastRotationEpoch,
        incubationDay,
        lastUpdate,
      ];

  static ActuatorModel get mock => ActuatorModel(
        lamp1On: true,
        lamp2On: false,
        fanOn: true,
        motorOn: false,
        lastRotationAt: DateTime.now().subtract(const Duration(hours: 2)),
        dailyRotationCount: 2,
        totalRotationCount: 8,
        lastRotationEpoch:
            (DateTime.now().subtract(const Duration(hours: 2)).millisecondsSinceEpoch ~/ 1000),
        incubationDay: 5,
        lastUpdate: DateTime.now().subtract(const Duration(seconds: 30)),
      );
}
