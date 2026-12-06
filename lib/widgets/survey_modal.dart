import 'package:avara_astrology_trial/services/age_profile_service.dart';
import 'package:avara_astrology_trial/services/app_language_service.dart';
import 'package:avara_astrology_trial/services/survey_service.dart';
import 'package:avara_astrology_trial/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// Interactive Onboarding Self-Help Survey shown when a user logs in or enters as a guest.
///
/// Collects language preference, age group (to dynamically power creative graphics),
/// and life priorities to personalize AVARA as a true self-help companion.
class SurveyModal extends StatefulWidget {
  const SurveyModal({super.key, required this.onCompleted});

  final VoidCallback onCompleted;

  static Future<void> show(BuildContext context, {required VoidCallback onCompleted}) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => SurveyModal(onCompleted: onCompleted),
    );
  }

  @override
  State<SurveyModal> createState() => _SurveyModalState();
}

class _SurveyModalState extends State<SurveyModal> {
  int _currentStep = 0;

  AppLanguage _selectedLanguage = AppLanguageService.instance.currentLanguage;
  AgeGroup _selectedAgeGroup = AgeProfileService.instance.ageGroup;
  late String _selectedFocus = AgeProfileService.instance
      .getSurveyFocusOptions(AgeProfileService.instance.ageGroup)
      .first
      .title;
  late String _selectedChallenge = AgeProfileService.instance
      .getSurveyChallengeOptions(AgeProfileService.instance.ageGroup)
      .first
      .title;
  String _selectedStyle = 'Practical & Action-Oriented Steps';

  List<String> get _stepTitles => switch (_selectedLanguage) {
    AppLanguage.telugu => [
      'మీ ప్రాధాన్యత భాషను ఎంచుకోండి',
      'స్వాగతం! మీ వయోవర్గం ఏమిటి?',
      'ఇప్పుడు మీ ప్రధాన లక్ష్యం ఏమిటి?',
      'మీరు అధిగమించాలనుకుంటున్న సవాలు ఏమిటి?',
      'AVARA మీకు ఎలా మార్గదర్శనం చేయాలి?',
    ],
    AppLanguage.malayalam => [
      'നിങ്ങൾക്ക് ഇഷ്ടമുള്ള ഭാഷ തിരഞ്ഞെടുക്കുക',
      'സ്വാഗതം! നിങ്ങളുടെ പ്രായവിഭാഗം ഏതാണ്?',
      'ഇപ്പോൾ നിങ്ങളുടെ പ്രധാന ശ്രദ്ധ എന്തിലാണ്?',
      'നിങ്ങൾ തരണം ചെയ്യാൻ ആഗ്രഹിക്കുന്ന വെല്ലുവിളി എന്താണ്?',
      'അവാര നിങ്ങളെ എങ്ങനെ നയിക്കണം?',
    ],
    AppLanguage.tanglish => [
      'Choose Your Preferred Language',
      'Welcome! What is your age group?',
      'What is your main focus right now?',
      'What daily challenge do you want to conquer?',
      'How should AVARA guide you?',
    ],
    AppLanguage.manglish => [
      'Choose Your Preferred Language',
      'Welcome! What is your age group?',
      'What is your main focus right now?',
      'What daily challenge do you want to conquer?',
      'How should AVARA guide you?',
    ],
    AppLanguage.english => [
      'Choose Your Preferred Language',
      'Welcome! What is your age group?',
      'What is your main focus right now?',
      'What daily challenge do you want to conquer?',
      'How should AVARA guide you?',
    ],
  };

