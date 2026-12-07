import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:avara_astrology_trial/services/app_language_service.dart';
import 'package:avara_astrology_trial/services/web_audio_stub.dart'
    if (dart.library.js) 'package:avara_astrology_trial/services/web_audio_web.dart';

/// Text-To-Speech (TTS) & Sacred Audio Engine for AVARA.
///
/// Uses authentic bundled YouTube/studio mantra recordings on both Web and Android,
/// and neural Edge TTS voices (with local device fallback) for dynamic speech.
class TtsService extends ChangeNotifier {
  TtsService._();
  static final TtsService instance = TtsService._();

  static const MethodChannel _androidAudioChannel = MethodChannel('com.avara/audio');

  final FlutterTts _tts = FlutterTts();
  bool _isInitialized = false;
  bool _isSpeaking = false;
  bool get isSpeaking => _isSpeaking;

  String? _currentlySpeakingText;
  String? get currentlySpeakingText => _currentlySpeakingText;

  static bool get _isAndroidNative =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> init() async {
    if (_isInitialized) return;
    try {
      if (_isAndroidNative) {
        _androidAudioChannel.setMethodCallHandler((call) async {
          if (call.method == 'onPlaybackCompleted') {
            _isSpeaking = false;
            _isSpeakingTranslation = false;
            _currentlySpeakingText = null;
            notifyListeners();
          } else if (call.method == 'onDynamicTtsError') {
            final args = call.arguments as Map?;
            final text = args?['text']?.toString() ?? '';
            final code = args?['langCode']?.toString() ?? 'en';
            await _speakViaDeviceTts(text, _appLanguageFromCode(code));
          } else if (call.method == 'onAssetAudioError') {
            _isSpeaking = false;
            _isSpeakingTranslation = false;
            _currentlySpeakingText = null;
            notifyListeners();
          }
        });
      }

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

  /// Resolves the exact bundled sacred Sanskrit chant asset matching web/index.html.
  static String sacredChantAssetFor(String sanskritText) {
    final query = sanskritText.toLowerCase();
    if (query.contains('gayatri') ||
        query.contains('गायत्री') ||
        query.contains('bhur') ||
        query.contains('savitur')) {
      return 'assets/audio/gayatri_mantra.m4a';
    }
    if (query.contains('tryambakam') ||
        query.contains('mrityunjaya') ||
        query.contains('त्र्यम्बकं')) {
      return 'assets/audio/maha_mrityunjaya.m4a';
    }
    return 'assets/audio/asato_ma_sanskrit.m4a';
  }

  /// Resolves the exact bundled spoken mantra translation asset matching web/index.html.
  static String translationAssetFor(String mantraKey, String langCode) {
    final normalizedCode = switch (langCode) {
      'tanglish' || 'te' => 'te',
      'manglish' || 'ml' => 'ml',
      _ => 'en',
    };
    final safeKey = mantraKey.trim().isEmpty ? 'asato_ma' : mantraKey.trim();
    return 'assets/audio/${safeKey}_meaning_$normalizedCode.mp3';
  }

  static AppLanguage _appLanguageFromCode(String code) {
    return switch (code) {
      'te' || 'tanglish' => AppLanguage.telugu,
      'ml' || 'manglish' => AppLanguage.malayalam,
      _ => AppLanguage.english,
    };
  }

  static List<String> _splitTtsChunks(String text) {
    final normalized = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.isEmpty) return const [];
    final rawParts = normalized.split(RegExp(r'(?<=[.!?।\n])\s+'));
    final chunks = <String>[];
    var current = '';
    for (final raw in rawParts) {
      final part = raw.trim();
      if (part.isEmpty) continue;
      if ((current.isNotEmpty ? current.length + 1 : 0) + part.length <= 130) {
        current = current.isNotEmpty ? '$current $part' : part;
      } else {
        if (current.isNotEmpty) chunks.add(current);
        if (part.length <= 130) {
          current = part;
        } else {
          final words = part.split(RegExp(r'\s+'));
          current = '';
          for (final w in words) {
            if ((current.isNotEmpty ? current.length + 1 : 0) + w.length <= 130) {
              current = current.isNotEmpty ? '$current $w' : w;
            } else {
              if (current.isNotEmpty) chunks.add(current);
              current = w;
            }
          }
        }
      }
    }
    if (current.isNotEmpty) chunks.add(current);
    return chunks;
  }

  static String _resolvedBackendBaseUrl() {
    var base = 'https://avara-m7sf.onrender.com/api/v1';
    try {
      if (dotenv.isInitialized) {
        final configured = dotenv.get('AVARA_API_BASE_URL', fallback: '').trim();
        if (configured.isNotEmpty) {
          base = configured.replaceAll(RegExp(r'/+$'), '');
        }
      }
    } catch (_) {}
    return base;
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
      if (_isAndroidNative) {
        try {
          await _androidAudioChannel.invokeMethod('stopAll');
        } catch (_) {}
      }

      final langCode = switch (lang) {
        AppLanguage.malayalam => 'ml',
        AppLanguage.telugu => 'te',
        _ => 'en',
      };

      // On Web, route Malayalam and Telugu (including Manglish/Tanglish unified to ml/te) through authentic neural Indian voices
      if (kIsWeb &&
          (lang == AppLanguage.malayalam || lang == AppLanguage.telugu)) {
        _currentlySpeakingText = text;
        _isSpeaking = true;
        notifyListeners();
        playDynamicTtsWeb(clean, langCode);
        return;
      }

      // On Android APK, use the exact same Edge neural voice endpoint (with device TTS fallback if offline)
      if (_isAndroidNative) {
        final chunks = _splitTtsChunks(clean);
        if (chunks.isNotEmpty) {
          final base = _resolvedBackendBaseUrl();
          final urls = chunks
              .map((c) => '$base/tts/synthesize?text=${Uri.encodeQueryComponent(c)}&lang=$langCode')
              .toList(growable: false);
          try {
            _currentlySpeakingText = text;
            _isSpeaking = true;
            notifyListeners();
            await _androidAudioChannel.invokeMethod('playUrlQueue', {
              'urls': urls,
              'fallbackText': clean,
              'langCode': langCode,
            });
            return;
          } catch (_) {
            // Fall through to local flutter_tts if native channel unavailable
          }
        }
      }

      _currentlySpeakingText = text;
      await _speakViaDeviceTts(clean, lang);
    } catch (e) {
      debugPrint('🔊 [AVARA TTS Speak Exception]: $e');
      _isSpeaking = false;
      notifyListeners();
    }
  }

