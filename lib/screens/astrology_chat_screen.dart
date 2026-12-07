import 'dart:math' as math;
import 'dart:typed_data';

import 'package:avara_astrology_trial/services/age_profile_service.dart';
import 'package:avara_astrology_trial/services/ai_astrology_service.dart';
import 'package:avara_astrology_trial/services/app_language_service.dart';
import 'package:avara_astrology_trial/services/astrology_chart_helper.dart';
import 'package:avara_astrology_trial/services/birth_profile_manager.dart';
import 'package:avara_astrology_trial/services/language_validator.dart';
import 'package:avara_astrology_trial/services/tts_service.dart';
import 'package:avara_astrology_trial/telugu_kundali.dart';
import 'package:avara_astrology_trial/theme/app_colors.dart';
import 'package:avara_astrology_trial/widgets/astrology_birth_survey_modal.dart';
import 'package:avara_astrology_trial/widgets/fact_popup.dart';
import 'package:avara_astrology_trial/widgets/keyword_glossary_modal.dart';
import 'package:avara_astrology_trial/widgets/language_selector_sheet.dart';
import 'package:avara_astrology_trial/widgets/square_kundli_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:sweph/sweph.dart' show AssetLoader;

// ---------------------------------------------------------------------------
// Data model for a single message in the thread
// ---------------------------------------------------------------------------

enum _MessageSender { user, ai }