  List<String> get _stepSubtitles => switch (_selectedLanguage) {
    AppLanguage.telugu => [
      'ఇంటర్‌ఫేస్ మరియు అర్థ వివరణల కోసం మీ ప్రాధాన్యత భాషను ఎంచుకోండి.',
      'మీ తరానికి అనుగుణంగా గ్రాఫిక్స్, ఫాంట్ సైజు మరియు కంటెంట్‌ను సర్దుబాటు చేస్తుంది.',
      'ఈ రోజు మీరు అత్యధిక స్పష్టత కోరుకునే జీవిత రంగాన్ని ఎంచుకోండి.',
      'దీన్ని మీ సూపర్ పవర్‌గా మార్చడానికి AVARA మైక్రో-హ్యాబిట్లను రూపొందిస్తుంది.',
      'మీకు అత్యంత సహజంగా మరియు స్ఫూర్తిదాయకంగా అనిపించే మార్గదర్శక శైలిని ఎంచుకోండి.',
    ],
    AppLanguage.malayalam => [
      'ഇന്റർഫേസിനും വിശദീകരണങ്ങൾക്കുമായി നിങ്ങളുടെ ഭാഷ തിരഞ്ഞെടുക്കുക.',
      'നിങ്ങളുടെ തലമുറയ്ക്കനുസൃതമായി ഗ്രാഫിക്സും ഉള്ളടക്കവും ക്രമീകരിക്കാൻ സഹായിക്കുന്നു.',
      'ഇന്ന് നിങ്ങൾക്ക് ഏറ്റവും കൂടുതൽ മുന്നേറ്റം ആവശ്യമുള്ള ജീവിത മേഖല തിരഞ്ഞെടുക്കുക.',
      'ഇതിനെ നിങ്ങളുടെ കരുത്താക്കി മാറ്റാൻ അവാര സൂക്ഷ്മ ശീലങ്ങൾ രൂപകൽപ്പന ചെയ്യും.',
      'നിങ്ങൾക്ക് ഏറ്റവും പ്രചോദനാത്മകമായി തോന്നുന്ന ശൈലി തിരഞ്ഞെടുക്കുക.',
    ],
    AppLanguage.tanglish => [
      'Select whether you prefer English, Telugu, or Tanglish for translations and interface.',
      'Helps us tune graphics, readability, and content specifically for your generation.',
      'Select the life area where you seek the greatest clarity and progress today.',
      'AVARA will design micro-habit steps to transform this into your superpower.',
      'Choose the coaching tone that feels most natural and uplifting to you.',
    ],
    AppLanguage.manglish => [
      'Select whether you prefer English, Malayalam, or Manglish for translations and interface.',
      'Helps us tune graphics, readability, and content specifically for your generation.',
      'Select the life area where you seek the greatest clarity and progress today.',
      'AVARA will design micro-habit steps to transform this into your superpower.',
      'Choose the coaching tone that feels most natural and uplifting to you.',
    ],
    AppLanguage.english => [
      'Select whether you prefer English, Telugu, or Tanglish for translations and interface.',
      'Helps us tune graphics, readability, and content specifically for your generation.',
      'Select the life area where you seek the greatest clarity and progress today.',
      'AVARA will design micro-habit steps to transform this into your superpower.',
      'Choose the coaching tone that feels most natural and uplifting to you.',
    ],
  };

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
            // Progress Bar & Step Indicator
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const Icon(Icons.self_improvement_rounded, color: AppColors.blue, size: 20),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'AVARA Self-Help Survey (${_currentStep + 1}/5)',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.blue,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: _finishSurvey,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: Text(
                    switch (_selectedLanguage) {
                      AppLanguage.telugu => 'దాటవేయి',
                      AppLanguage.tanglish => 'Tharuvaatha Chuddam',
                      AppLanguage.malayalam => 'ഒഴിവാക്കുക',
                      AppLanguage.manglish => 'Ozhivakkoo',
                      AppLanguage.english => 'Skip',
                    },
                    style: const TextStyle(color: AppColors.secondaryText, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: (_currentStep + 1) / 5,
              backgroundColor: AppColors.border,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.blue),
              borderRadius: BorderRadius.circular(4),
              minHeight: 6,
            ),
            const SizedBox(height: 16),

