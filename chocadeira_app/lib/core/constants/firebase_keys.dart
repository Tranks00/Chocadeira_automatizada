/// Chaves e caminhos completos no Firebase Realtime Database
/// Todos os caminhos começam com /chocadeira/
class FirebaseKeys {
  FirebaseKeys._();

  static const String root      = 'chocadeira';

  // Caminhos completos dos nós (usados diretamente com .ref())
  static const String config    = 'chocadeira/config';
  static const String status    = 'chocadeira/status';
  static const String telemetry = 'chocadeira/telemetry';
  static const String camera    = 'chocadeira/camera';
  static const String alerts    = 'chocadeira/alerts';
  static const String photos    = 'chocadeira/photos';

  // Campos do nó config
  static const String tempMin            = 'temp_min';
  static const String tempMax            = 'temp_max';
  static const String humidityTarget     = 'humidity_target';
  static const String rotationInterval   = 'rotation_interval_hours';
  static const String incubationStart    = 'incubation_start_date';
  static const String rotationActive     = 'rotation_active';

  // Campos do nó status
  static const String lamp1On            = 'lamp1_on';
  static const String lamp2On            = 'lamp2_on';
  static const String fanOn              = 'fan_on';
  static const String motorOn            = 'motor_on';
  static const String lastRotationAt     = 'last_rotation_at';
  static const String dailyRotationCount = 'daily_rotation_count';
  static const String incubationDay      = 'incubation_day';
  static const String lastUpdate         = 'last_update';
  static const String temperature        = 'temperature';
  static const String humidity           = 'humidity';

  // Campos do nó telemetry (cada entrada é timestamp → dados)
  static const String timestamp          = 'timestamp';

  // Campos do nó camera
  static const String requestPhoto       = 'request_photo';
  static const String lastPhotoUrl       = 'last_photo_url';
  static const String lastPhotoTimestamp = 'last_photo_timestamp';

  // Campos do nó alerts
  static const String alertType          = 'type';
  static const String alertMessage       = 'message';
  static const String alertTimestamp     = 'timestamp';
  static const String alertResolved      = 'resolved';
}

/// Tipos de alerta gerados pelo ESP32 / sistema
class AlertType {
  static const String tempCritical   = 'TEMP_CRITICAL';
  static const String humidityLow    = 'HUMIDITY_LOW';
  static const String rotationSkip   = 'ROTATION_SKIP';
  static const String connectionLost = 'CONNECTION_LOST';
  static const String day19Alert     = 'DAY_19_ALERT';
}

