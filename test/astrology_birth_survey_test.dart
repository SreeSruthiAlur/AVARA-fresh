import 'package:avara_astrology_trial/screens/astrology_chat_screen.dart';
import 'package:avara_astrology_trial/screens/astrology_hub_screen.dart';
import 'package:avara_astrology_trial/screens/explore_topics_screen.dart';
import 'package:avara_astrology_trial/screens/home_screen.dart';
import 'package:avara_astrology_trial/screens/login_screen.dart';
import 'package:avara_astrology_trial/screens/main_navigation_scaffold.dart';
import 'package:avara_astrology_trial/screens/profile_screen.dart';
import 'package:avara_astrology_trial/services/age_profile_service.dart';
import 'package:avara_astrology_trial/services/ai_astrology_service.dart';
import 'package:avara_astrology_trial/services/app_language_service.dart';
import 'package:avara_astrology_trial/services/birth_profile_manager.dart';
import 'package:avara_astrology_trial/services/language_validator.dart';
import 'package:avara_astrology_trial/services/tts_service.dart';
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

  group('Full 5-Language App Localization & Chatbot Language Routing', () {
    test('LanguageValidator supports all 5 languages including Malayalam and Manglish', () {
      expect(
        LanguageValidator.validate('എന്റെ ജാതകം പറയൂ').mode,
        equals(AvaraLanguageMode.malayalam),
      );
      expect(
        LanguageValidator.validate('ente jathakam parayumo').mode,
        equals(AvaraLanguageMode.manglish),
      );
      expect(
        LanguageValidator.validate('నా జాతకం చెప్పండి').mode,
        equals(AvaraLanguageMode.telugu),
      );
      expect(
        LanguageValidator.validate('naa jathakam cheppandi').mode,
        equals(AvaraLanguageMode.tanglish),
      );
      expect(
        LanguageValidator.validate('Explain my horoscope in Tamil').isSupported,
        isFalse,
      );
    });

    test(
        'AIAstrologyService responds in the selected preferredMode even when prompted in English',
        () async {
      dotenv.testLoad(fileInput: 'GROQ_API_KEY=');
      final service = AIAstrologyService(apiKey: '');

      final tePrompt = await service.sendMessage(
        'What does my Moon sign say?',
        preferredMode: AvaraLanguageMode.telugu,
      );
      expect(tePrompt, contains('పుట్టిన తేదీ'));

      final mlPrompt = await service.sendMessage(
        'What does my Moon sign say?',
        preferredMode: AvaraLanguageMode.malayalam,
      );
      expect(mlPrompt, contains('ജനന തീയതി'));

      final tanglishPrompt = await service.sendMessage(
        'What does my Moon sign say?',
        preferredMode: AvaraLanguageMode.tanglish,
      );
      expect(tanglishPrompt, contains('mee birth details'));

      final manglishPrompt = await service.sendMessage(
        'What does my Moon sign say?',
        preferredMode: AvaraLanguageMode.manglish,
      );
      expect(manglishPrompt, contains('Ningalude Vedic birth chart'));
      expect(manglishPrompt, contains('Janana Theeyathi'));

      // Strict Tanglish / Manglish safety replies when preferredMode is set
      final tanglishSafety = await service.sendMessage(
        'nenu eppudu chachipothana?',
        preferredMode: AvaraLanguageMode.tanglish,
      );
      expect(tanglishSafety, contains('vaidya nipunudni kaadhu'));
      expect(tanglishSafety, isNot(contains('medical professional')));

      final manglishSafety = await service.sendMessage(
        'ente aayussu ethra aanu?',
        preferredMode: AvaraLanguageMode.manglish,
      );
      expect(manglishSafety, contains('vazhikaatti mathramaanu'));
      expect(manglishSafety, isNot(contains('medical professional')));

      expect(
        AvaraLanguageMode.tanglish.groqInstructionLabel,
        contains('pure spoken Telugu written strictly in English'),
      );
      expect(
        AvaraLanguageMode.manglish.groqInstructionLabel,
        contains('pure spoken Malayalam written strictly in English'),
      );
    });

    testWidgets(
        'Switching AppLanguage updates ProfileScreen, ExploreTopicsScreen, AstrologyHubScreen, and AstrologyChatScreen UI',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await AppLanguageService.instance.setLanguage(AppLanguage.malayalam);
      await tester.pumpWidget(
        const MaterialApp(home: AstrologyHubScreen(isActive: false)),
      );
      await tester.pump();
      expect(find.text('ചോദ്യം ചോദിക്കുക (ദിനചര്യാ വഴികാട്ടി)'), findsOneWidget);

      await AppLanguageService.instance.setLanguage(AppLanguage.telugu);
      await tester.pump();
      expect(find.text('ప్రశ్న అడగండి (రోజువారీ మార్గదర్శనం)'), findsOneWidget);

      await AppLanguageService.instance.setLanguage(AppLanguage.tanglish);
      await tester.pumpWidget(const MaterialApp(home: ExploreTopicsScreen()));
      await tester.pump();
      expect(find.text('Self-Help Pillars Explore Cheyandi'), findsOneWidget);

      await AppLanguageService.instance.setLanguage(AppLanguage.manglish);
      await tester.pumpWidget(const MaterialApp(home: ProfileScreen(userName: 'Test')));
      await tester.pump();
      expect(find.text('Survey Veendum Cheyyoo'), findsOneWidget);

      await AppLanguageService.instance.setLanguage(AppLanguage.malayalam);
      await tester.pumpWidget(const MaterialApp(home: AstrologyChatScreen()));
      await tester.pump();
      expect(find.text('ദൈനംദിന മാർഗ്ഗനിർദ്ദേശ ചോദ്യങ്ങൾ:'), findsOneWidget);
    });
  });

  group('Mobile Viewport Responsive Layout (No Overflows or Clipped Badges)', () {
    testWidgets(
        'HomeScreen and visualizations render without RenderFlex overflow at 375x812 across Youth, Adult, Senior in Malayalam & Telugu',
        (tester) async {
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;

      for (final lang in [AppLanguage.malayalam, AppLanguage.telugu]) {
        await AppLanguageService.instance.setLanguage(lang);
        for (final group in [AgeGroup.youth, AgeGroup.adult, AgeGroup.senior]) {
          AgeProfileService.instance.setAgeGroup(group);

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: HomeScreen(
                  userName: 'Guest (${group.name})',
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 250));
          final exc = tester.takeException();
          expect(exc, isNull, reason: 'Overflow in ${lang.name} / ${group.name}: $exc');

          // Verify _TappableAvatar never renders "G(" for "Guest (youth)"
          expect(find.text('G('), findsNothing);
        }
      }

      // Verify MainNavigationScaffold compact mobile bottom bar at 375px & desktop phone bezel (412px)
      await AppLanguageService.instance.setLanguage(AppLanguage.malayalam);
      AgeProfileService.instance.setAgeGroup(AgeGroup.youth);
      await tester.pumpWidget(const MaterialApp(home: MainNavigationScaffold()));
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.takeException(), isNull);
      expect(find.text('വിവരങ്ങൾ'), findsOneWidget);

      tester.view.physicalSize = const Size(1280, 900);
      await tester.pumpWidget(
        const MaterialApp(
          home: MobileDeviceFrameWrapper(
            initialMobileMode: true,
            child: MainNavigationScaffold(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.takeException(), isNull);
      expect(find.text('വിവരങ്ങൾ'), findsOneWidget);

      // Also check AstrologyHubScreen, ExploreTopicsScreen, ProfileScreen at 375x812 in Malayalam
      tester.view.physicalSize = const Size(375, 812);
      for (final screen in [
        const AstrologyHubScreen(isActive: false),
        const ExploreTopicsScreen(),
        const ProfileScreen(userName: 'Guest (youth)'),
      ]) {
        await tester.pumpWidget(MaterialApp(home: screen));
        await tester.pump(const Duration(milliseconds: 250));
        expect(tester.takeException(), isNull, reason: 'Overflow in ${screen.runtimeType}');
      }

      // Verify Tanglish & Manglish visualizations render transliterated Telugu/Malayalam (not English fallback) at 375x812
      await AppLanguageService.instance.setLanguage(AppLanguage.tanglish);
      AgeProfileService.instance.setAgeGroup(AgeGroup.youth);
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: HomeScreen(userName: 'Guest (youth)')),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.takeException(), isNull);
      expect(find.text('Samagra Jeevita Pravaham'), findsWidgets);
      expect(find.text('Unified Life Ecosystem'), findsNothing);
      expect(find.textContaining('Ready to Level Up'), findsNothing);

      await AppLanguageService.instance.setLanguage(AppLanguage.manglish);
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: HomeScreen(userName: 'Guest (youth)')),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.takeException(), isNull);
      expect(find.text('Samagra Jeevitha Pravaham'), findsWidgets);
      expect(find.text('Unified Life Ecosystem'), findsNothing);
      expect(find.textContaining('Ready to Level Up'), findsNothing);
    });
  });

  group('Unified Native Voice Routing & Concise Astrology Responses', () {
    test('TtsService.canonicalVoiceLanguage maps Manglish to Malayalam and Tanglish to Telugu', () {
      expect(
        TtsService.canonicalVoiceLanguage(AppLanguage.manglish),
        equals(AppLanguage.malayalam),
      );
      expect(
        TtsService.canonicalVoiceLanguage(AppLanguage.malayalam),
        equals(AppLanguage.malayalam),
      );
      expect(
        TtsService.canonicalVoiceLanguage(AppLanguage.tanglish),
        equals(AppLanguage.telugu),
      );
      expect(
        TtsService.canonicalVoiceLanguage(AppLanguage.telugu),
        equals(AppLanguage.telugu),
      );
      expect(
        TtsService.canonicalVoiceLanguage(AppLanguage.english),
        equals(AppLanguage.english),
      );
    });

    test('AIAstrologyService detects explicit detail requests vs concise default', () {
      expect(AIAstrologyService.wantsDetailedResponse('How is my career this year?'), isFalse);
      expect(AIAstrologyService.wantsDetailedResponse('Mee Moon sign gurinchi cheppandi'), isFalse);
      expect(AIAstrologyService.wantsDetailedResponse('Explain my career chart in detail'), isTrue);
      expect(AIAstrologyService.wantsDetailedResponse('Give me a long answer about Dasha'), isTrue);
      expect(AIAstrologyService.wantsDetailedResponse('vivaramga cheppandi'), isTrue);
      expect(AIAstrologyService.wantsDetailedResponse('vistharamayi parayoo'), isTrue);
    });

    test('AIAstrologyService.extractNativeSpeech strips NATIVE_SPEECH tags and keeps native speech text', () {
      const sample = 'Ningalude Chandra Rashi prakaram manassinu shanthi labhikkum.\n'
          '[NATIVE_SPEECH]നിങ്ങളുടെ ചന്ദ്ര രാശി പ്രകാരം മനസ്സിന് ശാന്തി ലഭിക്കും.[/NATIVE_SPEECH]';
      final (display, speech) = AIAstrologyService.extractNativeSpeech(sample);
      expect(display, equals('Ningalude Chandra Rashi prakaram manassinu shanthi labhikkum.'));
      expect(display.contains('NATIVE_SPEECH'), isFalse);
      expect(speech, equals('നിങ്ങളുടെ ചന്ദ്ര രാശി പ്രകാരം മനസ്സിന് ശാന്തി ലഭിക്കും.'));
    });

    test('AIAstrologyService sets Malayalam/Telugu speech twins for offline Manglish/Tanglish replies', () async {
      dotenv.testLoad(fileInput: 'GROQ_API_KEY=');
      final service = AIAstrologyService(apiKey: '');

      final manglishPrompt = await service.sendMessage(
        'How is my career?',
        preferredMode: AvaraLanguageMode.manglish,
      );
      expect(manglishPrompt, contains('Janana Theeyathi'));
      expect(service.lastSpeechMode, equals(AvaraLanguageMode.malayalam));
      expect(service.lastSpeechText, contains('ജനന തീയതി'));

      final tanglishPrompt = await service.sendMessage(
        'How is my career?',
        preferredMode: AvaraLanguageMode.tanglish,
      );
      expect(tanglishPrompt, contains('Puttina Thedhi'));
      expect(service.lastSpeechMode, equals(AvaraLanguageMode.telugu));
      expect(service.lastSpeechText, contains('పుట్టిన తేదీ'));
    });
  });
}
