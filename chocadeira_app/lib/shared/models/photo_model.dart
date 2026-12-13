import 'package:equatable/equatable.dart';

/// Representa uma foto capturada pelo ESP32-CAM
class PhotoModel extends Equatable {
  final String firebaseKey;  // chave do nó no Firebase (para deletar)
  final String url;
  final DateTime timestamp;
  final int incubationDay;

  const PhotoModel({
    required this.firebaseKey,
    required this.url,
    required this.timestamp,
    required this.incubationDay,
  });

  factory PhotoModel.fromMap(String key, Map<dynamic, dynamic> map) {
    return PhotoModel(
      firebaseKey: key,
      url: map['url'] as String? ?? '',
      timestamp: map['timestamp'] != null
          ? DateTime.fromMillisecondsSinceEpoch((map['timestamp'] as num).toInt())
          : DateTime.now(),
      incubationDay: map['incubation_day'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toMap() => {
        'url': url,
        'timestamp': timestamp.millisecondsSinceEpoch,
        'incubation_day': incubationDay,
      };

  @override
  List<Object?> get props => [firebaseKey, url, timestamp, incubationDay];
}

/// Estado da câmera no Firebase
class CameraStateModel extends Equatable {
  final bool requestPhoto;
  final String? lastPhotoUrl;
  final DateTime? lastPhotoTimestamp;

  const CameraStateModel({
    this.requestPhoto = false,
    this.lastPhotoUrl,
    this.lastPhotoTimestamp,
  });

  factory CameraStateModel.fromMap(Map<dynamic, dynamic> map) {
    return CameraStateModel(
      requestPhoto: map['request_photo'] as bool? ?? false,
      lastPhotoUrl: map['last_photo_url'] as String?,
      lastPhotoTimestamp: map['last_photo_timestamp'] != null
          ? DateTime.fromMillisecondsSinceEpoch(
              map['last_photo_timestamp'] as int)
          : null,
    );
  }

  @override
  List<Object?> get props => [requestPhoto, lastPhotoUrl, lastPhotoTimestamp];
}

/// Alerta gerado pela chocadeira
class AlertModel extends Equatable {
  final String id;
  final String type;
  final String message;
  final DateTime timestamp;
  final bool resolved;

  const AlertModel({
    required this.id,
    required this.type,
    required this.message,
    required this.timestamp,
    this.resolved = false,
  });

  factory AlertModel.fromMap(String id, Map<dynamic, dynamic> map) {
    return AlertModel(
      id: id,
      type: map['type'] as String? ?? '',
      message: map['message'] as String? ?? '',
      timestamp: map['timestamp'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int)
          : DateTime.now(),
      resolved: map['resolved'] as bool? ?? false,
    );
  }

  @override
  List<Object?> get props => [id, type, message, timestamp, resolved];

  static List<AlertModel> get mockList => [
        AlertModel(
          id: '1',
          type: 'HUMIDITY_LOW',
          message: 'Umidade Baixa — Reabastecer bandeja com água',
          timestamp: DateTime.now().subtract(const Duration(hours: 1)),
          resolved: false,
        ),
        AlertModel(
          id: '2',
          type: 'TEMP_CRITICAL',
          message: 'Temperatura acima de 38°C detectada',
          timestamp: DateTime.now().subtract(const Duration(hours: 3)),
          resolved: true,
        ),
      ];
}
