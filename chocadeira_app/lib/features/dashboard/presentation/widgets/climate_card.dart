import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../shared/models/telemetry_model.dart';

/// Card de exibição de temperatura e umidade com indicador visual colorido
class ClimateCard extends StatefulWidget {
  final TelemetryModel? telemetry;
  final bool isLoading;

  const ClimateCard({
    super.key,
    this.telemetry,
    this.isLoading = false,
  });

  @override
  State<ClimateCard> createState() => _ClimateCardState();
}

class _ClimateCardState extends State<ClimateCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _buildMetricCard(
            label: AppStrings.temperature,
            value: widget.telemetry != null
                ? '${widget.telemetry!.temperature.toStringAsFixed(1)}°C'
                : '--.-°C',
            icon: Icons.thermostat_rounded,
            color: widget.telemetry != null
                ? AppColors.temperatureColor(widget.telemetry!.temperature)
                : AppColors.textSecondary,
            status: widget.telemetry != null
                ? _tempStatus(widget.telemetry!.temperature)
                : null,
            idealRange: '37,5 – 37,8°C',
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildMetricCard(
            label: AppStrings.humidity,
            value: widget.telemetry != null
                ? '${widget.telemetry!.humidity.toStringAsFixed(1)}%'
                : '--.-%',
            icon: Icons.water_drop_rounded,
            color: widget.telemetry != null
                ? AppColors.humidityColor(widget.telemetry!.humidity)
                : AppColors.textSecondary,
            status: widget.telemetry != null
                ? _humidityStatus(widget.telemetry!.humidity)
                : null,
            idealRange: '50 – 60%',
          ),
        ),
      ],
    );
  }

  Widget _buildMetricCard({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
    required String idealRange,
    String? status,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.12),
            blurRadius: 20,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              const Spacer(),
              if (status != null)
                AnimatedBuilder(
                  animation: _pulseAnim,
                  builder: (_, __) => Opacity(
                    opacity: _pulseAnim.value,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(color: color.withOpacity(0.5), blurRadius: 6),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            label,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 4),
          widget.isLoading
              ? _shimmerBox(width: 80, height: 28)
              : Text(
                  value,
                  style: TextStyle(
                    color: color,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              status ?? AppStrings.statusNormal,
              style: TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Ideal: $idealRange',
            style: TextStyle(
              color: AppColors.textDisabled,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  String _tempStatus(double temp) {
    if (temp < 37.0) return '● FRIO';
    if (temp < 37.5) return '● AQUECENDO';
    if (temp <= 37.8) return '● IDEAL';
    if (temp <= 38.2) return '● ATENÇÃO';
    return '● CRÍTICO';
  }

  String _humidityStatus(double hum) {
    if (hum < 45) return '● CRÍTICO';
    if (hum < 50) return '● BAIXA';
    if (hum <= 60) return '● IDEAL';
    if (hum <= 70) return '● ALTA';
    return '● CRÍTICO';
  }

  Widget _shimmerBox({required double width, required double height}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(8),
      ),
    );
  }
}
