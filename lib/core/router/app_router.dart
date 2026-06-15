import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/appointments/presentation/screens/new_appointment_screen.dart';
import '../../features/admin/presentation/screens/admin_dashboard.dart';
import '../../features/relationships/presentation/screens/relationship_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/appointments/presentation/screens/appointment_detail_screen.dart';
import '../../features/wheel/presentation/screens/wheel_screen.dart';
import '../providers/supabase_provider.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final supabase = ref.watch(supabaseClientProvider);

  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      final session = supabase.auth.currentSession;
      final isAuthRoute = state.uri.path == '/login' || state.uri.path == '/register';

      if (session == null && !isAuthRoute) {
        return '/login';
      }
      
      if (session != null && isAuthRoute) {
        return '/'; // Go to home if already authenticated
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/profile',
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: '/new-appointment',
        builder: (context, state) => const NewAppointmentScreen(),
      ),
      GoRoute(
        path: '/admin',
        builder: (context, state) => const AdminDashboardScreen(),
      ),
      GoRoute(
        path: '/relationship',
        builder: (context, state) => const RelationshipScreen(),
      ),
      GoRoute(
        path: '/wheel',
        builder: (context, state) => const WheelScreen(),
      ),
      GoRoute(
        path: '/appointment-detail',
        builder: (context, state) {
          final appointment = state.extra as Map<String, dynamic>;
          return AppointmentDetailScreen(appointment: appointment);
        },
      ),
    ],
  );
});
