import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'shared/providers/app_providers.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Render frame 0 immediately; SplashScreen initializes Supabase & checks session
  // in parallel with its smooth entrance animation (PRD §6.1: < 2s cold start, zero flash).
  runApp(
    ProviderScope(
      overrides: [
        enableBootSplashProvider.overrideWithValue(true),
        initializeSupabaseInSplashProvider.overrideWithValue(true),
      ],
      child: const ZetraxApp(),
    ),
  );
}
