import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/services/firebase_service.dart';
import '../../../shared/models/telemetry_model.dart';
import '../bloc/charts_bloc.dart';

class ChartsPage extends StatelessWidget {
  const ChartsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ChartsBloc(),
      child: const _ChartsView(),
    );
  }
}

class _ChartsView extends StatelessWidget {
  const _ChartsView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Text(
                AppStrings.chartTitle,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Temperatura e umidade em tempo real',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 16),

              // Period selector
              BlocBuilder<ChartsBloc, ChartsState>(
                builder: (context, state) => _PeriodSelector(
                  selected: state.period,
                  onChanged: (p) =>
                      context.read<ChartsBloc>().add(ChartsPeriodChanged(p)),
                ),
              ),
              const SizedBox(height: 20),

              // Gráficos atuais + histórico de ninhadas
              Expanded(
                child: BlocBuilder<ChartsBloc, ChartsState>(
                  builder: (context, state) {
                    return RefreshIndicator(
                      color: AppColors.primary,
                      onRefresh: () async {
                        _NinhadasHistoryState.clearStaticCache();
                        final bloc = context.read<ChartsBloc>();
                        final alvo = bloc.state.refreshCount + 1;
                        bloc.add(const ChartsRefreshRequested());
                        // Aguarda terminar de recarregar
                        await bloc.stream.firstWhere(
                            (s) => s.refreshCount >= alvo && !s.isLoading);
                      },
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics()),
                        children: [
                          // ── Ciclo atual ──────────────────────────────────
                          if (state.isLoading && state.data.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 48),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          else if (state.data.isEmpty)
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 32),
                                child: Column(
                                  children: [
                                    Text(
                                      'Sem dados para este período',
                                      style: TextStyle(color: AppColors.textSecondary),
                                    ),
                                    const SizedBox(height: 12),
                                    TextButton.icon(
                                      onPressed: () {
                                        context.read<ChartsBloc>().add(const ChartsRefreshRequested());
                                      },
                                      icon: const Icon(Icons.refresh_rounded, size: 16),
                                      label: const Text('Tentar novamente'),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else ...[
                            _ChartCard(
                              title: AppStrings.chartTemp,
                              unit: '°C',
                              color: AppColors.primary,
                              data: state.data,
                              period: state.period,
                              valueExtractor: (t) => t.temperature,
                              minY: state.period == ChartPeriod.d23 ? 35.0 : 36.5,
                              maxY: state.period == ChartPeriod.d23 ? 40.0 : 39.0,
                              idealMin: 37.5,
                              idealMax: 37.8,
                              phase2Min: state.period == ChartPeriod.d23 ? 37.3 : null,
                              phase2Max: state.period == ChartPeriod.d23 ? 37.5 : null,
                            ),
                            const SizedBox(height: 16),
                            _ChartCard(
                              title: AppStrings.chartHumidity,
                              unit: '%',
                              color: AppColors.accent,
                              data: state.data,
                              period: state.period,
                              valueExtractor: (t) => t.humidity,
                              minY: 40,
                              maxY: 80,
                              idealMin: 50,
                              idealMax: 60,
                              phase2Min: state.period == ChartPeriod.d23 ? 60.0 : null,
                              phase2Max: null,
                            ),
                          ],

                          // ── Histórico de Ninhadas ────────────────────────
                          const SizedBox(height: 32),
                          // A key muda no "puxar para atualizar" → recarrega
                          _NinhadasHistory(key: ValueKey(state.refreshCount)),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Seção que lista os gráficos de 23 dias de cada ninhada passada.
///
/// Stateful para que a consulta das datas seja feita UMA vez: antes ela
/// era refeita a cada rebuild do BLoC, recriando todos os blocos de ninhada.
class _NinhadasHistory extends StatefulWidget {
  const _NinhadasHistory({super.key});

  @override
  State<_NinhadasHistory> createState() => _NinhadasHistoryState();
}

class _NinhadasHistoryState extends State<_NinhadasHistory> {
  static List<DateTime>? _cachedDates;
  static final Map<String, List<TelemetryModel>> _cachedNinhadaData = {};

  static void clearStaticCache() {
    _cachedDates = null;
    _cachedNinhadaData.clear();
  }

  late final Future<List<DateTime>> _datesFuture = _loadDates();

  Future<List<DateTime>> _loadDates() async {
    if (_cachedDates != null && _cachedDates!.isNotEmpty) {
      return _cachedDates!;
    }
    final dates = await FirebaseService.instance.getCycleStartDates();
    if (dates.isNotEmpty) {
      _cachedDates = dates;
    }
    return dates;
    return _cachedDates ?? dates;
  }

  String _fmtDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<DateTime>>(
      future: _datesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final dates = snapshot.data ?? [];
        // Precisa de pelo menos 2 datas para existir uma ninhada "passada"
        // (a última é a ninhada atual)
        if (dates.length < 2) return const SizedBox.shrink();

        // Ninhadas passadas = todas exceto a última (que é a atual)
        // Filtra apenas ciclos com menos de 5 dias (claramente testes de configuração)
        const int minCycleDays = 5;
        final pastDates = dates.sublist(0, dates.length - 1).where((start) {
          final idx = dates.indexOf(start);
          final end = idx + 1 < dates.length
              ? dates[idx + 1]
              : start.add(const Duration(days: 23));
          final duration = end.difference(start).inDays;
          return duration >= minCycleDays;
        }).toList();

        if (pastDates.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Separador visual
            Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      Icon(Icons.history_rounded,
                          color: AppColors.textSecondary, size: 16),
                      const SizedBox(width: 6),
                      Text(
                        'Histórico de Ninhadas',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: 20),

            // Uma seção por ninhada passada
            ...pastDates.asMap().entries.map((entry) {
              final idx   = entry.key;      // 0-based
              final start = entry.value;
              // O ciclo de incubação dura exatamente 23 dias
              final end = start.add(const Duration(days: 23));

              return _NinhadaHistoryBlock(
                ninhadaNum: idx + 1,
                start: start,
                end: end,
                fmtDate: _fmtDate,
              );
            }),
          ],
        );
      },
    );
  }
}

/// Bloco de uma ninhada passada: expansível sob demanda para poupar rede e memória.
class _NinhadaHistoryBlock extends StatefulWidget {
  final int ninhadaNum;
  final DateTime start;
  final DateTime end;
  final String Function(DateTime) fmtDate;

  const _NinhadaHistoryBlock({
    required this.ninhadaNum,
    required this.start,
    required this.end,
    required this.fmtDate,
  });

  @override
  State<_NinhadaHistoryBlock> createState() => _NinhadaHistoryBlockState();
}

class _NinhadaHistoryBlockState extends State<_NinhadaHistoryBlock> {
  bool _isExpanded = false;
  Future<List<TelemetryModel>>? _future;

  void _toggleExpanded() {
    setState(() {
      _isExpanded = !_isExpanded;
      if (_isExpanded && _future == null) {
        _future = _loadNinhadaData();
      }
    });
  }

  Future<List<TelemetryModel>> _loadNinhadaData() async {
    final key = '${widget.start.millisecondsSinceEpoch}_${widget.end.millisecondsSinceEpoch}';
    final cached = _NinhadasHistoryState._cachedNinhadaData[key];
    if (cached != null && cached.isNotEmpty) {
      return cached;
    }
    final data = await FirebaseService.instance.getTelemetryForPeriod(
      start: widget.start,
      end: widget.end,
    );
    if (data.isNotEmpty) {
      _NinhadasHistoryState._cachedNinhadaData[key] = data;
    }
    return data;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header expansível da ninhada passada
        GestureDetector(
          onTap: _toggleExpanded,
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _isExpanded ? AppColors.primary.withOpacity(0.5) : AppColors.border,
              ),
            ),
            child: Row(
              children: [
                const Text('🐣', style: TextStyle(fontSize: 20)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ninhada ${widget.ninhadaNum}',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${widget.fmtDate(widget.start)}  →  ${widget.fmtDate(widget.end)}',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _isExpanded ? 'Toque para recolher' : 'Toque para carregar gráficos',
                        style: TextStyle(
                          color: _isExpanded ? AppColors.primary : AppColors.textDisabled,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  _isExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                  color: _isExpanded ? AppColors.primary : AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),

        // Gráficos carregados e exibidos SOMENTE se o usuário expandir
        if (_isExpanded && _future != null)
          FutureBuilder<List<TelemetryModel>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                );
              }
              final data = snap.data ?? [];
              if (data.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Center(
                    child: Text(
                      'Sem dados de telemetria para esta ninhada',
                      style: TextStyle(
                          color: AppColors.textDisabled, fontSize: 12),
                    ),
                  ),
                );
              }
              final tempF2Min = widget.ninhadaNum == 1 ? 37.5 : 37.3;
              final tempF2Max = widget.ninhadaNum == 1 ? 37.7 : 37.5;
              return Column(
                children: [
                  _ChartCard(
                    title: 'Temperatura',
                    unit: '°C',
                    color: AppColors.primary,
                    data: data,
                    period: ChartPeriod.d23,
                    valueExtractor: (t) => t.temperature,
                    minY: 35.0,
                    maxY: 40.0,
                    idealMin: 37.5,
                    idealMax: 37.8,
                    phase2Min: tempF2Min,
                    phase2Max: tempF2Max,
                    cycleStart: widget.start,
                    showLatestValue: false,
                  ),
                  const SizedBox(height: 12),
                  _ChartCard(
                    title: 'Umidade',
                    unit: '%',
                    color: AppColors.accent,
                    data: data,
                    period: ChartPeriod.d23,
                    valueExtractor: (t) => t.humidity,
                    minY: 40,
                    maxY: 80,
                    idealMin: 50,
                    idealMax: 60,
                    phase2Min: 60.0,
                    phase2Max: null,
                    cycleStart: widget.start,
                    showLatestValue: false,
                  ),
                  const SizedBox(height: 24),
                ],
              );
            },
          ),
      ],
    );
  }
}


