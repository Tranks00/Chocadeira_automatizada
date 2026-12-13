import 'package:go_router/go_router.dart';
import '../features/dashboard/presentation/dashboard_page.dart';
import '../features/charts/presentation/charts_page.dart';
import '../features/camera/presentation/camera_page.dart';
// import '../features/alerts/presentation/alerts_page.dart'; // aba desativada
import '../features/settings/presentation/settings_page.dart';
import '../shared/widgets/main_scaffold.dart';

class AppRouter {
  static final router = GoRouter(
    initialLocation: '/dashboard',
    routes: [
      ShellRoute(
        builder: (context, state, child) => MainScaffold(child: child),
        routes: [
          GoRoute(
            path: '/dashboard',
            name: 'dashboard',
            builder: (context, state) => const DashboardPage(),
          ),
          GoRoute(
            path: '/charts',
            name: 'charts',
            builder: (context, state) => const ChartsPage(),
          ),
          GoRoute(
            path: '/camera',
            name: 'camera',
            builder: (context, state) => const CameraPage(),
          ),
          // Aba de Notificações DESATIVADA (a pedido do usuário).
          // GoRoute(
          //   path: '/alerts',
          //   name: 'alerts',
          //   builder: (context, state) => const AlertsPage(),
          // ),
          GoRoute(
            path: '/settings',
            name: 'settings',
            builder: (context, state) => const SettingsPage(),
          ),
        ],
      ),
    ],
  );
}
