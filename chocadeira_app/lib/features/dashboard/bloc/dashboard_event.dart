import 'package:equatable/equatable.dart';
import '../../../shared/models/telemetry_model.dart';
import '../../../shared/models/actuator_model.dart';
import '../../../shared/models/photo_model.dart';

abstract class DashboardEvent extends Equatable {
  const DashboardEvent();
  @override
  List<Object?> get props => [];
}

class DashboardStarted extends DashboardEvent {
  const DashboardStarted();
}

class DashboardTelemetryUpdated extends DashboardEvent {
  final TelemetryModel telemetry;
  const DashboardTelemetryUpdated(this.telemetry);
  @override
  List<Object?> get props => [telemetry];
}

class DashboardActuatorUpdated extends DashboardEvent {
  final ActuatorModel actuator;
  const DashboardActuatorUpdated(this.actuator);
  @override
  List<Object?> get props => [actuator];
}

class DashboardCameraUpdated extends DashboardEvent {
  final CameraStateModel cameraState;
  const DashboardCameraUpdated(this.cameraState);
  @override
  List<Object?> get props => [cameraState];
}

class DashboardPhotoRequested extends DashboardEvent {
  const DashboardPhotoRequested();
}

/// Disparado pelo timer periódico para re-avaliar isOnline sem novo evento do Firebase.
class DashboardTick extends DashboardEvent {
  const DashboardTick();
}
