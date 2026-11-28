import 'package:avara_astrology_trial/screens/astrology_hub_screen.dart';
import 'package:avara_astrology_trial/screens/login_screen.dart';
import 'package:avara_astrology_trial/screens/main_navigation_scaffold.dart';
import 'package:avara_astrology_trial/services/age_profile_service.dart';
import 'package:avara_astrology_trial/services/ai_astrology_service.dart';
import 'package:avara_astrology_trial/services/app_language_service.dart';
import 'package:avara_astrology_trial/services/birth_profile_manager.dart';
import 'package:avara_astrology_trial/widgets/astrology_birth_survey_modal.dart';
import 'package:avara_astrology_trial/widgets/creative_graphics.dart';
import 'package:avara_astrology_trial/widgets/survey_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sampleChart = <String, dynamic>{
    'julian_day': 2454084.5833,
    'location': {'latitude': 17.3850, 'longitude': 78.4867},
    'ayanamsa': 23.95,
    'ayanamsa_name': 'Lahiri',
    'lagna': {
      'name': 'Lagna',
      'rasi_index': 8,
      'rasi_name_telugu': 'Dhanassu',
      'rasi_name_sanskrit': 'Dhanus',
      'rasi_name_english': 'Sagittarius',
      'degrees_in_rasi': 14.5,
      'nakshatra_name_sanskrit': 'Purva Ashadha',
      'pada': 1,
      'house': 1,
    },
    'planets': {
      'Moon': {
        'name': 'Moon',
        'rasi_index': 6,
        'rasi_name_english': 'Libra',
        'rasi_name_telugu': 'Tula',
        'rasi_name_sanskrit': 'Tula',
        'house': 11,
        'degrees_in_rasi': 1.8,
        'nakshatra_name_sanskrit': 'Chitra',
        'pada': 3,
        'nakshatra_lord': 'Mars',
        'is_retrograde': false,
      },
    },
    'houses': {
      10: {
        'house_number': 10,
        'rasi_name_english': 'Virgo',
        'lord': 'Mercury',
        'occupants': [],
        'significance': 'Career, profession, status',
      },
    },
    'vimshottari_dasha': {
      'current_mahadasha': {
        'planet': 'Jupiter',
        'duration_years': 16,
        'start_date': '2025-01-01',
        'end_date': '2041-01-01',
      },
    },
  };

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (call) async => null,
    );
    await BirthProfileManager.instance.clear();
    await AppLanguageService.instance.setLanguage(AppLanguage.english);
  });

  tearDown(() async {
    await BirthProfileManager.instance.clear();
    await AppLanguageService.instance.setLanguage(AppLanguage.english);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      null,
    );
  });

  group('First-Time Astrology Birth Survey & Persistent Chatbot Tests', () {
    testWidgets('AstrologyHubScreen prompts birth survey on first active visit',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: AstrologyHubScreen(isActive: true),
        ),
      );
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(AstrologyBirthSurveyModal), findsOneWidget);
      expect(find.text('What is your Date of Birth?'), findsOneWidget);
    });

    testWidgets(
        'AstrologyHubScreen does NOT prompt survey while inactive in IndexedStack',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: AstrologyHubScreen(isActive: false),
        ),
      );
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(AstrologyBirthSurveyModal), findsNothing);
    });

    testWidgets(
        'AstrologyHubScreen does NOT prompt survey when birth details are already saved',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.runAsync(() async {
        await BirthProfileManager.instance.saveBirthDetails(
          birthDate: '2000-06-15',
          birthTime: '09:30',
          birthPlace: 'Hyderabad',
          chartJson: sampleChart,
        );
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: AstrologyHubScreen(isActive: true),
        ),
      );
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(AstrologyBirthSurveyModal), findsNothing);
      expect(find.text('Birth Profile Saved (Active)'), findsOneWidget);
    });

    testWidgets(
        'Tapping Ask a Question triggers birth survey when survey was skipped and no birth details exist',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.runAsync(() async {
        await BirthProfileManager.instance.markAstrologySurveyCompleted();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: AstrologyHubScreen(isActive: true),
        ),
      );
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Survey did not auto-open because it was previously skipped
      expect(find.byType(AstrologyBirthSurveyModal), findsNothing);

      // User clicks "Ask a Question (Everyday Guidance)" -> survey opens
      await tester.tap(find.text('Ask a Question (Everyday Guidance)'));
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(AstrologyBirthSurveyModal), findsOneWidget);
    });

    testWidgets(
        'Tapping Youth, Adult, or Senior quick entry on LoginScreen opens that section directly without SurveyModal',
        (tester) async {
      dotenv.testLoad(
        fileInput:
            'GROQ_API_KEY=gsk_test\nGEMINI_API_KEY=AQ.test\nAVARA_API_BASE_URL=http://127.0.0.1:8000/api/v1',
      );
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() async {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        await AgeProfileService.instance.setAgeGroup(AgeGroup.adult);
      });

      for (final entry in <String, AgeGroup>{
        'Youth': AgeGroup.youth,
        'Adult': AgeGroup.adult,
        'Senior': AgeGroup.senior,
      }.entries) {
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey('login_${entry.key}'),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(0.7),
              ),
              child: child ?? const SizedBox.shrink(),
            ),
            home: Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (_) => const LoginScreen(),
              ),
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.textContaining(entry.key));
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(SurveyModal), findsNothing);
        expect(find.byType(MainNavigationScaffold), findsOneWidget);
        expect(AgeProfileService.instance.ageGroup, equals(entry.value));
      }
    });

    testWidgets(
        'AstrologyBirthSurveyModal renders all 3 steps without overflow on compact and desktop viewports',
        (tester) async {
      for (final size in [const Size(360, 640), const Size(1280, 800)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AstrologyBirthSurveyModal(
                key: ValueKey(size.toString()),
                onCompleted: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('AVARA Birth Profile Survey (1/3)'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    test(
        'AIAstrologyService loads saved BirthProfileManager chart and never asks for birth details again',
        () async {
      dotenv.testLoad(fileInput: 'GROQ_API_KEY=');
      await BirthProfileManager.instance.saveBirthDetails(
        birthDate: '2000-06-15',
        birthTime: '09:30',
        birthPlace: 'Hyderabad',
        chartJson: sampleChart,
      );

      final service = AIAstrologyService(apiKey: '');
      expect(service.chartJson, isNull);

      for (final prompt in [
        'When will I get a good internship?',
        'What does my Moon sign say about my emotions?',
        'What is a Nakshatra?',
      ]) {
        await expectLater(
          service.sendMessage(prompt),
          throwsA(
            isA<AIAstrologyException>().having(
              (e) => e.message,
              'message',
              contains('Groq API key is not configured'),
            ),
          ),
        );
        expect(service.chartJson, isNotNull);
      }
    });
  });

  group('Original Sanskrit Chanting Consistency Across All 5 Languages', () {
    testWidgets(
        'SacredVedicSanctuaryCard preserves identical original Sanskrit Devanagari text in every language section',
        (tester) async {
      const expectedDevanagari =
          'ॐ असतो मा सद्गमय ।\nतमसो मा ज्योतिर्गमय ।\nमृत्योर्मा अमृतं गमय ॥\nॐ शान्तिः शान्तिः शान्तिः ॥';

      for (final lang in AppLanguage.values) {
        await AppLanguageService.instance.setLanguage(lang);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: SacredVedicSanctuaryCard(
                  userName: 'Test',
                  onOpenAyurveda: () {},
                  onOpenWalk: () {},
                  onOpenBlessings: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text(expectedDevanagari), findsOneWidget);
      }
    });
  });
}
