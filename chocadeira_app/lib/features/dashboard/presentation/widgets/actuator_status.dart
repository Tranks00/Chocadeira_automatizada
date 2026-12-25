import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../shared/models/actuator_model.dart';

/// Grid com o status visual de cada atuador (relé)
class ActuatorStatus extends StatelessWidget {
  final ActuatorModel? actuator;

  const ActuatorStatus({super.key, this.actuator});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppStrings.actuators.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _ActuatorTile(
                label: AppStrings.lamp1,
                icon: Icons.light_rounded,
                isOn: actuator?.lamp1On ?? false,
                activeColor: AppColors.primaryLight,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ActuatorTile(
                label: AppStrings.lamp2,
                icon: Icons.light_rounded,
                isOn: actuator?.lamp2On ?? false,
                activeColor: AppColors.primaryLight,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ActuatorTile(
                label: AppStrings.fan,
                icon: Icons.air_rounded,
                isOn: actuator?.fanOn ?? false,
                activeColor: AppColors.accent,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ActuatorTile(
                label: AppStrings.motor,
                icon: Icons.settings_rounded,
                isOn: actuator?.motorOn ?? false,
                activeColor: AppColors.secondary,
                locked: actuator?.isRotationLocked ?? false,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _RotationInfoCard(actuator: actuator),
      ],
    );
  }
}

class _RotationInfoCard extends StatelessWidget {
  final ActuatorModel? actuator;
  const _RotationInfoCard({this.actuator});

  @override
  Widget build(BuildContext context) {
    final next = actuator?.nextRotationAt;
    final locked = actuator?.isRotationLocked ?? false;
    final isMotorOn = actuator?.motorOn ?? false;

    String nextLabel;
    Color nextColor;

    if (isMotorOn) {
      nextLabel = 'Rolagem em andamento — Motor acionado agora!';
      nextColor = AppColors.secondary;
    } else if (locked) {
      nextLabel = 'Rolagem desativada (Dia 19+)';
      nextColor = AppColors.textDisabled;
    } else if (next == null) {
      nextLabel = 'Aguardando dados de rolagem...';
      nextColor = AppColors.textDisabled;
    } else {
      final now = DateTime.now();
      final diff = next.difference(now);
      if (diff.isNegative) {
        nextLabel = 'Rolagem programada a cada 8h (aguardando acionamento)';
        nextColor = AppColors.warning;
      } else {
        final h = diff.inHours;
        final m = diff.inMinutes % 60;
        final timeStr = DateFormat('HH:mm').format(next);
        nextLabel = 'Próxima rolagem: $timeStr (em ${h}h${m.toString().padLeft(2, "0")}min)';
        nextColor = AppColors.textSecondary;
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isMotorOn
            ? AppColors.secondary.withOpacity(0.12)
            : AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isMotorOn
              ? AppColors.secondary.withOpacity(0.5)
              : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.rotate_right_rounded,
              color: isMotorOn
                  ? AppColors.secondary
                  : (locked ? AppColors.textDisabled : AppColors.secondary),
              size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              nextLabel,
              style: TextStyle(
                color: nextColor,
                fontSize: 12,
                fontWeight: isMotorOn ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActuatorTile extends StatefulWidget {
  final String label;
  final IconData icon;
  final bool isOn;
  final Color activeColor;
  final bool locked;

  const _ActuatorTile({
    required this.label,
    required this.icon,
    required this.isOn,
    required this.activeColor,
    this.locked = false,
  });

  @override
  State<_ActuatorTile> createState() => _ActuatorTileState();
}

class _ActuatorTileState extends State<_ActuatorTile>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _rotateAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );
    _rotateAnim = Tween<double>(begin: 0, end: 1).animate(_controller);
    if (widget.isOn && !widget.locked) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(_ActuatorTile old) {
    super.didUpdateWidget(old);
    if (widget.isOn && !widget.locked) {
      _controller.repeat();
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.locked
        ? AppColors.textDisabled
        : widget.isOn
            ? widget.activeColor
            : AppColors.textDisabled;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: widget.isOn && !widget.locked
            ? widget.activeColor.withOpacity(0.1)
            : AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: widget.isOn && !widget.locked
              ? widget.activeColor.withOpacity(0.4)
              : AppColors.border,
          width: 1,
        ),
      ),
      child: Column(
        children: [
          widget.label == AppStrings.fan || widget.label == AppStrings.motor
              ? RotationTransition(
                  turns: _rotateAnim,
                  child: Icon(widget.icon, color: color, size: 22),
                )
              : Icon(widget.icon, color: color, size: 22),
          const SizedBox(height: 6),
          Text(
            widget.label,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 9,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              widget.locked
                  ? 'TRAVA'
                  : widget.isOn
                      ? 'ON'
                      : 'OFF',
              style: TextStyle(
                color: color,
                fontSize: 8,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
