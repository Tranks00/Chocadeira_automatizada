import 'package:equatable/equatable.dart';

/// Representa uma leitura de telemetria do sensor DHT22
class TelemetryModel extends Equatable {
  final double temperature;
  final double humidity;
  final DateTime timestamp;

  const TelemetryModel({
    required this.temperature,
    required this.humidity,
    required this.timestamp,
  });

  factory TelemetryModel.fromMap(Map<dynamic, dynamic> map) {
    return TelemetryModel(
      temperature: (map['temperature'] as num?)?.toDouble() ?? 0.0,
      humidity: (map['humidity'] as num?)?.toDouble() ?? 0.0,
      timestamp: map['timestamp'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int)
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
        'temperature': temperature,
        'humidity': humidity,
        'timestamp': timestamp.millisecondsSinceEpoch,
      };

  /// Verifica se a temperatura está dentro da faixa ideal
  bool get isTemperatureIdeal => temperature >= 37.5 && temperature <= 37.8;

  /// Verifica se a umidade está dentro da faixa ideal
  bool get isHumidityIdeal => humidity >= 50 && humidity <= 60;

  TelemetryModel copyWith({
    double? temperature,
    double? humidity,
    DateTime? timestamp,
  }) =>
      TelemetryModel(
        temperature: temperature ?? this.temperature,
        humidity: humidity ?? this.humidity,
        timestamp: timestamp ?? this.timestamp,
      );

  @override
  List<Object?> get props => [temperature, humidity, timestamp];

  // Dado de exemplo para desenvolvimento sem Firebase
  static TelemetryModel get mock => TelemetryModel(
        temperature: 37.6,
        humidity: 54.8,
        timestamp: DateTime.now(),
      );
}
