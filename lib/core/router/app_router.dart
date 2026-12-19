import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/login_screen.dart';
import '../../features/booking/booking_screen.dart';
import '../../features/business/business_details_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/my_bookings/my_bookings_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/owner/create_business_screen.dart';
import '../../features/owner/owner_dashboard_screen.dart';
import '../../providers/providers.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(supabaseProvider).auth;
  final refresh = _AuthRefresh(auth.onAuthStateChange);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/',
    // كل ما حالة الدخول تتغير، الـ router يعيد حساب redirect
    refreshListenable: refresh,
    // حارس الدخول: مش مسجل → صفحة الدخول، مسجل وواقف في صفحة الدخول → الرئيسية
    redirect: (context, state) {
      final loggedIn = auth.currentSession != null;
      final atLogin = state.matchedLocation == '/login';
      if (!loggedIn) return atLogin ? null : '/login';
      if (atLogin) return '/';
      return null; // null = سيبه يكمل للصفحة اللي رايحلها
    },
    routes: [
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(path: '/', builder: (_, __) => const HomeScreen()),
      GoRoute(
        path: '/business/:id',
        builder: (_, s) => BusinessDetailsScreen(businessId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/book/:businessId/:serviceId',
        builder: (_, s) => BookingScreen(
          businessId: s.pathParameters['businessId']!,
          serviceId: s.pathParameters['serviceId']!,
        ),
      ),
      GoRoute(path: '/my-bookings', builder: (_, __) => const MyBookingsScreen()),
      GoRoute(path: '/notifications', builder: (_, __) => const NotificationsScreen()),
      GoRoute(path: '/owner', builder: (_, __) => const OwnerDashboardScreen()),
      GoRoute(path: '/owner/new', builder: (_, __) => const CreateBusinessScreen()),
    ],
  );
});

/// بيحول Stream حالة الدخول لـ Listenable عشان GoRouter يفهمه
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(Stream<dynamic> stream) {
    _sub = stream.listen((_) => notifyListeners());
  }
  late final StreamSubscription<dynamic> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