class _ChatMessage {
  _ChatMessage({
    required this.text,
    required this.sender,
    this.speechText,
    this.speechLanguage,
    this.isDefaultGreeting = false,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  final String text;
  final _MessageSender sender;
  final String? speechText;
  final AppLanguage? speechLanguage;
  final bool isDefaultGreeting;
  final DateTime timestamp;
}

// ---------------------------------------------------------------------------
// Screen
// ---------------------------------------------------------------------------

/// AVARA's chat-first Jyotisha interface.
///
/// **Chat-first** (standalone): Launch with no [chartJson]. AVARA will ask for
/// birth details when needed and compute the chart automatically via Gemini
/// function calling + the local sweph math engine.
///
/// **Chart-first** (from Birth Profile): Pass [chartJson]. AVARA silently
/// pre-loads it and answers personal questions immediately.
class AstrologyChatScreen extends StatefulWidget {
  const AstrologyChatScreen({
    super.key,
    this.chartJson, // now optional — null means chat-first mode
    this.apiKey = '',
    this.initialQuestion,
  });

  /// Optional pre-computed kundali from the Birth Profile screen.
  /// When null, AVARA requests birth details conversationally.
  final Map<String, dynamic>? chartJson;

  /// Google AI Studio API key. Pass this securely from your app config.
  final String apiKey;

  /// Optional question to auto-submit immediately upon opening.
  final String? initialQuestion;

  @override
  State<AstrologyChatScreen> createState() => _AstrologyChatScreenState();
}

class _AstrologyChatScreenState extends State<AstrologyChatScreen>
    with TickerProviderStateMixin {
  // Service & state
  late final AIAstrologyService _service;
  final List<_ChatMessage> _messages = [];
  bool _isThinking = false;
  String? _errorMessage;

  // Input controller
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _inputFocusNode = FocusNode();
  Future<void>? _profileLoadFuture;
  bool _surveyCheckedInChat = false;

  // Suggestion chips dynamically tailored to user's age and language
  List<String> get _currentSuggestions =>
      AgeProfileService.instance.getChatSuggestions();

  @override
  void initState() {
    super.initState();
    _service = AIAstrologyService(
      apiKey: widget.apiKey,
      chartGenerator: _generateChart, // inject the sweph engine callback
    );

    // If a chart was passed (or already cached from the Astrology Birth Survey),
    // pre-load it immediately so AVARA answers personal questions without asking for birth details.
    final preloadedChart =
        widget.chartJson ?? BirthProfileManager.instance.cachedChart;
    final hasExactTime = widget.chartJson != null
        ? true
        : (BirthProfileManager.instance.hasBirthDetails
            ? BirthProfileManager.instance.hasExactTime
            : true);

    if (preloadedChart != null) {
      _service.preloadChart(preloadedChart, hasExactTime: hasExactTime);
    } else {
      _profileLoadFuture = _loadStoredProfileIfAvailable();
    }

    // Dynamic greeting based on active language and whether chart is available
    final hasChart = preloadedChart != null;
    final initialLang = AppLanguageService.instance.currentLanguage;
    final initialVoiceLang = TtsService.canonicalVoiceLanguage(initialLang);
    _messages.add(
      _ChatMessage(
        text: _buildGreetingText(initialLang, hasChart),
        speechText: initialVoiceLang == initialLang
            ? null
            : _buildGreetingText(initialVoiceLang, hasChart),
        speechLanguage: initialVoiceLang,
        sender: _MessageSender.ai,
        isDefaultGreeting: true,
      ),
    );

    // If an initial voice question was provided, automatically submit it
    if (widget.initialQuestion != null &&
        widget.initialQuestion!.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _inputController.text = widget.initialQuestion!.trim();
          _sendMessage();
        }
      });
    }
  }

  Future<void> _loadStoredProfileIfAvailable() async {
    final stored = await BirthProfileManager.instance.loadBirthDetails();
    if (!mounted) return;

    if (stored != null) {
      final hasExactTime = (stored['birth_time'] ?? '').isNotEmpty;
      if (BirthProfileManager.instance.cachedChart != null) {
        _service.preloadChart(
          BirthProfileManager.instance.cachedChart!,
          hasExactTime: hasExactTime,
        );
      } else {
        try {
          final chart = await AstrologyChartHelper.calculateFromStored(stored);
          if (chart != null) {
            await BirthProfileManager.instance.saveBirthDetails(
              birthDate: stored['birth_date']!,
              birthTime: stored['birth_time'] ?? '',
              birthPlace: stored['birth_place']!,
              chartJson: chart,
            );
            if (mounted) {
              _service.preloadChart(chart, hasExactTime: hasExactTime);
            }
          }
        } catch (_) {}
      }
      return;
    }

    // If user jumped straight to chat without visiting the Astrology Hub first,
    // prompt once with the Birth Profile survey so they aren't asked every turn.
    final completed =
        await BirthProfileManager.instance.isAstrologySurveyCompleted();
    if (!mounted || completed || _surveyCheckedInChat) return;
    _surveyCheckedInChat = true;
    await AstrologyBirthSurveyModal.show(
      context,
      onCompleted: () {
        if (!mounted) return;
        final chart = BirthProfileManager.instance.cachedChart;
        if (chart != null) {
          _service.preloadChart(
            chart,
            hasExactTime: BirthProfileManager.instance.hasExactTime,
          );
        }
      },
    );
  }

  @override
  void dispose() {
    TtsService.instance.stop();
    _inputController.dispose();
    _scrollController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Core send logic
  // ---------------------------------------------------------------------------

  Future<void> _sendMessage() async {
    final text = _inputController.text.trim();
    if (text.isEmpty || _isThinking) return;

    _inputController.clear();
    setState(() {
      _messages.add(_ChatMessage(text: text, sender: _MessageSender.user));
      _isThinking = true;
      _errorMessage = null;
    });
    _scrollToBottom();

    try {
      if (_profileLoadFuture != null && _service.chartJson == null) {
        await _profileLoadFuture;
      }
      final activeLang = AppLanguageService.instance.currentLanguage;
      final preferredMode = LanguageValidator.modeFromAppLanguage(activeLang);
      // sendMessage() handles pre-loaded chart injection, preferred output language,
      // and the full geocoding -> chart -> model loop internally.
      var response = await _service.sendMessage(
        text,
        preferredMode: preferredMode,
      );
      response = AIAstrologyService.sanitizeModelOutput(response);
      if (response.trim().isEmpty) {
        response = _service.buildDeterministicFallbackResponse(
          userPrompt: text,
          languageMode: preferredMode,
        );
      }
      if (!mounted) return;
      final voiceLang = _service.lastSpeechMode != null
          ? _appLanguageFromMode(_service.lastSpeechMode!)
          : TtsService.canonicalVoiceLanguage(activeLang);
      final rawSpeech = (_service.lastSpeechText != null &&
              _service.lastSpeechText!.trim().isNotEmpty)
          ? _service.lastSpeechText!
          : response;
      final speechPayload =
          rawSpeech.replaceAll('[RENDER_SQUARE_KUNDLI]', '').trim();
      setState(() {
        _messages.add(
          _ChatMessage(
            text: response,
            speechText: speechPayload,
            speechLanguage: voiceLang,
            sender: _MessageSender.ai,
          ),
        );
        _isThinking = false;
      });
      // Speak AI response immediately using unified native voice (Manglish -> Malayalam, Tanglish -> Telugu)
      TtsService.instance.speak(speechPayload, language: voiceLang);
    } on AIAstrologyException catch (_) {
      if (!mounted) return;
      final activeLang = AppLanguageService.instance.currentLanguage;
      final mode = LanguageValidator.modeFromAppLanguage(activeLang);
      final fallback = _service.buildDeterministicFallbackResponse(
        userPrompt: text,
        languageMode: mode,
      );
      final voiceLang = _service.lastSpeechMode != null
          ? _appLanguageFromMode(_service.lastSpeechMode!)
          : TtsService.canonicalVoiceLanguage(activeLang);
      final rawSpeech = (_service.lastSpeechText != null &&
              _service.lastSpeechText!.trim().isNotEmpty)
          ? _service.lastSpeechText!
          : fallback;
      setState(() {
        _messages.add(
          _ChatMessage(
            text: fallback,
            speechText: rawSpeech,
            speechLanguage: voiceLang,
            sender: _MessageSender.ai,
          ),
        );
        _isThinking = false;
      });
    } catch (_) {
      if (!mounted) return;
      final activeLang = AppLanguageService.instance.currentLanguage;
      final mode = LanguageValidator.modeFromAppLanguage(activeLang);
      final fallback = _service.buildDeterministicFallbackResponse(
        userPrompt: text,
        languageMode: mode,
      );
      final voiceLang = _service.lastSpeechMode != null
          ? _appLanguageFromMode(_service.lastSpeechMode!)
          : TtsService.canonicalVoiceLanguage(activeLang);
      final rawSpeech = (_service.lastSpeechText != null &&
              _service.lastSpeechText!.trim().isNotEmpty)
          ? _service.lastSpeechText!
          : fallback;
      setState(() {
        _messages.add(
          _ChatMessage(
            text: fallback,
            speechText: rawSpeech,
            speechLanguage: voiceLang,
            sender: _MessageSender.ai,
          ),
        );
        _isThinking = false;
      });
    }

    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  /// Platform implementation of [ChartGeneratorCallback].
  ///
  /// Called by [AIAstrologyService] after it geocodes the birth city.
  /// Runs [TeluguKundaliCalculator] with the bundled Swiss Ephemeris assets
  /// and returns the full kundali map.
  Future<Map<String, dynamic>> _generateChart({
    required int year,
    required int month,
    required int day,
    required double hourUtc,
    required double lat,
    required double lon,
  }) async {
    try {
      final calculator = TeluguKundaliCalculator(
        ayanamsa: 1, // Lahiri — matches Birth Profile screen default
        epheAssets: _kChatEpheAssets,
        assetLoader: _ChatBundleAssetLoader(),
        epheFilesPath: 'ephe_files',
      );
      return await calculator.calculateFullKundali(
        year, month, day, hourUtc, lat, lon,
      );
    } catch (_) {
      return AstrologyChartHelper.buildPureDartChart(
        year: year,
        month: month,
        day: day,
        hourUtc: hourUtc,
        lat: lat,
        lon: lon,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  AppLanguage _appLanguageFromMode(AvaraLanguageMode mode) {
    return switch (mode) {
      AvaraLanguageMode.telugu => AppLanguage.telugu,
      AvaraLanguageMode.tanglish => AppLanguage.telugu,
      AvaraLanguageMode.malayalam => AppLanguage.malayalam,
      AvaraLanguageMode.manglish => AppLanguage.malayalam,
      AvaraLanguageMode.english => AppLanguage.english,
    };
  }

  String _buildGreetingText(AppLanguage lang, bool hasChart) {
    if (lang == AppLanguage.telugu) {
      return hasChart
          ? 'నమస్కారం 🙏 నేను AVARA, మీ జ్యోతిష ఇంటెలిజెన్స్ ఇంజిన్.\n\n'
            'మీ జన్మ కుండలి లోడ్ చేయబడింది. గ్రహ స్థానాలు, నక్షత్ర గుణాలు, లేదా దశా కాలాల గురించి అడగండి.'
          : 'నమస్కారం 🙏 నేను AVARA, మీ వేద జ్యోతిష మార్గదర్శిని. ఈ రోజు మీకు ఏ విధంగా మార్గదర్శనం చేయగలను?';
    } else if (lang == AppLanguage.tanglish) {
      return hasChart
          ? 'Namaskaram 🙏 Nenu AVARA, mee Veda Jyotisha Margadarshini.\n\n'
            'Mee Janma Kundali siddhamga undi. Graha sthanalu, Nakshatra gunalu leda Dasha kalala gurinchi emaina adagandi.'
          : 'Namaskaram 🙏 Nenu AVARA, mee Veda Jyotisha Margadarshini. Ee roju meeku ela sahayam cheyagalanu?';
    } else if (lang == AppLanguage.malayalam) {
      return hasChart
          ? 'നമസ്കാരം 🙏 ഞാൻ AVARA, നിങ്ങളുടെ വേദ ജ്യോതിഷ ഇന്റലിജൻസ് സഹായി.\n\n'
            'നിങ്ങളുടെ ജനന ജാതകം ലോഡ് ചെയ്തിരിക്കുന്നു. ഗ്രഹനിലകൾ, നക്ഷത്ര ഫലങ്ങൾ, ദശാ കാലങ്ങൾ എന്നിവയെക്കുറിച്ച് എന്തും ചോദിക്കാം.'
          : 'നമസ്കാരം 🙏 ഞാൻ AVARA, നിങ്ങളുടെ വേദ ജ്യോതിഷ വഴികാട്ടി. ഇന്ന് നിങ്ങൾക്ക് എന്ത് മാർഗ്ഗനിർദ്ദേശമാണ് വേണ്ടത്?';
    } else if (lang == AppLanguage.manglish) {
      return hasChart
          ? 'Namaskaram 🙏 Njan AVARA, ningalude Veda Jyothisha Sahayi aanu.\n\n'
            'Ningalude Janma Jathakam thayyaraanu. Grahanilakal, Nakshathra phalangal, Dasha kaalangale kurichu enthum chodikkam.'
          : 'Namaskaram 🙏 Njan AVARA, ningalude Veda Jyothisha Vazhikaatti. Innu ningalkku enthanu ariyendathu?';
    }
    return hasChart
        ? 'Namaste 🙏  I am AVARA, your Jyotisha Intelligence engine.\n\n'
          'Your Janma Kundali has been loaded. Ask me anything — '
          'planetary positions, Nakshatra qualities, Dasha periods, or life guidance.'
        : 'Namaste 🙏 I am AVARA, your Vedic Astrology guide. How can I guide you today?';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppLanguageService.instance,
      builder: (context, _) {
        final lang = AppLanguageService.instance.currentLanguage;
        if (_messages.isNotEmpty && _messages.first.isDefaultGreeting) {
          final hasChart = _service.chartJson != null ||
              widget.chartJson != null ||
              BirthProfileManager.instance.cachedChart != null;
          final updated = _buildGreetingText(lang, hasChart);
          if (_messages.first.text != updated) {
            final voiceLang = TtsService.canonicalVoiceLanguage(lang);
            _messages[0] = _ChatMessage(
              text: updated,
              speechText: voiceLang == lang
                  ? null
                  : _buildGreetingText(voiceLang, hasChart),
              speechLanguage: voiceLang,
              sender: _MessageSender.ai,
              isDefaultGreeting: true,
            );
          }
        }
        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: _buildAppBar(),
          body: Column(
            children: [
              Expanded(child: _buildMessageList()),
              if (_errorMessage != null) _buildErrorBanner(),
              _buildInputRow(),
            ],
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final currentLang = AppLanguageService.instance.currentLanguage;
    final tr = AppLanguageService.instance.tr;

    return AppBar(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.deepNavy,
      elevation: 0,
      titleSpacing: 0,
      title: Row(
        children: [
          const _AvaraOrb(size: 36),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('astrology_chat_title'),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              Text(
                tr('astrology_chat_subtitle'),
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.white.withValues(alpha: 0.55),
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.menu_book_rounded, color: Colors.white, size: 20),
          tooltip: avaraTr('Vedic Terms Glossary'),
          onPressed: () => KeywordGlossaryModal.showFullGlossary(context),
        ),
        IconButton(
          icon: const Icon(Icons.lightbulb_outline_rounded, color: Colors.white, size: 20),
          tooltip: avaraTr('Scientific Facts'),
          onPressed: () => FactPopup.show(context, category: 'astrology'),
        ),
        GestureDetector(
          onTap: () => LanguageSelectorSheet.show(context),
          child: Container(
            margin: const EdgeInsets.only(right: 14),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.translate_rounded, size: 14, color: Colors.white),
                const SizedBox(width: 4),
                Text(
                  currentLang.shortLabel,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Divider(
          height: 1,
          color: AppColors.deepNavy.withValues(alpha: 0.5),
        ),
      ),
    );
  }

  Widget _buildMessageList() {
    final showSuggestions =
        _messages.length == 1 && !_isThinking; // only greeting visible

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: _messages.length +
          (showSuggestions ? 1 : 0) +
          (_isThinking ? 1 : 0),
      itemBuilder: (context, index) {
        // Typing indicator at the end when AI is thinking
        if (_isThinking &&
            index == _messages.length + (showSuggestions ? 1 : 0)) {
          return const _TypingIndicatorBubble();
        }
        // Suggestion chips just after the greeting
        if (showSuggestions && index == 1) {
          return _buildSuggestionChips();
        }
        final msgIndex =
            (showSuggestions && index >= 1) ? index - 1 : index;
        return _buildMessageBubble(_messages[msgIndex]);
      },
    );
  }

  Widget _buildMessageBubble(_ChatMessage message) {
    final isUser = message.sender == _MessageSender.user;
    final containsSquareKundli =
        !isUser && message.text.contains('[RENDER_SQUARE_KUNDLI]');
    final rawClean = (containsSquareKundli
        ? message.text.replaceAll('[RENDER_SQUARE_KUNDLI]', '').trim()
        : message.text).trim();
    final cleanText = rawClean.isNotEmpty
        ? rawClean
        : (AppLanguageService.instance.currentLanguage == AppLanguage.tanglish
            ? 'Mee chart sambhandhinchina vivaraalu load avthunnayi. Please wait or re-enter your question.'
            : 'I am here to guide and support your personal growth. Please ask your question.');

    final ttsTarget = (message.speechText ?? cleanText)
        .replaceAll('[RENDER_SQUARE_KUNDLI]', '')
        .trim();
    final ttsLang = message.speechLanguage ??
        TtsService.canonicalVoiceLanguage(
          AppLanguageService.instance.currentLanguage,
        );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!isUser) ...[
            const _AvaraOrb(size: 28),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: containsSquareKundli
                    ? math.min(MediaQuery.of(context).size.width * 0.90, 360.0)
                    : MediaQuery.of(context).size.width * 0.78,
              ),
              decoration: BoxDecoration(
                gradient: isUser
                    ? const LinearGradient(
                        colors: [Color(0xFF2E71DB), Color(0xFF1A4FAF)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : const LinearGradient(
                        colors: [Color(0xFF141B3B), Color(0xFF0E1530)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: isUser
                      ? const Radius.circular(18)
                      : const Radius.circular(4),
                  bottomRight: isUser
                      ? const Radius.circular(4)
                      : const Radius.circular(18),
                ),
                border: isUser
                    ? null
                    : Border.all(
                        color: AppColors.blue.withValues(alpha: 0.3),
                        width: 1,
                      ),
                boxShadow: [
                  BoxShadow(
                    color: (isUser ? AppColors.blue : AppColors.deepNavy)
                        .withValues(alpha: 0.25),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isUser)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Text(
                        avaraTr('AVARA Jyotisha'),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: AppColors.blue.withValues(alpha: 0.8),
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  if (isUser)
                    Text(
                      message.text,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        MarkdownBody(
                          data: cleanText,
                          selectable: true,
                          styleSheet: MarkdownStyleSheet(
                            p: TextStyle(
                              color: Colors.white.withValues(alpha: 0.92),
                              fontSize: 14,
                              height: 1.5,
                            ),
                            h1: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              height: 1.4,
                            ),
                            h2: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              height: 1.4,
                            ),
                            h3: const TextStyle(
                              color: Color(0xFFFFD700), // Gold accent
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              height: 1.3,
                            ),
                            strong: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                            em: TextStyle(
                              color: Colors.white.withValues(alpha: 0.95),
                              fontStyle: FontStyle.italic,
                            ),
                            listBullet: const TextStyle(
                              color: AppColors.blue,
                              fontSize: 14,
                            ),
                            blockquote: TextStyle(
                              color: Colors.white.withValues(alpha: 0.8),
                              fontStyle: FontStyle.italic,
                            ),
                            blockquoteDecoration: BoxDecoration(
                              border: Border(
                                left: BorderSide(
                                  color: AppColors.blue.withValues(alpha: 0.6),
                                  width: 3,
                                ),
                              ),
                            ),
                            code: const TextStyle(
                              color: Color(0xFFFFD700),
                              backgroundColor: Color(0x33000000),
                              fontFamily: 'monospace',
                              fontSize: 13,
                            ),
                            tableHead: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                            tableBody: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                            ),
                            tableBorder: TableBorder.all(
                              color: Colors.white30,
                              width: 1,
                            ),
                            tableCellsPadding:
                                const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                            tableHeadAlign: TextAlign.left,
                            pPadding: const EdgeInsets.only(bottom: 6),
                            listBulletPadding: const EdgeInsets.only(right: 6),
                          ),
                        ),
                        if (containsSquareKundli) ...[
                          const SizedBox(height: 8),
                          SquareKundliWidget(
                            chartJson: _service.chartJson ??
                                BirthProfileManager.instance.cachedChart ??
                                widget.chartJson,
                          ),
                        ],
                      ],
                    ),
                  const SizedBox(height: 6),
                  if (!isUser)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        AnimatedBuilder(
                          animation: TtsService.instance,
                          builder: (context, _) {
                            final isSpeakingThis = TtsService.instance.isSpeaking &&
                                TtsService.instance.currentlySpeakingText == ttsTarget;
                            return InkWell(
                              onTap: () => TtsService.instance.toggleSpeak(
                                ttsTarget,
                                language: ttsLang,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: isSpeakingThis
                                      ? Colors.redAccent.withValues(alpha: 0.25)
                                      : AppColors.blue.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isSpeakingThis ? Colors.redAccent : AppColors.blue,
                                    width: 0.8,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      isSpeakingThis
                                          ? Icons.stop_circle_outlined
                                          : Icons.volume_up_rounded,
                                      size: 14,
                                      color: isSpeakingThis ? Colors.redAccent : Colors.white,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      isSpeakingThis
                                          ? avaraTr('Stop')
                                          : avaraTr('Listen'),
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: isSpeakingThis ? Colors.redAccent : Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                        Text(
                          _formatTime(message.timestamp),
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.white.withValues(alpha: 0.4),
                          ),
                        ),
                      ],
                    )
                  else
                    Align(
                      alignment: Alignment.bottomRight,
                      child: Text(
                        _formatTime(message.timestamp),
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.white.withValues(alpha: 0.4),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (isUser) ...[
            const SizedBox(width: 8),
            CircleAvatar(
              radius: 14,
              backgroundColor: AppColors.blue.withValues(alpha: 0.25),
              child:
                  const Icon(Icons.person, size: 16, color: AppColors.blue),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSuggestionChips() {
    const glossaryKeywords = [
      'Lagna',
      'Nakshatra',
      'Moon Sign',
      'Mahadasha',
      'Kendra',
      'Saturn / Shani',
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 16, left: 24, right: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            avaraTr('Everyday Guidance Questions:'),
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.secondaryText),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _currentSuggestions
                .map(
                  (s) => GestureDetector(
                    onTap: () {
                      _inputController.text = s;
                      _inputFocusNode.requestFocus();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: AppColors.deepNavy.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppColors.blue.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        s,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.info_outline_rounded, size: 14, color: Color(0xFF6C5CE7)),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  avaraTr('Tap any keyword to see what it means (Glossary):'),
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF6C5CE7)),
                ),
              ),
              GestureDetector(
                onTap: () => KeywordGlossaryModal.showFullGlossary(context),
                child: Text(
                  avaraTr('View All'),
                  style: const TextStyle(fontSize: 11, color: AppColors.blue, decoration: TextDecoration.underline),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: glossaryKeywords.map((kw) {
              return ActionChip(
                label: Text(kw, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                avatar: const Icon(Icons.help_outline_rounded, size: 14, color: AppColors.blue),
                backgroundColor: Colors.white,
                side: const BorderSide(color: AppColors.border),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                onPressed: () => KeywordGlossaryModal.showTerm(context, kw),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF3A1212),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.red.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Color(0xFFFF6B6B), size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _errorMessage ?? '',
              style: const TextStyle(color: Color(0xFFFF9090), fontSize: 13),
            ),
          ),
          GestureDetector(
            onTap: () => setState(() => _errorMessage = null),
            child:
                const Icon(Icons.close, color: Color(0xFFFF6B6B), size: 18),
          ),
        ],
      ),
    );
  }

  Widget _buildInputRow() {
    final tr = AppLanguageService.instance.tr;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(
          top: BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: AppColors.border,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _inputController,
                        focusNode: _inputFocusNode,
                        enabled: !_isThinking,
                        maxLines: 4,
                        minLines: 1,
                        textInputAction: TextInputAction.newline,
                        style: const TextStyle(
                          color: AppColors.deepNavy,
                          fontSize: 14,
                        ),
                        decoration: InputDecoration(
                          hintText: tr('astrology_input_hint'),
                          hintStyle: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 13,
                          ),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                        ),
                        onSubmitted: (_) => _sendMessage(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            _SendButton(
              isThinking: _isThinking,
              onTap: _sendMessage,
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}

// ---------------------------------------------------------------------------
// Ephemeris assets & loader (mirrors birth_profile_screen.dart setup)
// ---------------------------------------------------------------------------

/// Bundled Swiss Ephemeris assets required by [TeluguKundaliCalculator].
const List<String> _kChatEpheAssets = [
  'packages/sweph/assets/ephe/sepl_18.se1',
  'packages/sweph/assets/ephe/semo_18.se1',
  'packages/sweph/assets/ephe/seas_18.se1',
  'packages/sweph/assets/ephe/sefstars.txt',
  'packages/sweph/assets/ephe/seleapsec.txt',
  'packages/sweph/assets/ephe/seasnam.txt',
  'packages/sweph/assets/ephe/seorbel.txt',
];

/// Loads ephemeris assets via Flutter's [rootBundle] for the sweph plugin.
class _ChatBundleAssetLoader implements AssetLoader {
  @override
  Future<Uint8List> load(String assetPath) async {
    final byteData = await rootBundle.load(assetPath);
    return byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
  }
}

// ---------------------------------------------------------------------------
// Sub-widgets
// ---------------------------------------------------------------------------

/// Animated AVARA "orb" avatar used in the AppBar and AI bubbles.
class _AvaraOrb extends StatefulWidget {
  const _AvaraOrb({required this.size});
  final double size;

  @override
  State<_AvaraOrb> createState() => _AvaraOrbState();
}

class _AvaraOrbState extends State<_AvaraOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, _) {
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                Color.lerp(
                  const Color(0xFF2E71DB),
                  const Color(0xFF7B3FE4),
                  _ctrl.value,
                )!,
                const Color(0xFF080B1A),
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: Color.lerp(
                  const Color(0xFF2E71DB),
                  const Color(0xFF7B3FE4),
                  _ctrl.value,
                )!
                    .withValues(alpha: 0.5),
                blurRadius: widget.size * 0.6,
              ),
            ],
          ),
          child: Center(
            child: Icon(
              Icons.auto_awesome,
              size: widget.size * 0.5,
              color: Colors.white,
            ),
          ),
        );
      },
    );
  }
}

/// Animated three-dot typing indicator shown while Gemini is responding.
class _TypingIndicatorBubble extends StatefulWidget {
  const _TypingIndicatorBubble();

  @override
  State<_TypingIndicatorBubble> createState() => _TypingIndicatorBubbleState();
}

class _TypingIndicatorBubbleState extends State<_TypingIndicatorBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const _AvaraOrb(size: 28),
          const SizedBox(width: 8),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: const Color(0xFF141B3B),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomRight: Radius.circular(18),
                bottomLeft: Radius.circular(4),
              ),
              border: Border.all(
                color: AppColors.blue.withValues(alpha: 0.3),
              ),
            ),
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (_, _) {
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(3, (i) {
                    final offset =
                        math.sin(_ctrl.value * 2 * math.pi + i * 1.2);
                    return Container(
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.blue.withValues(
                          alpha: (0.4 + offset * 0.6).clamp(0.0, 1.0),
                        ),
                      ),
                      transform:
                          Matrix4.translationValues(0, -offset * 4, 0),
                    );
                  }),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Send button with a loading spinner overlay.
class _SendButton extends StatelessWidget {
  const _SendButton({required this.isThinking, required this.onTap});
  final bool isThinking;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isThinking ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: isThinking
              ? const LinearGradient(
                  colors: [Color(0xFF1E2A52), Color(0xFF1E2A52)],
                )
              : const LinearGradient(
                  colors: [Color(0xFF2E71DB), Color(0xFF7B3FE4)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
          boxShadow: isThinking
              ? []
              : [
                  BoxShadow(
                    color: AppColors.blue.withValues(alpha: 0.45),
                    blurRadius: 12,
                    offset: const Offset(0, 3),
                  ),
                ],
        ),
        child: Center(
          child: isThinking
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.blue,
                  ),
                )
              : const Icon(Icons.send_rounded, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}
