import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:avara_astrology_trial/services/app_language_service.dart';
import 'package:avara_astrology_trial/services/web_audio_stub.dart'
    if (dart.library.js) 'package:avara_astrology_trial/services/web_audio_web.dart';

/// Text-To-Speech (TTS) Voice Synthesis Engine for AVARA.
///
/// Converts AI predictions, astrological insights, and system confirmations
/// into natural spoken voice so that users who cannot type or read can listen
/// to the app's responses in their preferred language (Telugu, Tanglish, English).
class TtsService extends ChangeNotifier {
  TtsService._();
  static final TtsService instance = TtsService._();

  final FlutterTts _tts = FlutterTts();
  bool _isInitialized = false;
  bool _isSpeaking = false;
  bool get isSpeaking => _isSpeaking;

  String? _currentlySpeakingText;
  String? get currentlySpeakingText => _currentlySpeakingText;

  Future<void> init() async {
    if (_isInitialized) return;
    try {
      await _tts.setSpeechRate(0.48);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);

      _tts.setStartHandler(() {
        _isSpeaking = true;
        notifyListeners();
      });

      _tts.setCompletionHandler(() {
        _isSpeaking = false;
        _currentlySpeakingText = null;
        notifyListeners();
      });

      _tts.setErrorHandler((msg) {
        debugPrint('🔊 [AVARA TTS Error]: $msg');
        _isSpeaking = false;
        _currentlySpeakingText = null;
        notifyListeners();
      });

      _tts.setCancelHandler(() {
        _isSpeaking = false;
        _currentlySpeakingText = null;
        notifyListeners();
      });

      _isInitialized = true;
    } catch (e) {
      debugPrint('🔊 [AVARA TTS Init Exception]: $e');
    }
  }

  /// Speaks the given text aloud in the user's selected language.
  /// Automatically strips out raw markdown and technical tags.
  /// Canonical spoken-voice language: Tanglish speaks Telugu voice, Manglish speaks Malayalam voice.
  static AppLanguage canonicalVoiceLanguage(AppLanguage lang) {
    return switch (lang) {
      AppLanguage.tanglish => AppLanguage.telugu,
      AppLanguage.manglish => AppLanguage.malayalam,
      _ => lang,
    };
  }

  Future<void> speak(String text, {AppLanguage? language}) async {
    await init();
    final clean = _cleanForSpeech(text);
    if (clean.isEmpty) return;

    final lang = canonicalVoiceLanguage(
      language ?? AppLanguageService.instance.currentLanguage,
    );

    try {
      await _tts.stop();

      // On Web, route Malayalam and Telugu (including Manglish/Tanglish unified to ml/te) through authentic neural Indian voices
      if (kIsWeb &&
          (lang == AppLanguage.malayalam || lang == AppLanguage.telugu)) {
        _currentlySpeakingText = text;
        _isSpeaking = true;
        notifyListeners();
        final langCode = switch (lang) {
          AppLanguage.malayalam => 'ml',
          AppLanguage.telugu => 'te',
          _ => 'en',
        };
        playDynamicTtsWeb(clean, langCode);
        return;
      }

      // Configure locale
      if (lang == AppLanguage.telugu) {
        await _tts.setLanguage('te-IN');
      } else if (lang == AppLanguage.malayalam) {
        await _tts.setLanguage('ml-IN');
      } else {
        await _tts.setLanguage('en-IN');
      }

      _currentlySpeakingText = text;
      _isSpeaking = true;
      notifyListeners();

      await _tts.speak(clean);
    } catch (e) {
      debugPrint('🔊 [AVARA TTS Speak Exception]: $e');
      _isSpeaking = false;
      notifyListeners();
    }
  }

  bool _isSpeakingTranslation = false;
  bool get isSpeakingTranslation => _isSpeakingTranslation;

  /// Stops current speech output.
  Future<void> stop() async {
    if (kIsWeb) {
      stopSacredChantWeb();
    }
    try {
      await _tts.stop();
      _isSpeaking = false;
      _isSpeakingTranslation = false;
      _currentlySpeakingText = null;
      notifyListeners();
    } catch (_) {
      _isSpeaking = false;
      _isSpeakingTranslation = false;
      notifyListeners();
    }
  }

  /// Plays the authentic Vedic singing bowl chime and chants the sacred mantra.
  Future<void> playSacredChant(String sanskrit, [String translation = '']) async {
    if (kIsWeb) {
      playSacredChantWeb(sanskrit, translation);
      _isSpeaking = true;
      _isSpeakingTranslation = false;
      _currentlySpeakingText = sanskrit;
      notifyListeners();
    } else {
      await speak(sanskrit, language: AppLanguage.english);
    }
  }

  /// Plays natural human voice translation for the specified mantra in the chosen language.
  Future<void> playTranslationVoice({
    required String mantraKey,
    required String langCode, // 'en', 'te', 'tanglish', 'ml', 'manglish'
    required String fallbackText,
  }) async {
    final normalizedCode = switch (langCode) {
      'tanglish' => 'te',
      'manglish' => 'ml',
      _ => langCode,
    };
    final lang = switch (normalizedCode) {
      'te' => AppLanguage.telugu,
      'ml' => AppLanguage.malayalam,
      _ => AppLanguage.english,
    };

    if (kIsWeb) {
      playTranslationAudioWeb(mantraKey, normalizedCode);
      _isSpeaking = true;
      _isSpeakingTranslation = true;
      _currentlySpeakingText = fallbackText;
      notifyListeners();
    } else {
      await speak(fallbackText, language: lang);
    }
  }

  /// Rings the sacred temple brass bell chime (for Japa Mala bead counting).
  void playTempleBell() {
    if (kIsWeb) {
      playTempleBellWeb();
    }
  }

  /// Toggles speech for a specific text message (e.g. from an audio play button).
  Future<void> toggleSpeak(String text, {AppLanguage? language}) async {
    if (_isSpeaking && _currentlySpeakingText == text) {
      await stop();
    } else {
      await speak(text, language: language);
    }
  }

  /// Strips out markdown syntax, Kundli tags, emojis, and links for natural reading.
  static String _cleanForSpeech(String raw) {
    return raw
        .replaceAll(RegExp(r'\[RENDER_SQUARE_KUNDLI\]'), '')
        .replaceAll(RegExp(r'\[.*?\]\(.*?\)'), '')
        .replaceAll(RegExp(r'[*_#`~>]'), '')
        .replaceAll(RegExp(r'\n+'), '. ')
        .trim();
  }
}
