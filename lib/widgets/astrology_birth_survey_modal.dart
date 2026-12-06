import 'package:avara_astrology_trial/services/app_language_service.dart';
import 'package:avara_astrology_trial/services/astrology_chart_helper.dart';
import 'package:avara_astrology_trial/services/birth_profile_manager.dart';
import 'package:avara_astrology_trial/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// First-time Birth Details Survey shown when entering the Astrology section.
///
/// Collects Date of Birth (DOB), Time of Birth (TOB), and Place of Birth (POB)
/// in a 3-step survey, calculates and caches the user's Janma Kundali, and saves
/// everything in [BirthProfileManager] so the chatbot can answer questions
/// immediately without asking for birth details every time.
class AstrologyBirthSurveyModal extends StatefulWidget {
  const AstrologyBirthSurveyModal({
    super.key,
    required this.onCompleted,
  });

  final VoidCallback onCompleted;

  static Future<void> show(
    BuildContext context, {
    required VoidCallback onCompleted,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AstrologyBirthSurveyModal(onCompleted: onCompleted),
    );
  }

  @override
  State<AstrologyBirthSurveyModal> createState() =>
      _AstrologyBirthSurveyModalState();
}

class _AstrologyBirthSurveyModalState extends State<AstrologyBirthSurveyModal> {
  int _currentStep = 0;
  bool _isSaving = false;
  String? _validationError;

  DateTime? _selectedDate;
  TimeOfDay? _selectedTime = const TimeOfDay(hour: 12, minute: 0);
  bool _unknownTime = false;
  double _timezoneOffset = 5.5;
  final TextEditingController _placeController = TextEditingController();

  static const List<String> _popularCities = [
    'Hyderabad',
    'Bengaluru',
    'Chennai',
    'Mumbai',
    'New Delhi',
    'Kochi',
    'Vijayawada',
    'Tirupati',
  ];

  @override
  void initState() {
    super.initState();
    _prefillFromManager();
  }

  void _prefillFromManager() {
    final mgr = BirthProfileManager.instance;
    if (mgr.cachedDate != null && mgr.cachedDate!.isNotEmpty) {
      final parts = mgr.cachedDate!.split('-');
      if (parts.length == 3) {
        final y = int.tryParse(parts[0]);
        final m = int.tryParse(parts[1]);
        final d = int.tryParse(parts[2]);
        if (y != null && m != null && d != null) {
          _selectedDate = DateTime(y, m, d);
        }
      }
    }
    if (mgr.cachedTime != null && mgr.cachedTime!.isNotEmpty) {
      final parts = mgr.cachedTime!.split(':');
      if (parts.length >= 2) {
        final h = int.tryParse(parts[0]);
        final min = int.tryParse(parts[1]);
        if (h != null && min != null) {
          _selectedTime = TimeOfDay(hour: h, minute: min);
          _unknownTime = false;
        }
      }
    }
    if (mgr.cachedPlace != null && mgr.cachedPlace!.isNotEmpty) {
      _placeController.text = mgr.cachedPlace!;
    }
  }

  @override
  void dispose() {
    _placeController.dispose();
    super.dispose();
  }

  AppLanguage get _lang => AppLanguageService.instance.currentLanguage;

  String get _headerBadge => switch (_lang) {
    AppLanguage.telugu => 'వేద జాతక సర్వే (${_currentStep + 1}/3)',
    AppLanguage.tanglish => 'Veda Jathaka Survey (${_currentStep + 1}/3)',
    AppLanguage.malayalam => 'ജാതക സർവേ (${_currentStep + 1}/3)',
    AppLanguage.manglish => 'Jathaka Survey (${_currentStep + 1}/3)',
    AppLanguage.english => 'AVARA Birth Profile Survey (${_currentStep + 1}/3)',
  };

  List<String> get _stepTitles => switch (_lang) {
    AppLanguage.telugu => [
      'మీ పుట్టిన తేదీ ఏమిటి?',
      'మీ పుట్టిన సమయం ఎప్పుడు?',
      'మీరు ఎక్కడ జన్మించారు?',
    ],
    AppLanguage.tanglish => [
      'Mee Date of Birth (Puttina Date) enti?',
      'Mee Time of Birth (Puttina Time) enti?',
      'Mee Place of Birth (Puttina Ooru) ekkada?',
    ],
    AppLanguage.malayalam => [
      'നിങ്ങളുടെ ജനന തീയതി എന്താണ്?',
      'നിങ്ങളുടെ ജനന സമയം എപ്പോഴാണ്?',
      'നിങ്ങൾ ജനിച്ച സ്ഥലം എവിടെയാണ്?',
    ],
    AppLanguage.manglish => [
      'Ningalude Date of Birth enthaanu?',
      'Ningalude Time of Birth eppozhaanu?',
      'Ningal janicha sthalam (Place) evideyaanu?',
    ],
    AppLanguage.english => [
      'What is your Date of Birth?',
      'What time were you born?',
      'Where were you born?',
    ],
  };

