import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../providers/providers.dart';
import '../../screens/login_screen.dart';
import '../../screens/interviews_screen.dart';
import '../../screens/schedule_screen.dart';
import '../../screens/insights_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authProvider);

  return GoRouter(
    initialLocation: '/interviews',
    redirect: (context, state) {
      final isLoggedIn = auth != null;
      final isLoginRoute = state.matchedLocation == '/login';

      if (!isLoggedIn && !isLoginRoute) return '/login';
      if (isLoggedIn && isLoginRoute) return '/interviews';
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        pageBuilder: (ctx, state) => CustomTransitionPage(
          child: const LoginScreen(),
          transitionsBuilder: (ctx, animation, _, child) =>
              FadeTransition(opacity: animation, child: child),
        ),
      ),
      GoRoute(
        path: '/interviews',
        pageBuilder: (ctx, state) => CustomTransitionPage(
          child: const InterviewsScreen(),
          transitionsBuilder: _slideTransition,
        ),
      ),
      GoRoute(
        path: '/schedule',
        pageBuilder: (ctx, state) => CustomTransitionPage(
          child: const ScheduleScreen(),
          transitionsBuilder: _slideTransition,
        ),
      ),
      GoRoute(
        path: '/insights',
        pageBuilder: (ctx, state) => CustomTransitionPage(
          child: const InsightsScreen(),
          transitionsBuilder: _slideTransition,
        ),
      ),
    ],
  );
});

Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)
    get _slideTransition => (ctx, animation, _, child) {
      final tween = Tween<Offset>(
        begin: const Offset(0.03, 0),
        end: Offset.zero,
      ).chain(CurveTween(curve: Curves.easeOut));

      return SlideTransition(
        position: animation.drive(tween),
        child: FadeTransition(opacity: animation, child: child),
      );
    };