class _PeriodSelector extends StatelessWidget {
  final ChartPeriod selected;
  final ValueChanged<ChartPeriod> onChanged;

  const _PeriodSelector({required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: ChartPeriod.values.map((p) {
        final isSelected = p == selected;
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: GestureDetector(
            onTap: () => onChanged(p),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                gradient: isSelected ? AppColors.primaryGradient : null,
                color: isSelected ? null : AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected
                      ? Colors.transparent
                      : AppColors.border,
                ),
              ),
              child: Text(
                p.label,
                style: TextStyle(
                  color: isSelected ? Colors.black : AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _ChartCard extends StatelessWidget {
  final String title;
  final String unit;
  final Color color;
  final List<TelemetryModel> data;
  final ChartPeriod period;
  final double Function(TelemetryModel) valueExtractor;
  final double minY;
  final double maxY;
  final double idealMin;
  final double idealMax;
  final double? phase2Min;
  final double? phase2Max;
  final DateTime? cycleStart;
  final bool showLatestValue;

  const _ChartCard({
    required this.title,
    required this.unit,
    required this.color,
    required this.data,
    required this.period,
    required this.valueExtractor,
    required this.minY,
    required this.maxY,
    required this.idealMin,
    required this.idealMax,
    this.phase2Min,
    this.phase2Max,
    this.cycleStart,
    this.showLatestValue = true,
  });

  bool get _isTwoPhase => period == ChartPeriod.d23 && phase2Min != null;

  /// Converte dados em spots usando horas reais desde o início do ciclo (ou primeiro ponto)
  List<FlSpot> get spots {
    if (data.isEmpty) return [];
    final origin = cycleStart ?? data.first.timestamp;
    return data
        .map((t) {
          final hours = t.timestamp.difference(origin).inMinutes / 60.0;
          return FlSpot(hours, valueExtractor(t));
        })
        .where((s) => s.x >= 0 && s.x <= totalHours)
        .toList();
  }

  /// Duração total em horas para o período
  double get totalHours {
    switch (period) {
      case ChartPeriod.h24: return 24;
      case ChartPeriod.d7:  return 168;
      case ChartPeriod.d23: return 552;
    }
  }

  /// Intervalo entre labels no eixo X (em horas)
  double get labelInterval {
    switch (period) {
      case ChartPeriod.h24: return 4;
      case ChartPeriod.d7:  return 24;
      case ChartPeriod.d23: return 72; // A cada 3 dias (inclui D18 = 432h)
    }
  }

  /// Formata o label do eixo X baseado no valor em horas
  String formatXLabel(double hours) {
    switch (period) {
      case ChartPeriod.h24:
        return '${hours.toInt()}h';
      case ChartPeriod.d7:
        final day = (hours / 24).toInt() + 1;
        return 'D$day';
      case ChartPeriod.d23:
        final day = (hours / 24).round();
        return 'D$day';
    }
  }

  String _fmtNum(double v) =>
      unit == '%' ? v.toStringAsFixed(0) : v.toStringAsFixed(1).replaceAll('.', ',');

  String get _subtitleText {
    if (!_isTwoPhase) {
      return 'Faixa ideal: ${_fmtNum(idealMin)} – ${_fmtNum(idealMax)}$unit';
    }
    final f1 = '${_fmtNum(idealMin)}–${_fmtNum(idealMax)}$unit';
    final f2 = phase2Max != null
        ? '${_fmtNum(phase2Min!)}–${_fmtNum(phase2Max!)}$unit'
        : '> ${_fmtNum(phase2Min!)}$unit';
    return 'F1 (D0–D18): $f1   •   F2 (D18–D23): $f2';
  }

  @override
  Widget build(BuildContext context) {
    final chartSpots = spots;
    if (chartSpots.isEmpty) return const SizedBox.shrink();

    final maxX = totalHours;
    const transitionX = 432.0; // Dia 18 (18 * 24h)
    const limitLineColor = Color(0xFFFF7043); // Laranja-avermelhado acadêmico (#D84315 / #FF7043)
    final corridorColor = const Color(0xFFFFCC80).withOpacity(0.20);

    final bars = <LineChartBarData>[];
    final betweenBars = <BetweenBarsData>[];

    if (_isTwoPhase) {
      final f2Top = phase2Max ?? maxY;
      // Índices 0 e 1: bordas invisíveis para preencher o Corredor de Estabilidade em 2 fases
      bars.add(
        LineChartBarData(
          spots: [
            FlSpot(0, idealMin),
            FlSpot(transitionX, idealMin),
            FlSpot(transitionX + 0.01, phase2Min!),
            FlSpot(maxX, phase2Min!),
          ],
          isCurved: false,
          color: Colors.transparent,
          barWidth: 0,
          dotData: const FlDotData(show: false),
        ),
      );
      bars.add(
        LineChartBarData(
          spots: [
            FlSpot(0, idealMax),
            FlSpot(transitionX, idealMax),
            FlSpot(transitionX + 0.01, f2Top),
            FlSpot(maxX, f2Top),
          ],
          isCurved: false,
          color: Colors.transparent,
          barWidth: 0,
          dotData: const FlDotData(show: false),
        ),
      );
      betweenBars.add(
        BetweenBarsData(
          fromIndex: 0,
          toIndex: 1,
          color: corridorColor,
        ),
      );

      // Linhas pontilhadas de limite da Fase 1 (Dias 0 a 18)
      bars.add(
        LineChartBarData(
          spots: [FlSpot(0, idealMin), FlSpot(transitionX, idealMin)],
          isCurved: false,
          color: limitLineColor,
          barWidth: 1.4,
          dashArray: [4, 4],
          dotData: const FlDotData(show: false),
        ),
      );
      bars.add(
        LineChartBarData(
          spots: [FlSpot(0, idealMax), FlSpot(transitionX, idealMax)],
          isCurved: false,
          color: limitLineColor,
          barWidth: 1.4,
          dashArray: [4, 4],
          dotData: const FlDotData(show: false),
        ),
      );

      // Linhas pontilhadas de limite da Fase 2 (Dias 18 a 23)
      bars.add(
        LineChartBarData(
          spots: [FlSpot(transitionX, phase2Min!), FlSpot(maxX, phase2Min!)],
          isCurved: false,
          color: limitLineColor,
          barWidth: 1.4,
          dashArray: [4, 4],
          dotData: const FlDotData(show: false),
        ),
      );
      if (phase2Max != null) {
        bars.add(
          LineChartBarData(
            spots: [FlSpot(transitionX, phase2Max!), FlSpot(maxX, phase2Max!)],
            isCurved: false,
            color: limitLineColor,
            barWidth: 1.4,
            dashArray: [4, 4],
            dotData: const FlDotData(show: false),
          ),
        );
      }
    }

    final int mainBarIndex = bars.length;
    bars.add(
      LineChartBarData(
        spots: chartSpots,
        isCurved: !_isTwoPhase,
        curveSmoothness: 0.25,
        color: color,
        barWidth: _isTwoPhase ? 1.6 : 2.5,
        isStrokeCapRound: true,
        dotData: const FlDotData(show: false),
        belowBarData: BarAreaData(
          show: !_isTwoPhase,
          gradient: LinearGradient(
            colors: [
              color.withOpacity(0.25),
              color.withOpacity(0.02),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
      ),
    );

    final yInterval = _isTwoPhase && unit == '°C' ? 1.0 : (maxY - minY) / 4;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: color.withOpacity(0.5), blurRadius: 6),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              const Spacer(),
              if (showLatestValue)
                Text(
                  '${valueExtractor(data.last).toStringAsFixed(1)}$unit',
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          // Subtítulo / Legenda compacta do Corredor de Estabilidade
          Wrap(
            spacing: 12,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (_isTwoPhase)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12,
                      height: 8,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFCC80).withOpacity(0.35),
                        border: Border.all(color: limitLineColor, width: 0.8),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Corredor de Estabilidade',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              Text(
                _subtitleText,
                style: TextStyle(color: AppColors.textDisabled, fontSize: 10.5),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: _isTwoPhase ? 185 : 160,
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: maxX,
                minY: minY,
                maxY: maxY,
                clipData: const FlClipData.all(),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: _isTwoPhase,
                  horizontalInterval: yInterval,
                  verticalInterval: labelInterval,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: AppColors.border.withOpacity(0.75),
                    strokeWidth: 0.8,
                  ),
                  getDrawingVerticalLine: (_) => FlLine(
                    color: AppColors.border.withOpacity(0.45),
                    strokeWidth: 0.6,
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 36,
                      interval: yInterval,
                      getTitlesWidget: (v, _) => Text(
                        unit == '%' ? v.toStringAsFixed(0) : v.toStringAsFixed(1),
                        style: TextStyle(
                          color: AppColors.textDisabled,
                          fontSize: 9,
                        ),
                      ),
                    ),
                  ),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      interval: labelInterval,
                      getTitlesWidget: (value, meta) {
                        if (value < 0 || value > maxX) return const SizedBox.shrink();
                        final isTransition = _isTwoPhase && (value - transitionX).abs() < 1;
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            formatXLabel(value),
                            style: TextStyle(
                              color: isTransition ? AppColors.primary : AppColors.textDisabled,
                              fontWeight: isTransition ? FontWeight.w700 : FontWeight.normal,
                              fontSize: 9,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                extraLinesData: ExtraLinesData(
                  horizontalLines: _isTwoPhase
                      ? []
                      : [
                          HorizontalLine(
                            y: idealMin,
                            color: AppColors.success.withOpacity(0.4),
                            strokeWidth: 1.5,
                            dashArray: [6, 4],
                            label: HorizontalLineLabel(
                              show: true,
                              labelResolver: (_) => 'Min ideal',
                              style: TextStyle(color: AppColors.success, fontSize: 9),
                            ),
                          ),
                          HorizontalLine(
                            y: idealMax,
                            color: AppColors.success.withOpacity(0.4),
                            strokeWidth: 1.5,
                            dashArray: [6, 4],
                            label: HorizontalLineLabel(
                              show: true,
                              labelResolver: (_) => 'Max ideal',
                              style: TextStyle(color: AppColors.success, fontSize: 9),
                            ),
                          ),
                        ],
                  verticalLines: _isTwoPhase
                      ? [
                          VerticalLine(
                            x: transitionX,
                            color: AppColors.textSecondary.withOpacity(0.75),
                            strokeWidth: 1.2,
                            dashArray: [5, 4],
                            label: VerticalLineLabel(
                              show: true,
                              alignment: Alignment.topRight,
                              padding: const EdgeInsets.only(right: 4, top: 2),
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                              ),
                              labelResolver: (_) => 'Fase 2 (D18)',
                            ),
                          ),
                        ]
                      : [],
                ),
                betweenBarsData: betweenBars,
                lineBarsData: bars,
                lineTouchData: LineTouchData(
                  getTouchedSpotIndicator: (barData, spotIndexes) {
                    if (barData.spots != chartSpots) {
                      return spotIndexes.map((_) => null).toList();
                    }
                    return spotIndexes.map((_) {
                      return TouchedSpotIndicatorData(
                        FlLine(color: color.withOpacity(0.5), strokeWidth: 1),
                        FlDotData(
                          show: true,
                          getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                            radius: 3.5,
                            color: color,
                            strokeWidth: 1.5,
                            strokeColor: AppColors.surface,
                          ),
                        ),
                      );
                    }).toList();
                  },
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipItems: (touchedSpots) => touchedSpots.map((s) {
                      if (s.barIndex != mainBarIndex) return null;
                      if (_isTwoPhase) {
                        final day = (s.x / 24.0).toStringAsFixed(1);
                        return LineTooltipItem(
                          'Dia $day\n${s.y.toStringAsFixed(1)}$unit',
                          TextStyle(
                            color: color,
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                          ),
                        );
                      }
                      return LineTooltipItem(
                        '${s.y.toStringAsFixed(1)}$unit',
                        TextStyle(
                          color: color,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
