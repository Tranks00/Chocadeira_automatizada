import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/services/firebase_service.dart';
import '../../../shared/models/photo_model.dart';

class AlertsPage extends StatelessWidget {
  const AlertsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<AlertModel>>(
      stream: FirebaseService.instance.alertsStream,
      builder: (context, snapshot) {
        final alerts = snapshot.data ?? [];
        return Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppStrings.alertsTitle,
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Notificações do sistema',
                              style: TextStyle(
                                  color: AppColors.textSecondary, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                      // Badge de alertas ativos
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.error.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: AppColors.error.withOpacity(0.4)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: AppColors.error,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${alerts.where((a) => !a.resolved).length} ativo(s)',
                              style: TextStyle(
                                color: AppColors.error,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Lista de alertas
                  Expanded(
                    child: alerts.isEmpty
                        ? _buildEmpty()
                        : ListView.separated(
                            physics: const BouncingScrollPhysics(),
                            itemCount: alerts.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, i) =>
                                _AlertCard(alert: alerts[i]),
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.check_circle_rounded,
              color: AppColors.success, size: 56),
          const SizedBox(height: 16),
          Text(
            AppStrings.noAlerts,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Tudo funcionando perfeitamente!',
            style:
                TextStyle(color: AppColors.textDisabled, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _AlertCard extends StatelessWidget {
  final AlertModel alert;

  const _AlertCard({required this.alert});

  @override
  Widget build(BuildContext context) {
    final color = alert.resolved ? AppColors.textDisabled : _alertColor(alert.type);
    final icon = _alertIcon(alert.type);
    final formatter = DateFormat("dd/MM 'às' HH:mm");

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: alert.resolved
            ? AppColors.surface
            : color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: alert.resolved ? AppColors.border : color.withOpacity(0.35),
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _alertTitle(alert.type),
                  style: TextStyle(
                    color: alert.resolved
                        ? AppColors.textDisabled
                        : AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  alert.message,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  formatter.format(alert.timestamp),
                  style: TextStyle(
                    color: AppColors.textDisabled,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: alert.resolved
                  ? AppColors.success.withOpacity(0.1)
                  : color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              alert.resolved ? 'Resolvido' : 'Ativo',
              style: TextStyle(
                color:
                    alert.resolved ? AppColors.success : color,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _alertColor(String type) {
    switch (type) {
      case 'TEMP_CRITICAL': return AppColors.error;
      case 'HUMIDITY_LOW':  return AppColors.warning;
      case 'ROTATION_SKIP': return AppColors.info;
      case 'CONNECTION_LOST': return AppColors.error;
      case 'DAY_19_ALERT': return AppColors.secondary;
      default: return AppColors.textSecondary;
    }
  }

  IconData _alertIcon(String type) {
    switch (type) {
      case 'TEMP_CRITICAL': return Icons.thermostat_rounded;
      case 'HUMIDITY_LOW':  return Icons.water_drop_rounded;
      case 'ROTATION_SKIP': return Icons.rotate_right_rounded;
      case 'CONNECTION_LOST': return Icons.wifi_off_rounded;
      case 'DAY_19_ALERT': return Icons.egg_rounded;
      default: return Icons.notifications_rounded;
    }
  }

  String _alertTitle(String type) {
    switch (type) {
      case 'TEMP_CRITICAL': return AppStrings.alertTempCrit;
      case 'HUMIDITY_LOW':  return AppStrings.alertHumLow;
      case 'ROTATION_SKIP': return AppStrings.alertRotSkip;
      case 'CONNECTION_LOST': return AppStrings.alertConnLost;
      case 'DAY_19_ALERT': return AppStrings.alertDay19;
      default: return 'Alerta';
    }
  }
}
