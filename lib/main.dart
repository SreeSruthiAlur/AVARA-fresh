import 'package:avara_astrology_trial/screens/auth_gate.dart';
import 'package:avara_astrology_trial/services/age_profile_service.dart';
import 'package:avara_astrology_trial/services/app_language_service.dart';
import 'package:avara_astrology_trial/services/tts_service.dart';
import 'package:avara_astrology_trial/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Global scaffold messenger key allowing services (like [AvaraApiClient])
/// to show safe floating SnackBars without requiring BuildContext.
final GlobalKey<ScaffoldMessengerState> rootScaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

/// Entry point.
///
/// [dotenv.load] runs before [runApp] so all `.env` values are available
/// synchronously everywhere in the widget tree.
///
/// Authentication routing is handled by [AuthGate], which calls
/// [AuthService.restoreSession] once on startup and routes to either
/// [MainNavigationScaffold] (authenticated) or [LoginScreen] (guest).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await dotenv.load(fileName: '.env', mergeWith: {});
  } catch (e) {
    debugPrint('dotenv load fallback: $e');
  }
  try {
    await AppLanguageService.instance.init();
  } catch (e) {
    debugPrint('AppLanguageService init fallback: $e');
  }
  try {
    await AgeProfileService.instance.loadPreferences();
  } catch (e) {
    debugPrint('AgeProfileService init fallback: $e');
  }
  // Initialize TTS asynchronously without blocking first frame rendering on mobile.
  TtsService.instance.init().catchError((Object e) {
    debugPrint('TtsService init fallback: $e');
  });
  runApp(const AvaraApp());
}

class AvaraApp extends StatelessWidget {
  const AvaraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        AppLanguageService.instance,
        AgeProfileService.instance,
      ]),
      builder: (context, _) {
        final ageTheme = AgeProfileService.instance.activeTheme;

        return MaterialApp(
          title: 'AVARA',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme.copyWith(
            scaffoldBackgroundColor: ageTheme.cardBackground,
            primaryColor: ageTheme.primaryAccent,
            colorScheme: AppTheme.lightTheme.colorScheme.copyWith(
              primary: ageTheme.primaryAccent,
              secondary: ageTheme.secondaryAccent,
            ),
          ),
          builder: (context, child) {
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(ageTheme.textScaleFactor),
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          scaffoldMessengerKey: rootScaffoldMessengerKey,
          // AuthGate checks for a stored JWT; routes to MainNavigationScaffold
          // or LoginScreen accordingly. It also acts as the splash screen while
          // the async session-restore is in flight.
          home: const AuthGate(),
        );
      },
    );
  }
}
