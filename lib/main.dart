import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/providers.dart';
import '../utils/theme.dart';
import '../utils/router.dart';

void main() {
  runApp(const ProviderScope(child: AggieBriefApp()));
}

class AggieBriefApp extends ConsumerWidget {
  const AggieBriefApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    // Load auth state from SharedPreferences on startup
    ref.watch(_authInitProvider);

    return MaterialApp.router(
      title: 'AggieBrief',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      routerConfig: router,
    );
  }
}

// One-time init to restore session
final _authInitProvider = FutureProvider<void>((ref) async {
  await ref.read(authProvider.notifier).loadFromPrefs();
});
