import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/services/firebase_service.dart';
import 'dashboard_event.dart';
import 'dashboard_state.dart';

class DashboardBloc extends Bloc<DashboardEvent, DashboardState> {
  final FirebaseService _firebase;
  StreamSubscription? _telemetrySub;
  StreamSubscription? _actuatorSub;
  StreamSubscription? _cameraSub;
  Timer? _tickTimer;

  DashboardBloc({FirebaseService? firebase})
      : _firebase = firebase ?? FirebaseService.instance,
        super(const DashboardState()) {
    on<DashboardStarted>(_onStarted);
    on<DashboardTelemetryUpdated>(_onTelemetryUpdated);
    on<DashboardActuatorUpdated>(_onActuatorUpdated);
    on<DashboardCameraUpdated>(_onCameraUpdated);
    on<DashboardPhotoRequested>(_onPhotoRequested);
    on<DashboardTick>(_onTick);
    // Timer periódico de 30s: força re-avaliação de isOnline
    _tickTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => add(const DashboardTick()),
    );
  }

  Future<void> _onStarted(
    DashboardStarted event,
    Emitter<DashboardState> emit,
  ) async {
    if (_telemetrySub != null && _actuatorSub != null && _cameraSub != null) {
      return;
    }
    emit(state.copyWith(status: DashboardStatus.loading));

    // Cancela subscriptions anteriores
    await _telemetrySub?.cancel();
    await _actuatorSub?.cancel();
    await _cameraSub?.cancel();

    // Inicia streams do Firebase/mock
    _telemetrySub = _firebase.latestTelemetryStream.listen(
      (telemetry) => add(DashboardTelemetryUpdated(telemetry)),
      onError: (e) => emit(
        state.copyWith(
          status: DashboardStatus.error,
          errorMessage: e.toString(),
        ),
      ),
    );

    _actuatorSub = _firebase.actuatorStream.listen(
      (actuator) => add(DashboardActuatorUpdated(actuator)),
    );

    _cameraSub = _firebase.cameraStream.listen(
      (cameraState) => add(DashboardCameraUpdated(cameraState)),
    );
  }

  void _onTelemetryUpdated(
    DashboardTelemetryUpdated event,
    Emitter<DashboardState> emit,
  ) {
    emit(state.copyWith(
      status: DashboardStatus.loaded,
      telemetry: event.telemetry,
    ));
  }

  void _onActuatorUpdated(
    DashboardActuatorUpdated event,
    Emitter<DashboardState> emit,
  ) {
    emit(state.copyWith(
      status: DashboardStatus.loaded,
      actuator: event.actuator,
    ));
  }

  void _onCameraUpdated(
    DashboardCameraUpdated event,
    Emitter<DashboardState> emit,
  ) {
    emit(state.copyWith(
      cameraState: event.cameraState,
      photoRequesting: event.cameraState.requestPhoto,
    ));
  }

  Future<void> _onPhotoRequested(
    DashboardPhotoRequested event,
    Emitter<DashboardState> emit,
  ) async {
    final temp = state.telemetry?.temperature ?? 99.0;
    final lampsOn = (state.actuator?.lamp1On ?? false) ||
        (state.actuator?.lamp2On ?? false);
    if (temp >= 37.8 || !lampsOn) return;
    emit(state.copyWith(photoRequesting: true));
    await _firebase.requestPhoto();
  }

  void _onTick(DashboardTick event, Emitter<DashboardState> emit) {
    // Re-emite estado atual para forçar rebuild e re-avaliação de isOnline
    emit(state.copyWith(lastTick: DateTime.now()));
  }

  @override
  Future<void> close() async {
    _tickTimer?.cancel();
    await _telemetrySub?.cancel();
    await _actuatorSub?.cancel();
    await _cameraSub?.cancel();
    return super.close();
  }
}
