import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../shared/models/actuator_model.dart';

/// Exibe o progresso do ciclo de 23 dias de incubação
class DayCounter extends StatefulWidget {
  final ActuatorModel? actuator;

  const DayCounter({super.key, this.actuator});

  @override
  State<DayCounter> createState() => _DayCounterState();
}

class _DayCounterState extends State<DayCounter>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _progressAnim;
  double _previousProgress = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _previousProgress = (widget.actuator?.cycleProgress ?? 0).clamp(0.0, 1.0);
    _progressAnim = AlwaysStoppedAnimation<double>(_previousProgress);
  }

  @override
  void didUpdateWidget(DayCounter old) {
    super.didUpdateWidget(old);
    final newProgress = (widget.actuator?.cycleProgress ?? 0).clamp(0.0, 1.0);
    if (newProgress != _previousProgress) {
      _progressAnim = Tween<double>(
        begin: _previousProgress,
        end: newProgress,
      ).animate(
          CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
      _controller.forward(from: 0);
      _previousProgress = newProgress;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final day = (widget.actuator?.incubationDay ?? 0).clamp(0, 23);
    final rotations = widget.actuator?.dailyRotationCount ?? 0;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primaryDark.withOpacity(0.15),
            AppColors.primary.withOpacity(0.05),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.primary.withOpacity(0.25),
          width: 1.5,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Text('🥚', style: TextStyle(fontSize: 24)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.incubationDay.toUpperCase(),
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 2),
                    RichText(
                      text: TextSpan(
                        children: [
                          TextSpan(
                            text: '$day ',
                            style: TextStyle(
                              color: AppColors.primary,
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          TextSpan(
                            text: AppStrings.daysOf21,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // Marcadores de fase
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _phaseBadge(day),
                  const SizedBox(height: 4),
                  Text(
                    '↺ $rotations rolagens hoje',
                    style: TextStyle(
                      color: AppColors.secondary,
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          AnimatedBuilder(
            animation: _progressAnim,
            builder: (_, __) => ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: _progressAnim.value.clamp(0.0, 1.0),
                minHeight: 8,
                backgroundColor: AppColors.surfaceAlt,
                valueColor: AlwaysStoppedAnimation<Color>(
                  _progressColor(_progressAnim.value),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Início (0d)',
                style: TextStyle(color: AppColors.textDisabled, fontSize: 10),
              ),
              Text(
                'No dia 19, para rolagem',
                style: TextStyle(color: AppColors.textDisabled, fontSize: 10),
              ),
              Text(
                'Dia 23 (Limite)',
                style: TextStyle(color: AppColors.textDisabled, fontSize: 10),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _progressColor(double progress) {
    if (progress < 0.6) return AppColors.primary;
    if (progress < 0.85) return AppColors.warning;
    return AppColors.secondary;
  }

  Widget _phaseBadge(int day) {
    String label;
    Color color;
    if (day <= 17) {
      label = 'Fase 1 — 37,5°C';
      color = AppColors.primary;
    } else if (day <= 22) {
      label = 'Fase 2 — <37,5°C';
      color = AppColors.warning;
    } else {
      label = 'Concluído (Dia 23)';
      color = AppColors.secondary;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