  List<String> get _stepSubtitles => switch (_lang) {
    AppLanguage.telugu => [
      'మీ చంద్ర రాశి, నక్షత్రం మరియు దశలను లెక్కించడానికి ఒకేసారి ఈ వివరాలు సేకరిస్తాము — ఇకపై ప్రతీసారి అడగము.',
      'ఖచ్చితమైన లగ్నం మరియు భావాల కోసం పుట్టిన సమయం సహాయపడుతుంది. తెలియకపోతే సుమారు సమయం ఎంచుకోవచ్చు.',
      'మీ జన్మ కుండలిని గణించడానికి నగరం లేదా పట్టణం పేరును ఎంచుకోండి.',
    ],
    AppLanguage.tanglish => [
      'Oka saari mee birth details isthe, chatbot prathi question ki ventane answer isthundi — malli malli adagadhu.',
      'Exact Lagna calculation kosam time help avthundi. Exact time teliyakapothe unknown option select cheyandi.',
      'Mee Janma Kundali calculate cheyadaniki mee birth city select cheyandi.',
    ],
    AppLanguage.malayalam => [
      'നിങ്ങളുടെ ചന്ദ്രരാശിയും നക്ഷത്രവും ഒരിക്കൽ കണക്കാക്കാൻ ഇത് സഹായിക്കും — ഇനി ഓരോ ചോദ്യത്തിലും ചോദിക്കില്ല.',
      'കൃത്യമായ ലഗ്നം അറിയാൻ ജനന സമയം സഹായിക്കും. അറിയില്ലെങ്കിൽ ഏകദേശ സമയം ഉപയോഗിക്കാം.',
      'ജാതകം തയ്യാറാക്കാൻ നിങ്ങൾ ജനിച്ച നഗരം അല്ലെങ്കിൽ സ്ഥലം തിരഞ്ഞെടുക്കുക.',
    ],
    AppLanguage.manglish => [
      'Orikal birth details nalkiyal, chatbot ella chodyangalkkum udan answer tharum — pinne chodikkilla.',
      'Accurate Lagna-kku time sahayikkum. Exact time ariyillenkil unknown option select cheyyam.',
      'Ningalude Janma Jathakam calculate cheyyan janicha city select cheyyoo.',
    ],
    AppLanguage.english => [
      'Share your birth details once so AVARA can answer all your astrology questions directly without asking again.',
      'Exact time enables accurate Lagna & house insights. If unsure, you can still get Moon sign & transit guidance.',
      'Select or type your birth city so we can compute your Vedic Janma Kundali accurately.',
    ],
  };

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime(2000, 6, 15),
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDate = picked;
        _validationError = null;
      });
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime ?? const TimeOfDay(hour: 12, minute: 0),
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedTime = picked;
        _unknownTime = false;
        _validationError = null;
      });
    }
  }

  void _nextOrSubmit() {
    if (_isSaving) return;
    if (_currentStep == 0) {
      if (_selectedDate == null) {
        setState(() {
          _validationError = switch (_lang) {
            AppLanguage.telugu => 'దయచేసి మీ పుట్టిన తేదీని ఎంచుకోండి.',
            AppLanguage.tanglish => 'Dayachesi mee puttina thedhi enchukondi.',
            AppLanguage.malayalam => 'ദയവായി ജനന തീയതി തിരഞ്ഞെടുക്കുക.',
            AppLanguage.manglish => 'Dayavayi janana theeyathi thiranjedukkoo.',
            AppLanguage.english => 'Please select your Date of Birth to continue.',
          };
        });
        return;
      }
      setState(() {
        _validationError = null;
        _currentStep = 1;
      });
    } else if (_currentStep == 1) {
      setState(() {
        _validationError = null;
        _currentStep = 2;
      });
    } else {
      if (_placeController.text.trim().isEmpty) {
        setState(() {
          _validationError = switch (_lang) {
            AppLanguage.telugu => 'దయచేసి మీ పుట్టిన ప్రదేశాన్ని నమోదు చేయండి.',
            AppLanguage.tanglish => 'Dayachesi mee puttina ooru peru namoju cheyandi.',
            AppLanguage.malayalam => 'ദയവായി ജനിച്ച സ്ഥലം നൽകുക.',
            AppLanguage.manglish => 'Dayavayi janicha sthalam nalkoo.',
            AppLanguage.english => 'Please enter or select your Place of Birth.',
          };
        });
        return;
      }
      _saveAndFinish();
    }
  }

  Future<void> _skipSurvey() async {
    if (_isSaving) return;
    await BirthProfileManager.instance.markAstrologySurveyCompleted();
    if (mounted) {
      Navigator.of(context).pop();
      widget.onCompleted();
    }
  }

  Future<void> _saveAndFinish() async {
    if (_selectedDate == null) return;
    setState(() {
      _isSaving = true;
      _validationError = null;
    });

    final d = _selectedDate!;
    final birthDateIso =
        '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';

    final hasTime = !_unknownTime && _selectedTime != null;
    final birthTimeStr = hasTime
        ? '${_selectedTime!.hour.toString().padLeft(2, '0')}:'
          '${_selectedTime!.minute.toString().padLeft(2, '0')}'
        : '';

    final rawPlace = _placeController.text.trim();

    Map<String, dynamic>? calculatedChart;
    String resolvedPlace = rawPlace;

    try {
      final result = await AstrologyChartHelper.calculateChart(
        year: d.year,
        month: d.month,
        day: d.day,
        hour: hasTime ? _selectedTime!.hour : null,
        minute: hasTime ? _selectedTime!.minute : null,
        place: rawPlace,
        timezoneOffsetHours: _timezoneOffset,
      );
      calculatedChart = result.chart;
      resolvedPlace = result.resolvedPlace;
    } catch (_) {
      // Fallback: still persist birth details even if Swiss Ephemeris assets are
      // unavailable in a test environment.
    }

    await BirthProfileManager.instance.saveBirthDetails(
      birthDate: birthDateIso,
      birthTime: birthTimeStr,
      birthPlace: resolvedPlace,
      chartJson: calculatedChart,
    );

    if (mounted) {
      Navigator.of(context).pop();
      widget.onCompleted();
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 480,
          maxHeight: screenHeight * 0.88,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header + Skip
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const Icon(Icons.auto_awesome, color: AppColors.violet, size: 20),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _headerBadge,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.violet,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: _isSaving ? null : _skipSurvey,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: Text(
                    switch (_lang) {
                      AppLanguage.telugu => 'తర్వాత',
                      AppLanguage.tanglish => 'Tharuvaatha',
                      AppLanguage.malayalam => 'പിന്നീട്',
                      AppLanguage.manglish => 'Pinneedu',
                      AppLanguage.english => 'Skip for now',
                    },
                    style: const TextStyle(color: AppColors.secondaryText, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: (_currentStep + 1) / 3,
              backgroundColor: AppColors.border,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.violet),
              borderRadius: BorderRadius.circular(4),
              minHeight: 6,
            ),
            const SizedBox(height: 16),

            Text(
              _stepTitles[_currentStep],
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.deepNavy,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _stepSubtitles[_currentStep],
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.secondaryText,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 16),

            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: _buildStepContent(),
              ),
            ),

            if (_validationError != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEBEE),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFEF9A9A)),
                ),
                child: Text(
                  _validationError!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFC62828),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),

            Row(
              children: [
                if (_currentStep > 0) ...[
                  OutlinedButton(
                    onPressed: _isSaving
                        ? null
                        : () => setState(() {
                              _validationError = null;
                              _currentStep--;
                            }),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                    child: Text(
                      avaraTr('Back'),
                      style: const TextStyle(color: AppColors.deepNavy),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _nextOrSubmit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.violet,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            _currentStep == 2
                                ? switch (_lang) {
                                    AppLanguage.telugu => 'జాతకం సేవ్ చేయండి',
                                    AppLanguage.tanglish => 'Jathakam Save Cheyandi',
                                    AppLanguage.malayalam => 'സേവ് ചെയ്ത് തുടരുക',
                                    AppLanguage.manglish => 'Save Cheythu Thudaroo',
                                    AppLanguage.english => 'Save & Unlock Guidance',
                                  }
                                : switch (_lang) {
                                    AppLanguage.telugu => 'కొనసాగించండి',
                                    AppLanguage.tanglish => 'Munduku Vellandi',
                                    AppLanguage.malayalam => 'തുടരുക',
                                    AppLanguage.manglish => 'Thudaruka',
                                    AppLanguage.english => 'Continue',
                                  },
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepContent() {
    switch (_currentStep) {
      case 0:
        final formattedDate = _selectedDate == null
            ? switch (_lang) {
                AppLanguage.telugu => 'పుట్టిన తేదీని ఎంచుకోవడానికి తాకండి',
                AppLanguage.tanglish => 'Puttina thedhi enchukovadaniki nokkandi',
                AppLanguage.malayalam => 'ജനന തീയതി തിരഞ്ഞെടുക്കാൻ തൊടുക',
                AppLanguage.manglish => 'Janana theeyathi thiranjedukkan thodoo',
                AppLanguage.english => 'Tap to choose Date of Birth',
              }
            : '${_selectedDate!.day.toString().padLeft(2, '0')}-'
              '${_selectedDate!.month.toString().padLeft(2, '0')}-'
              '${_selectedDate!.year}';

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _selectedDate != null
                      ? AppColors.lavender.withValues(alpha: 0.6)
                      : AppColors.background,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _selectedDate != null
                        ? AppColors.violet
                        : AppColors.border,
                    width: _selectedDate != null ? 1.6 : 1.0,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.violet.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.calendar_month_rounded,
                        color: AppColors.violet,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppLanguageService.instance.tr('astrology_dob'),
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.secondaryText,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            formattedDate,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: _selectedDate != null
                                  ? AppColors.deepNavy
                                  : AppColors.secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.edit_calendar_rounded, color: AppColors.violet),
                  ],
                ),
              ),
            ),
          ],
        );

      case 1:
        final formattedTime = _unknownTime
            ? switch (_lang) {
                AppLanguage.telugu => 'సుమారు మధ్యాహ్నం 12:00 (సమయం తెలియదు)',
                AppLanguage.tanglish => 'Sumaru Madhyahnam 12:00 (Samayam theliyadhu)',
                AppLanguage.malayalam => 'ഏകദേശം ഉച്ചയ്ക്ക് 12:00 (സമയം അറിയില്ല)',
                AppLanguage.manglish => 'Ekadesham Ucha 12:00 (Samayam ariyilla)',
                AppLanguage.english => 'Approximate 12:00 PM (Time unknown)',
              }
            : (_selectedTime == null
                ? avaraTr('Tap to select Time of Birth')
                : '${_selectedTime!.hour.toString().padLeft(2, '0')}:'
                  '${_selectedTime!.minute.toString().padLeft(2, '0')}');

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: _unknownTime ? null : _pickTime,
              borderRadius: BorderRadius.circular(14),
              child: Opacity(
                opacity: _unknownTime ? 0.55 : 1.0,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: !_unknownTime
                        ? AppColors.lavender.withValues(alpha: 0.6)
                        : AppColors.background,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: !_unknownTime ? AppColors.violet : AppColors.border,
                      width: !_unknownTime ? 1.6 : 1.0,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.violet.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.access_time_rounded,
                          color: AppColors.violet,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLanguageService.instance.tr('astrology_tob'),
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.secondaryText,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              formattedTime,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: AppColors.deepNavy,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.schedule_rounded, color: AppColors.violet),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            CheckboxListTile(
              value: _unknownTime,
              onChanged: (val) {
                setState(() => _unknownTime = val ?? false);
              },
              contentPadding: EdgeInsets.zero,
              activeColor: AppColors.violet,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                switch (_lang) {
                  AppLanguage.telugu => 'నాకు ఖచ్చితమైన సమయం తెలియదు',
                  AppLanguage.tanglish => 'Naaku khachitamaina samayam theliyadhu',
                  AppLanguage.malayalam => 'കൃത്യമായ ജനന സമയം അറിയില്ല',
                  AppLanguage.manglish => 'Krithyamaya janana samayam ariyilla',
                  AppLanguage.english => "I don't know my exact birth time",
                },
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.deepNavy,
                ),
              ),
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<double>(
              initialValue: _timezoneOffset,
              decoration: InputDecoration(
                labelText: 'Timezone',
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              items: const [
                DropdownMenuItem(value: 5.5, child: Text('UTC +5:30 (India / IST)')),
                DropdownMenuItem(value: 0.0, child: Text('UTC +0:00 (GMT / UK)')),
                DropdownMenuItem(value: -5.0, child: Text('UTC -5:00 (EST US)')),
                DropdownMenuItem(value: -8.0, child: Text('UTC -8:00 (PST US)')),
                DropdownMenuItem(value: 4.0, child: Text('UTC +4:00 (Dubai / GST)')),
                DropdownMenuItem(value: 8.0, child: Text('UTC +8:00 (Singapore)')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _timezoneOffset = v);
              },
            ),
          ],
        );

      case 2:
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _placeController,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: AppLanguageService.instance.tr('astrology_pob'),
                hintText: AppLanguageService.instance.tr('astrology_pob_hint'),
                prefixIcon: const Icon(Icons.place_rounded, color: AppColors.violet),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (_) {
                if (_validationError != null) {
                  setState(() => _validationError = null);
                }
              },
            ),
            const SizedBox(height: 12),
            const Text(
              'Quick Select:',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppColors.secondaryText,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _popularCities.map((city) {
                final selected =
                    _placeController.text.trim().toLowerCase() ==
                    city.toLowerCase();
                return ChoiceChip(
                  label: Text(
                    city,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: selected ? Colors.white : AppColors.deepNavy,
                    ),
                  ),
                  selected: selected,
                  selectedColor: AppColors.violet,
                  backgroundColor: AppColors.background,
                  onSelected: (_) {
                    setState(() {
                      _placeController.text = city;
                      _validationError = null;
                    });
                  },
                );
              }).toList(),
            ),
          ],
        );
    }
  }
}
