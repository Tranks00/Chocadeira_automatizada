import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../features/dashboard/bloc/dashboard_bloc.dart';
import '../../features/dashboard/bloc/dashboard_event.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Scaffold principal com Bottom Navigation Bar
class MainScaffold extends StatelessWidget {
  final Widget child;

  const MainScaffold({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    // Provê o DashboardBloc globalmente para que persista entre navegações
    return BlocProvider<DashboardBloc>(
      create: (_) => DashboardBloc()..add(const DashboardStarted()),
      child: _MainScaffoldView(child: child),
    );
  }
}

class _MainScaffoldView extends StatelessWidget {
  final Widget child;
  const _MainScaffoldView({required this.child});

  static const _tabs = [
    _TabItem(
      path: '/dashboard',
      label: AppStrings.navDashboard,
      icon: Icons.dashboard_rounded,
      activeIcon: Icons.dashboard_rounded,
    ),
    _TabItem(
      path: '/charts',
      label: AppStrings.navCharts,
      icon: Icons.show_chart_rounded,
      activeIcon: Icons.show_chart_rounded,
    ),
    _TabItem(
      path: '/camera',
      label: AppStrings.navCamera,
      icon: Icons.camera_alt_outlined,
      activeIcon: Icons.camera_alt_rounded,
    ),
    // Aba de Notificações DESATIVADA (a pedido do usuário).
    // Para reativar, descomente este item e a rota '/alerts' em routes.dart.
    // _TabItem(
    //   path: '/alerts',
    //   label: AppStrings.navAlerts,
    //   icon: Icons.notifications_none_rounded,
    //   activeIcon: Icons.notifications_rounded,
    // ),
    _TabItem(
      path: '/settings',
      label: AppStrings.navSettings,
      icon: Icons.tune_rounded,
      activeIcon: Icons.tune_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;
    final currentIndex = _tabs.indexWhere((t) => location.startsWith(t.path));

    return Scaffold(
      backgroundColor: AppColors.background,
      body: child,
      bottomNavigationBar: _buildNavBar(context, currentIndex),
    );
  }

  Widget _buildNavBar(BuildContext context, int currentIndex) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.border, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: _tabs.asMap().entries.map((entry) {
              final i = entry.key;
              final tab = entry.value;
              final isActive = i == currentIndex;

              return GestureDetector(
                onTap: () => context.go(tab.path),
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: isActive
                        ? AppColors.primary.withOpacity(0.12)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Dot indicator
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: isActive ? 4 : 0,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                      Icon(
                        isActive ? tab.activeIcon : tab.icon,
                        color: isActive
                            ? AppColors.primary
                            : AppColors.textSecondary,
                        size: 22,
                      ),
                      const SizedBox(height: 2),
                      AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 200),
                        style: TextStyle(
                          color: isActive
                              ? AppColors.primary
                              : AppColors.textSecondary,
                          fontSize: 10,
                          fontWeight: isActive
                              ? FontWeight.w700
                              : FontWeight.w400,
                        ),
                        child: Text(tab.label),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}

class _TabItem {
  final String path;
  final String label;
  final IconData icon;
  final IconData activeIcon;

  const _TabItem({
    required this.path,
    required this.label,
    required this.icon,
    required this.activeIcon,
  });
}