  Future<void> _speakViaDeviceTts(String clean, AppLanguage lang) async {
    try {
      if (lang == AppLanguage.telugu) {
        await _tts.setLanguage('te-IN');
      } else if (lang == AppLanguage.malayalam) {
        await _tts.setLanguage('ml-IN');
      } else {
        await _tts.setLanguage('en-IN');
      }

      _isSpeaking = true;
      notifyListeners();
      await _tts.speak(clean);
    } catch (e) {
      debugPrint('🔊 [AVARA Device TTS Fallback Exception]: $e');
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
    } else if (_isAndroidNative) {
      try {
        await _androidAudioChannel.invokeMethod('stopAll');
      } catch (_) {}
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
    await init();
    if (kIsWeb) {
      playSacredChantWeb(sanskrit, translation);
      _isSpeaking = true;
      _isSpeakingTranslation = false;
      _currentlySpeakingText = sanskrit;
      notifyListeners();
    } else if (_isAndroidNative) {
      await _tts.stop();
      final assetPath = sacredChantAssetFor(sanskrit);
      try {
        await _androidAudioChannel.invokeMethod('playSacredBowl');
        await _androidAudioChannel.invokeMethod('playAssetAudio', {
          'assetPath': assetPath,
        });
        _isSpeaking = true;
        _isSpeakingTranslation = false;
        _currentlySpeakingText = sanskrit;
        notifyListeners();
        return;
      } catch (e) {
        debugPrint('🔊 [AVARA Android Sacred Chant Error]: $e');
      }
      await speak(sanskrit, language: AppLanguage.english);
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
    await init();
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
    } else if (_isAndroidNative) {
      await _tts.stop();
      final assetPath = translationAssetFor(mantraKey, normalizedCode);
      try {
        await _androidAudioChannel.invokeMethod('playAssetAudio', {
          'assetPath': assetPath,
        });
        _isSpeaking = true;
        _isSpeakingTranslation = true;
        _currentlySpeakingText = fallbackText;
        notifyListeners();
        return;
      } catch (e) {
        debugPrint('🔊 [AVARA Android Translation Audio Error]: $e');
      }
      await speak(fallbackText, language: lang);
    } else {
      await speak(fallbackText, language: lang);
    }
  }

  /// Rings the sacred temple brass bell chime (for Japa Mala bead counting).
  void playTempleBell() {
    if (kIsWeb) {
      playTempleBellWeb();
    } else if (_isAndroidNative) {
      _androidAudioChannel.invokeMethod('playTempleBell').catchError((_) {});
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
