import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../../core/services/firebase_service.dart';
import '../../../core/services/local_database_service.dart';
import '../../../shared/models/telemetry_model.dart';

// Events
abstract class ChartsEvent extends Equatable {
  const ChartsEvent();
  @override
  List<Object?> get props => [];
}

class ChartsPeriodChanged extends ChartsEvent {
  final ChartPeriod period;
  const ChartsPeriodChanged(this.period);
  @override
  List<Object?> get props => [period];
}

class ChartsLoaded extends ChartsEvent {
  final List<TelemetryModel> data;
  const ChartsLoaded(this.data);
  @override
  List<Object?> get props => [data];
}

/// "Puxar para atualizar": apaga o cache local e baixa tudo de novo.
class ChartsRefreshRequested extends ChartsEvent {
  const ChartsRefreshRequested();
}

// Period enum
enum ChartPeriod { h24, d7, d23 }

extension ChartPeriodExt on ChartPeriod {
  String get label {
    switch (this) {
      case ChartPeriod.h24:  return '24h';
      case ChartPeriod.d7:   return '7 dias';
      case ChartPeriod.d23:  return '23 dias';
    }
  }

  Duration get duration {
    switch (this) {
      case ChartPeriod.h24:  return const Duration(hours: 24);
      case ChartPeriod.d7:   return const Duration(days: 7);
      case ChartPeriod.d23:  return const Duration(days: 23);
    }
  }

  /// Número de intervalos no eixo X
  int get xDivisions {
    switch (this) {
      case ChartPeriod.h24:  return 6;   // a cada 4 horas
      case ChartPeriod.d7:   return 7;   // 1 por dia
      case ChartPeriod.d23:  return 5;   // D1, D6, D11, D16, D21, D23
    }
  }
}

// State
class ChartsState extends Equatable {
  final ChartPeriod period;
  final List<TelemetryModel> data;
  final bool isLoading;
  /// Incrementado a cada "puxar para atualizar" (recria o histórico de ninhadas)
  final int refreshCount;

  const ChartsState({
    this.period = ChartPeriod.h24,
    this.data = const [],
    this.isLoading = true,
    this.refreshCount = 0,
  });

  ChartsState copyWith({
    ChartPeriod? period,
    List<TelemetryModel>? data,
    bool? isLoading,
    int? refreshCount,
  }) =>
      ChartsState(
        period: period ?? this.period,
        data: data ?? this.data,
        isLoading: isLoading ?? this.isLoading,
        refreshCount: refreshCount ?? this.refreshCount,
      );

  @override
  List<Object?> get props => [period, data, isLoading, refreshCount];
}

// BLoC
class ChartsBloc extends Bloc<ChartsEvent, ChartsState> {
  final FirebaseService _firebase;

  // Cache estático em memória por período: persiste ao trocar de aba sem recalcular
  static final Map<ChartPeriod, List<TelemetryModel>> _cache = {};
  static final Map<ChartPeriod, DateTime> _cacheTime = {};
  static const _cacheTtl = Duration(minutes: 5);

  ChartsBloc({FirebaseService? firebase})
      : _firebase = firebase ?? FirebaseService.instance,
        super(
          _hasValidCache(ChartPeriod.h24)
              ? ChartsState(
                  period: ChartPeriod.h24,
                  data: _cache[ChartPeriod.h24]!,
                  isLoading: false,
                )
              : const ChartsState(),
        ) {
    on<ChartsPeriodChanged>(_onPeriodChanged);
    on<ChartsLoaded>(_onDataLoaded);
    on<ChartsRefreshRequested>(_onRefresh);

    // Carrega período inicial assim que a tela é montada
    add(const ChartsPeriodChanged(ChartPeriod.h24));
  }

  static bool _hasValidCache(ChartPeriod period) {
    final entry = _cache[period];
    final ts = _cacheTime[period];
    return entry != null &&
        entry.isNotEmpty &&
        ts != null &&
        DateTime.now().difference(ts) < _cacheTtl;
  }

  Future<void> _onPeriodChanged(
    ChartsPeriodChanged event,
    Emitter<ChartsState> emit,
  ) async {
    // Retorna cache em memória se ainda válido e não vazio
    if (_hasValidCache(event.period)) {
      emit(state.copyWith(
        period: event.period,
        data: _cache[event.period]!,
        isLoading: false,
      ));
      return;
    }

    // 1. Exibe imediatamente o que já estiver no banco local SQLite (evita tela em branco)
    final now = DateTime.now();
    final start = now.subtract(event.period.duration);
    try {
      final localData = await LocalDatabaseService.instance.getTelemetryPeriod(start, now);
      if (localData.isNotEmpty) {
        emit(state.copyWith(
          period: event.period,
          data: localData,
          isLoading: false,
        ));
      } else {
        emit(state.copyWith(isLoading: true, period: event.period));
      }
    } catch (_) {
      emit(state.copyWith(isLoading: true, period: event.period));
    }

    // 2. Busca e sincroniza do Firebase em segundo plano
    List<TelemetryModel> data = const [];
    try {
      data = await _firebase.getTelemetryHistory(period: event.period.duration);
      if (data.isNotEmpty) {
        _cache[event.period] = data;
        _cacheTime[event.period] = DateTime.now();
      }
    } catch (e) {
      debugPrint('ChartsBloc: Erro ao carregar telemetria: $e');
    }

    // Ignora resultado se o usuário já trocou de período nesse meio tempo
    if (state.period != event.period) return;
    if (data.isNotEmpty || state.data.isEmpty) {
      emit(state.copyWith(isLoading: false, data: data));
    }
  }

  Future<void> _onRefresh(
    ChartsRefreshRequested event,
    Emitter<ChartsState> emit,
  ) async {
    _cache.clear();
    _cacheTime.clear();
    await _firebase.clearChartsCache();
    emit(state.copyWith(refreshCount: state.refreshCount + 1, isLoading: true));
    await _onPeriodChanged(ChartsPeriodChanged(state.period), emit);
  }

  void _onDataLoaded(ChartsLoaded event, Emitter<ChartsState> emit) {
    emit(state.copyWith(data: event.data, isLoading: false));
  }
}