            // Question Header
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
              ),
            ),
            const SizedBox(height: 14),

            // Scrollable Step Content (Ensures Zero Overflow on All Viewports)
            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: _buildStepContent(),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Navigation Buttons
            Row(
              children: [
                if (_currentStep > 0) ...[
                  OutlinedButton(
                    onPressed: () => setState(() => _currentStep--),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                    child: Text(
                      switch (_selectedLanguage) {
                        AppLanguage.telugu => 'వెనుకకు',
                        AppLanguage.tanglish => 'Venakki',
                        AppLanguage.malayalam => 'പുറകോട്ട്',
                        AppLanguage.manglish => 'Pinnottu',
                        AppLanguage.english => 'Back',
                      },
                      style: const TextStyle(color: AppColors.deepNavy),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      if (_currentStep < 4) {
                        setState(() => _currentStep++);
                      } else {
                        _finishSurvey();
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.blue,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: Text(
                      _currentStep == 4
                          ? switch (_selectedLanguage) {
                              AppLanguage.telugu => 'నా AVARA ని రూపొందించండి',
                              AppLanguage.tanglish => 'Naa AVARA ni Siddham Cheyandi',
                              AppLanguage.malayalam => 'എന്റെ അവാര വ്യക്തിഗതമാക്കുക',
                              AppLanguage.manglish => 'Ente AVARA Thayyarakkoo',
                              AppLanguage.english => 'Personalize My AVARA',
                            }
                          : switch (_selectedLanguage) {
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
        return Column(
          children: [
            _optionTile(
              icon: Icons.language_rounded,
              title: 'English (Default)',
              subtitle: 'All app navigation, insights, and sacred chant translations in English',
              isSelected: _selectedLanguage == AppLanguage.english,
              onTap: () {
                setState(() => _selectedLanguage = AppLanguage.english);
                AppLanguageService.instance.setLanguage(AppLanguage.english);
              },
            ),
            const SizedBox(height: 8),
            _optionTile(
              icon: Icons.translate_rounded,
              title: 'తెలుగు (Telugu)',
              subtitle: 'పూర్తి తెలుగు ఇంటర్‌ఫేస్ మరియు వేద మంత్రాల అర్థ వివరణలు',
              isSelected: _selectedLanguage == AppLanguage.telugu,
              onTap: () {
                setState(() => _selectedLanguage = AppLanguage.telugu);
                AppLanguageService.instance.setLanguage(AppLanguage.telugu);
              },
            ),
            const SizedBox(height: 8),
            _optionTile(
              icon: Icons.chat_bubble_outline_rounded,
              title: 'Tanglish (Telugu in English)',
              subtitle: 'Conversational blend of Telugu written in English script',
              isSelected: _selectedLanguage == AppLanguage.tanglish,
              onTap: () {
                setState(() => _selectedLanguage = AppLanguage.tanglish);
                AppLanguageService.instance.setLanguage(AppLanguage.tanglish);
              },
            ),
            const SizedBox(height: 8),
            _optionTile(
              icon: Icons.auto_awesome_rounded,
              title: 'മലയാളം (Malayalam)',
              subtitle: 'സമ്പൂർണ്ണ മലയാളം ഇന്റർഫേസും വേദ ജ്യോതിഷ വ്യാഖ്യാനങ്ങളും',
              isSelected: _selectedLanguage == AppLanguage.malayalam,
              onTap: () {
                setState(() => _selectedLanguage = AppLanguage.malayalam);
                AppLanguageService.instance.setLanguage(AppLanguage.malayalam);
              },
            ),
            const SizedBox(height: 8),
            _optionTile(
              icon: Icons.forum_outlined,
              title: 'Manglish (Malayalam in English)',
              subtitle: 'Conversational blend of Malayalam written in English letters',
              isSelected: _selectedLanguage == AppLanguage.manglish,
              onTap: () {
                setState(() => _selectedLanguage = AppLanguage.manglish);
                AppLanguageService.instance.setLanguage(AppLanguage.manglish);
              },
            ),
          ],
        );
      case 1:
        return Column(
          children: [
            _optionTile(
              icon: Icons.school_rounded,
              title: avaraTr('Youth & Explorer (Under 22)'),
              subtitle: avaraTr('Vibrant energetic graphics, study and career focus'),
              isSelected: _selectedAgeGroup == AgeGroup.youth,
              onTap: () {
                setState(() {
                  _selectedAgeGroup = AgeGroup.youth;
                  _selectedFocus = AgeProfileService.instance.getSurveyFocusOptions(AgeGroup.youth).first.title;
                  _selectedChallenge = AgeProfileService.instance.getSurveyChallengeOptions(AgeGroup.youth).first.title;
                });
              },
            ),
            const SizedBox(height: 10),
            _optionTile(
              icon: Icons.work_outline_rounded,
              title: avaraTr('Achiever & Mindful Professional (22 - 45)'),
              subtitle: avaraTr('Sleek executive visuals, mindfulness & financial balance'),
              isSelected: _selectedAgeGroup == AgeGroup.adult,
              onTap: () {
                setState(() {
                  _selectedAgeGroup = AgeGroup.adult;
                  _selectedFocus = AgeProfileService.instance.getSurveyFocusOptions(AgeGroup.adult).first.title;
                  _selectedChallenge = AgeProfileService.instance.getSurveyChallengeOptions(AgeGroup.adult).first.title;
                });
              },
            ),
            const SizedBox(height: 10),
            _optionTile(
              icon: Icons.spa_rounded,
              title: avaraTr('Grace & Serenity (45+)'),
              subtitle: avaraTr('Sacred gold lotus, daily peace & health focus'),
              isSelected: _selectedAgeGroup == AgeGroup.senior,
              onTap: () {
                setState(() {
                  _selectedAgeGroup = AgeGroup.senior;
                  _selectedFocus = AgeProfileService.instance.getSurveyFocusOptions(AgeGroup.senior).first.title;
                  _selectedChallenge = AgeProfileService.instance.getSurveyChallengeOptions(AgeGroup.senior).first.title;
                });
              },
            ),
          ],
        );
      case 2:
        final focusOptions = AgeProfileService.instance.getSurveyFocusOptions(_selectedAgeGroup);
        return Column(
          children: focusOptions.map((opt) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _optionTile(
                icon: opt.icon,
                title: opt.title,
                subtitle: opt.subtitle,
                isSelected: _selectedFocus == opt.title,
                onTap: () => setState(() => _selectedFocus = opt.title),
              ),
            );
          }).toList(),
        );
      case 3:
        final challengeOptions = AgeProfileService.instance.getSurveyChallengeOptions(_selectedAgeGroup);
        return Column(
          children: challengeOptions.map((opt) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _optionTile(
                icon: opt.icon,
                title: opt.title,
                subtitle: opt.subtitle,
                isSelected: _selectedChallenge == opt.title,
                onTap: () => setState(() => _selectedChallenge = opt.title),
              ),
            );
          }).toList(),
        );
      case 4:
      default:
        final toneTitle = _selectedAgeGroup == AgeGroup.youth
            ? 'High-Energy & Gamified Streaks'
            : (_selectedAgeGroup == AgeGroup.senior
                ? 'Serene, Reverent & Peaceful'
                : 'Action-Oriented & Executive Steps');
        final toneSub = _selectedAgeGroup == AgeGroup.youth
            ? 'Fast, encouraging prompts with level-ups and energetic motivation'
            : (_selectedAgeGroup == AgeGroup.senior
                ? 'Comforting Vedic wisdom with gentle warmth and spiritual calmness'
                : 'Clear, structured milestones that fit a demanding daily routine');

        return Column(
          children: [
            _optionTile(
              icon: Icons.bolt_rounded,
              title: toneTitle,
              subtitle: toneSub,
              isSelected: _selectedStyle == toneTitle || _selectedStyle == 'Practical & Action-Oriented Steps',
              onTap: () => setState(() => _selectedStyle = toneTitle),
            ),
            const SizedBox(height: 10),
            _optionTile(
              icon: Icons.psychology_rounded,
              title: 'Science & Behavioral Neuroscience',
              subtitle: 'Explains dopamine, prefrontal focus, and neuroplasticity facts',
              isSelected: _selectedStyle == 'Science & Behavioral Neuroscience',
              onTap: () => setState(() => _selectedStyle = 'Science & Behavioral Neuroscience'),
            ),
            const SizedBox(height: 10),
            _optionTile(
              icon: Icons.self_improvement_rounded,
              title: 'Timeless Vedic Wisdom',
              subtitle: 'Anchored in Patanjali sutras, dosha balance, and planetary harmony',
              isSelected: _selectedStyle == 'Timeless Vedic Wisdom',
              onTap: () => setState(() => _selectedStyle = 'Timeless Vedic Wisdom'),
            ),
          ],
        );
    }
  }

  Widget _optionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.blue.withValues(alpha: 0.08) : AppColors.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? AppColors.blue : AppColors.border,
            width: isSelected ? 1.8 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.blue : Colors.white,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 18,
                color: isSelected ? Colors.white : AppColors.secondaryText,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: isSelected ? AppColors.blue : AppColors.deepNavy,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              const Icon(Icons.check_circle_rounded, color: AppColors.blue, size: 18),
          ],
        ),
      ),
    );
  }

  Future<void> _finishSurvey() async {
    await AppLanguageService.instance.setLanguage(_selectedLanguage);
    await SurveyService.instance.saveSurveyResponse(
      ageGroup: _selectedAgeGroup,
      primaryFocus: _selectedFocus,
      habitChallenge: _selectedChallenge,
      guidanceStyle: _selectedStyle,
    );
    if (mounted) {
      Navigator.of(context).pop();
      widget.onCompleted();
    }
  }
}
