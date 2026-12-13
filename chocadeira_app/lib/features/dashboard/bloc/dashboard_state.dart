import 'package:equatable/equatable.dart';
import '../../../shared/models/telemetry_model.dart';
import '../../../shared/models/actuator_model.dart';
import '../../../shared/models/photo_model.dart';

enum DashboardStatus { initial, loading, loaded, error }

class DashboardState extends Equatable {
  final DashboardStatus status;
  final TelemetryModel? telemetry;
  final ActuatorModel? actuator;
  final CameraStateModel? cameraState;
  final bool photoRequesting;
  final String? errorMessage;
  final DateTime? lastTick;

  const DashboardState({
    this.status = DashboardStatus.initial,
    this.telemetry,
    this.actuator,
    this.cameraState,
    this.photoRequesting = false,
    this.errorMessage,
    this.lastTick,
  });

  DashboardState copyWith({
    DashboardStatus? status,
    TelemetryModel? telemetry,
    ActuatorModel? actuator,
    CameraStateModel? cameraState,
    bool? photoRequesting,
    String? errorMessage,
    DateTime? lastTick,
  }) =>
      DashboardState(
        status: status ?? this.status,
        telemetry: telemetry ?? this.telemetry,
        actuator: actuator ?? this.actuator,
        cameraState: cameraState ?? this.cameraState,
        photoRequesting: photoRequesting ?? this.photoRequesting,
        errorMessage: errorMessage ?? this.errorMessage,
        lastTick: lastTick ?? this.lastTick,
      );

  bool get isLoaded => status == DashboardStatus.loaded;

  @override
  List<Object?> get props => [
        status,
        telemetry,
        actuator,
        cameraState,
        photoRequesting,
        errorMessage,
        lastTick,
      ];
}
