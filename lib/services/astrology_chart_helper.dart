import 'dart:math' as math;
import 'dart:typed_data';

import 'package:avara_astrology_trial/services/avara_geocoder.dart';
import 'package:avara_astrology_trial/telugu_kundali.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:sweph/sweph.dart' show AssetLoader;

const List<String> _kSharedEpheAssets = [
  'packages/sweph/assets/ephe/sepl_18.se1',
  'packages/sweph/assets/ephe/semo_18.se1',
  'packages/sweph/assets/ephe/seas_18.se1',
  'packages/sweph/assets/ephe/sefstars.txt',
  'packages/sweph/assets/ephe/seleapsec.txt',
  'packages/sweph/assets/ephe/seasnam.txt',
  'packages/sweph/assets/ephe/seorbel.txt',
];

class _SharedBundleAssetLoader implements AssetLoader {
  @override
  Future<Uint8List> load(String assetPath) async {
    final byteData = await rootBundle.load(assetPath);
    return byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
  }
}

/// Shared helper to geocode a birth place and compute a Nirayana Lahiri
/// Janma Kundali chart using Swiss Ephemeris, with a pure-Dart astronomical
/// fallback when native/WASM Swiss Ephemeris is unavailable (e.g. web debug).
class AstrologyChartHelper {
  AstrologyChartHelper._();

  static Future<({Map<String, dynamic> chart, String resolvedPlace})>
      calculateChart({
    required int year,
    required int month,
    required int day,
    int? hour,
    int? minute,
    required String place,
    double timezoneOffsetHours = 5.5,
    int ayanamsa = 1,
  }) async {
    final geo = await AvaraGeocoder.geocode(place);

    final localHour = hour ?? 12;
    final localMinute = minute ?? 0;
    final localMinutes = localHour * 60 + localMinute;
    final offsetMinutes = (timezoneOffsetHours * 60).round();

    int utcMinutes = localMinutes - offsetMinutes;
    int dayDelta = 0;
    while (utcMinutes < 0) {
      utcMinutes += 24 * 60;
      dayDelta -= 1;
    }
    while (utcMinutes >= 24 * 60) {
      utcMinutes -= 24 * 60;
      dayDelta += 1;
    }

    final hourUtc = (utcMinutes ~/ 60) + (utcMinutes % 60) / 60.0;
    var utcYear = year;
    var utcMonth = month;
    var utcDay = day;
    if (dayDelta != 0) {
      final adj =
          DateTime.utc(year, month, day).add(Duration(days: dayDelta));
      utcYear = adj.year;
      utcMonth = adj.month;
      utcDay = adj.day;
    }

    try {
      final calculator = TeluguKundaliCalculator(
        ayanamsa: ayanamsa,
        epheAssets: _kSharedEpheAssets,
        assetLoader: _SharedBundleAssetLoader(),
        epheFilesPath: 'ephe_files',
      );

      final chart = await calculator.calculateFullKundali(
        utcYear,
        utcMonth,
        utcDay,
        hourUtc,
        geo.latitude,
        geo.longitude,
      );

      return (chart: chart, resolvedPlace: geo.displayName);
    } catch (_) {
      // Pure-Dart astronomical fallback when sweph WASM/native library fails.
      final fallbackChart = buildPureDartChart(
        year: utcYear,
        month: utcMonth,
        day: utcDay,
        hourUtc: hourUtc,
        lat: geo.latitude,
        lon: geo.longitude,
      );
      return (chart: fallbackChart, resolvedPlace: geo.displayName);
    }
  }

  /// Recalculates a Kundali from stored `birth_date`, `birth_time`, `birth_place`.
  static Future<Map<String, dynamic>?> calculateFromStored(
    Map<String, String> stored,
  ) async {
    final parsed = _parseStored(stored);
    if (parsed == null) return null;

    final result = await calculateChart(
      year: parsed.year,
      month: parsed.month,
      day: parsed.day,
      hour: parsed.hour,
      minute: parsed.minute,
      place: parsed.place,
    );
    return result.chart;
  }

  /// Synchronous pure-Dart chart calculation from stored birth details (IST default).
  static Map<String, dynamic>? buildPureDartChartFromStored(
    Map<String, String> stored,
  ) {
    final parsed = _parseStored(stored);
    if (parsed == null) return null;

    final localHour = parsed.hour ?? 12;
    final localMinute = parsed.minute ?? 0;
    int utcMinutes = (localHour * 60 + localMinute) - 330;
    int dayDelta = 0;
    while (utcMinutes < 0) {
      utcMinutes += 24 * 60;
      dayDelta -= 1;
    }
    while (utcMinutes >= 24 * 60) {
      utcMinutes -= 24 * 60;
      dayDelta += 1;
    }
    final adj = DateTime.utc(parsed.year, parsed.month, parsed.day)
        .add(Duration(days: dayDelta));
    final hourUtc = (utcMinutes ~/ 60) + (utcMinutes % 60) / 60.0;

    return buildPureDartChart(
      year: adj.year,
      month: adj.month,
      day: adj.day,
      hourUtc: hourUtc,
      lat: 17.3850,
      lon: 78.4867,
    );
  }

  static ({int year, int month, int day, int? hour, int? minute, String place})?
      _parseStored(Map<String, String> stored) {
    final dateStr = stored['birth_date'];
    final timeStr = stored['birth_time'] ?? '';
    final placeStr = stored['birth_place'];
    if (dateStr == null ||
        dateStr.isEmpty ||
        placeStr == null ||
        placeStr.isEmpty) {
      return null;
    }

    final dateParts = dateStr.split('-');
    if (dateParts.length != 3) return null;
    final year = int.tryParse(dateParts[0]);
    final month = int.tryParse(dateParts[1]);
    final day = int.tryParse(dateParts[2]);
    if (year == null || month == null || day == null) return null;

    int? hour;
    int? minute;
    if (timeStr.isNotEmpty) {
      final timeParts = timeStr.split(':');
      if (timeParts.length >= 2) {
        hour = int.tryParse(timeParts[0]);
        minute = int.tryParse(timeParts[1]);
      }
    }
    return (
      year: year,
      month: month,
      day: day,
      hour: hour,
      minute: minute,
      place: placeStr,
    );
  }

  /// Pure-Dart Nirayana Lahiri chart computation (mean orbital elements at J2000).
  static Map<String, dynamic> buildPureDartChart({
    required int year,
    required int month,
    required int day,
    required double hourUtc,
    required double lat,
    required double lon,
  }) {
    final jd = _julianDay(year, month, day, hourUtc);
    final d = jd - 2451545.0; // days from J2000.0
    final t = d / 36525.0;
    final ayanamsa = 23.853 + 1.39697 * t; // Lahiri ayanamsa

    double norm(double deg) {
      var x = deg % 360.0;
      if (x < 0) x += 360.0;
      return x;
    }

    // Tropical mean longitudes + equation of center for Sun & Moon
    final sunM = norm(357.5291 + 0.98560028 * d) * math.pi / 180.0;
    final sunTrop = norm(280.4665 + 0.98564736 * d + 1.9148 * math.sin(sunM) + 0.0200 * math.sin(2 * sunM));

    final moonL0 = norm(218.3165 + 13.17639648 * d);
    final moonM = norm(134.9634 + 13.06499295 * d) * math.pi / 180.0;
    final moonD = norm(297.8502 + 12.19074912 * d) * math.pi / 180.0;
    final moonTrop = norm(moonL0 + 6.289 * math.sin(moonM) + 1.274 * math.sin(2 * moonD - moonM) + 0.658 * math.sin(2 * moonD));

    final rahuTrop = norm(125.0445 - 0.05295377 * d);
    final mercuryTrop = norm(sunTrop + 14.0 * math.sin((174.79 + 4.09233 * d) * math.pi / 180.0));
    final venusTrop = norm(sunTrop + 28.0 * math.sin((50.41 + 1.60213 * d) * math.pi / 180.0));
    final marsTrop = norm(355.43 + 0.52402068 * d);
    final jupiterTrop = norm(34.35 + 0.08309121 * d);
    final saturnTrop = norm(50.08 + 0.03345965 * d);

    // Local Sidereal Time & Ascendant (Lagna)
    final gmst = norm(280.46061837 + 360.98564736629 * d);
    final lstRad = norm(gmst + lon) * math.pi / 180.0;
    final epsRad = (23.4393 - 0.0130 * t) * math.pi / 180.0;
    final latRad = lat * math.pi / 180.0;
    final ascTropRad = math.atan2(
      math.cos(lstRad),
      -(math.sin(lstRad) * math.cos(epsRad) + math.tan(latRad) * math.sin(epsRad)),
    );
    final ascTrop = norm(ascTropRad * 180.0 / math.pi);
    final siderealAsc = norm(ascTrop - ayanamsa);
    final ascRasi = (siderealAsc / 30.0).floor() % 12;

    Map<String, dynamic> buildBody(
      String name,
      String abbr,
      double tropLon, {
      bool isSidereal = false,
      bool retro = false,
    }) {
      final sid = isSidereal ? norm(tropLon) : norm(tropLon - ayanamsa);
      final rIdx = (sid / 30.0).floor() % 12;
      final nakIdx = (sid / 13.3333333333).floor() % 27;
      return {
        'name': name,
        'abbreviation': abbr,
        'sidereal_longitude': sid,
        'degrees_in_rasi': sid % 30.0,
        'rasi_index': rIdx,
        'rasi_name_telugu': _teluguRasiNames[rIdx],
        'rasi_name_sanskrit': _sanskritRasiNames[rIdx],
        'rasi_name_english': _englishRasiNames[rIdx],
        'nakshatra_index': nakIdx,
        'nakshatra_name_telugu': _teluguNakshatraNames[nakIdx],
        'nakshatra_name_sanskrit': _sanskritNakshatraNames[nakIdx],
        'nakshatra_lord': _nakshatraLords[nakIdx],
        'pada': ((sid / 3.3333333333).floor() % 4) + 1,
        'degrees_in_nakshatra': sid % 13.3333333333,
        'is_retrograde': retro,
        'house': ((rIdx - ascRasi + 12) % 12) + 1,
      };
    }

    final rahuSid = norm(rahuTrop - ayanamsa);
    final ketuSid = norm(rahuSid + 180.0);

    final planets = <String, Map<String, dynamic>>{
      'Sun': buildBody('Sun', 'Su', sunTrop),
      'Moon': buildBody('Moon', 'Mo', moonTrop),
      'Mars': buildBody('Mars', 'Ma', marsTrop),
      'Mercury': buildBody('Mercury', 'Me', mercuryTrop),
      'Jupiter': buildBody('Jupiter', 'Ju', jupiterTrop),
      'Venus': buildBody('Venus', 'Ve', venusTrop),
      'Saturn': buildBody('Saturn', 'Sa', saturnTrop),
      'Rahu': buildBody('Rahu', 'Ra', rahuSid, isSidereal: true, retro: true),
      'Ketu': buildBody('Ketu', 'Ke', ketuSid, isSidereal: true, retro: true),
    };

    final ascNakIdx = (siderealAsc / 13.3333333333).floor() % 27;
    final lagna = {
      'name': 'Lagna',
      'abbreviation': 'As',
      'sidereal_longitude': siderealAsc,
      'degrees_in_rasi': siderealAsc % 30.0,
      'rasi_index': ascRasi,
      'rasi_name_telugu': _teluguRasiNames[ascRasi],
      'rasi_name_sanskrit': _sanskritRasiNames[ascRasi],
      'rasi_name_english': _englishRasiNames[ascRasi],
      'nakshatra_index': ascNakIdx,
      'nakshatra_name_telugu': _teluguNakshatraNames[ascNakIdx],
      'nakshatra_name_sanskrit': _sanskritNakshatraNames[ascNakIdx],
      'nakshatra_lord': _nakshatraLords[ascNakIdx],
      'pada': ((siderealAsc / 3.3333333333).floor() % 4) + 1,
      'degrees_in_nakshatra': siderealAsc % 13.3333333333,
      'is_retrograde': false,
      'house': 1,
    };

    final houses = <int, Map<String, dynamic>>{};
    for (int h = 1; h <= 12; h++) {
      final hRasi = (ascRasi + h - 1) % 12;
      final occ = <String>[
        for (final entry in planets.entries)
          if (entry.value['rasi_index'] == hRasi) entry.key,
      ];
      houses[h] = {
        'house_number': h,
        'rasi_index': hRasi,
        'rasi_name_telugu': _teluguRasiNames[hRasi],
        'rasi_name_sanskrit': _sanskritRasiNames[hRasi],
        'rasi_name_english': _englishRasiNames[hRasi],
        'lord': _rasiLords[hRasi],
        'occupants': occ,
        'significance': _houseSignificances[h - 1],
      };
    }

    // Vimshottari Mahadasha & Antardasha
    final moonNakIdx = planets['Moon']!['nakshatra_index'] as int;
    final startLord = _nakshatraLords[moonNakIdx];
    final startLordIdx = _vimshottariPlanets.indexOf(startLord);
    final degInNak = planets['Moon']!['degrees_in_nakshatra'] as double;
    final elapsedFrac = (degInNak / 13.3333333333).clamp(0.0, 1.0);
    final balanceYears = _vimshottariYears[startLordIdx] * (1.0 - elapsedFrac);

    final birthDt = DateTime.utc(year, month, day, hourUtc.floor(), ((hourUtc - hourUtc.floor()) * 60).floor());
    final timeline = <Map<String, dynamic>>[];
    Map<String, dynamic>? currentMahadasha;
    final now = DateTime.now().toUtc();

    for (int i = 0; i < 9; i++) {
      final idx = (startLordIdx + i) % 9;
      final planetName = _vimshottariPlanets[idx];
      final dur = _vimshottariYears[idx];
      final DateTime start = i == 0 ? birthDt : DateTime.parse(timeline[i - 1]['end_date'] as String);
      final DateTime end = i == 0
          ? birthDt.add(Duration(days: (balanceYears * 365.25).round()))
          : start.add(Duration(days: (dur * 365.25).round()));

      final item = {
        'planet': planetName,
        'duration_years': dur,
        'start_date': '${start.year.toString().padLeft(4, '0')}-${start.month.toString().padLeft(2, '0')}-${start.day.toString().padLeft(2, '0')}',
        'end_date': '${end.year.toString().padLeft(4, '0')}-${end.month.toString().padLeft(2, '0')}-${end.day.toString().padLeft(2, '0')}',
      };
      timeline.add(item);
      if (now.isAfter(start) && now.isBefore(end)) {
        currentMahadasha = item;
      }
    }
    currentMahadasha ??= timeline.first;

    Map<String, dynamic>? currentAntardasha;
    Map<String, dynamic>? nextAntardasha;
    final antardashas = <Map<String, dynamic>>[];
    final mLord = currentMahadasha['planet'] as String;
    final mLordIdx = _vimshottariPlanets.indexOf(mLord);
    final mStart = DateTime.parse(currentMahadasha['start_date'] as String);
    final mEnd = DateTime.parse(currentMahadasha['end_date'] as String);
    final totalDays = mEnd.difference(mStart).inDays.toDouble();
    DateTime aStart = mStart;
    for (int a = 0; a < 9; a++) {
      final aIdx = (mLordIdx + a) % 9;
      final aPlanet = _vimshottariPlanets[aIdx];
      final aDays = (totalDays * (_vimshottariYears[aIdx] / 120.0)).round();
      final aEnd = (a == 8) ? mEnd : aStart.add(Duration(days: aDays));
      final aEntry = {
        'planet': aPlanet,
        'mahadasha_lord': mLord,
        'start_date': '${aStart.year.toString().padLeft(4, '0')}-${aStart.month.toString().padLeft(2, '0')}-${aStart.day.toString().padLeft(2, '0')}',
        'end_date': '${aEnd.year.toString().padLeft(4, '0')}-${aEnd.month.toString().padLeft(2, '0')}-${aEnd.day.toString().padLeft(2, '0')}',
      };
      antardashas.add(aEntry);
      if (now.isAfter(aStart) && now.isBefore(aEnd)) {
        currentAntardasha = aEntry;
      }
      aStart = aEnd;
    }
    currentAntardasha ??= antardashas.first;
    final currIdx = antardashas.indexOf(currentAntardasha);
    if (currIdx + 1 < antardashas.length) {
      nextAntardasha = antardashas[currIdx + 1];
    }

    final rasiToPlanets = <int, List<String>>{
      for (int i = 0; i < 12; i++) i: <String>[],
    };
    for (final p in planets.values) {
      final rIdx = p['rasi_index'] as int;
      final abbr = p['abbreviation'] as String;
      rasiToPlanets[rIdx]!.add((p['is_retrograde'] == true) ? '${abbr}R' : abbr);
    }
    rasiToPlanets[ascRasi]!.add('As');

    return {
      'julian_day': jd,
      'timestamp_utc': DateTime.utc(year, month, day, hourUtc.floor(), ((hourUtc - hourUtc.floor()) * 60).floor()).toIso8601String(),
      'location': {'latitude': lat, 'longitude': lon},
      'ayanamsa': ayanamsa,
      'ayanamsa_name': 'Lahiri',
      'planets': planets,
      'lagna': lagna,
      'houses': houses,
      'vimshottari_dasha': {
        'starting_lord': startLord,
        'balance_years_at_birth': balanceYears,
        'current_mahadasha': currentMahadasha,
        'current_antardasha': currentAntardasha,
        'next_antardasha': nextAntardasha,
        'antardashas': antardashas,
        'timeline': timeline,
      },
      'rasi_to_planets': rasiToPlanets,
    };
  }

  static double _julianDay(int year, int month, int day, double hourUtc) {
    var y = year;
    var m = month;
    if (m <= 2) {
      y -= 1;
      m += 12;
    }
    final a = y ~/ 100;
    final b = 2 - a + (a ~/ 4);
    return (365.25 * (y + 4716)).floor() +
        (30.6001 * (m + 1)).floor() +
        day +
        (hourUtc / 24.0) +
        b -
        1524.5;
  }

  static const List<String> _teluguRasiNames = [
    'Mesha', 'Vrishabha', 'Mithuna', 'Karkataka', 'Simha', 'Kanya',
    'Tula', 'Vrischika', 'Dhanassu', 'Makara', 'Kumbha', 'Meena',
  ];

  static const List<String> _sanskritRasiNames = [
    'Mesha', 'Vrishabha', 'Mithuna', 'Karkata', 'Simha', 'Kanya',
    'Tula', 'Vrischika', 'Dhanus', 'Makara', 'Kumbha', 'Meena',
  ];

  static const List<String> _englishRasiNames = [
    'Aries', 'Taurus', 'Gemini', 'Cancer', 'Leo', 'Virgo',
    'Libra', 'Scorpio', 'Sagittarius', 'Capricorn', 'Aquarius', 'Pisces',
  ];

  static const List<String> _teluguNakshatraNames = [
    'Aswini', 'Bharani', 'Krittika', 'Rohini', 'Mrigasira', 'Arudra', 'Punarvasu', 'Pushyami', 'Aslesha', 'Makha',
    'Pubba', 'Uttara', 'Hasta', 'Chitta', 'Swati', 'Visakha', 'Anuradha', 'Jyeshta', 'Moola', 'Poorvashada',
    'Uttarashada', 'Sravana', 'Dhanishta', 'Satabhisha', 'Poorvabhadra', 'Uttarabhadra', 'Revati',
  ];

  static const List<String> _sanskritNakshatraNames = [
    'Ashvini', 'Bharani', 'Krittika', 'Rohini', 'Mrigashira', 'Ardra', 'Punarvasu', 'Pushya', 'Ashlesha', 'Magha',
    'Purva Phalguni', 'Uttara Phalguni', 'Hasta', 'Chitra', 'Swati', 'Vishakha', 'Anuradha', 'Jyeshtha', 'Mula',
    'Purva Ashadha', 'Uttara Ashadha', 'Shravana', 'Dhanishtha', 'Shatabhisha', 'Purva Bhadrapada', 'Uttara Bhadrapada', 'Revati',
  ];

  static const List<String> _nakshatraLords = [
    'Ketu', 'Venus', 'Sun', 'Moon', 'Mars', 'Rahu', 'Jupiter', 'Saturn', 'Mercury', 'Ketu',
    'Venus', 'Sun', 'Moon', 'Mars', 'Rahu', 'Jupiter', 'Saturn', 'Mercury', 'Ketu', 'Venus',
    'Sun', 'Moon', 'Mars', 'Rahu', 'Jupiter', 'Saturn', 'Mercury',
  ];

  static const List<String> _rasiLords = [
    'Mars', 'Venus', 'Mercury', 'Moon', 'Sun', 'Mercury',
    'Venus', 'Mars', 'Jupiter', 'Saturn', 'Saturn', 'Jupiter',
  ];

  static const List<String> _houseSignificances = [
    'House 1 (Lagna): Physical self, personality, vitality, life direction',
    'House 2 (Dhana): Wealth, speech, family, material resources, food habits',
    'House 3 (Sahaja): Courage, siblings, short travel, communication, willpower',
    'House 4 (Sukha): Mother, home, inner peace, vehicles, land, emotional stability',
    'House 5 (Putra): Intelligence, children, creativity, past-life merits (Purva Punya)',
    'House 6 (Ari): Health obstacles, debts, daily work, service, competitive strength',
    'House 7 (Kalatra): Marriage, spouse, partnerships, significant relationships',
    'House 8 (Ayur): Longevity, sudden changes, transformation, occult, shared resources',
    'House 9 (Bhagya): Fortune, dharma, higher wisdom, father, spiritual guidance',
    'House 10 (Karma): Career, profession, social status, fame, public actions',
    'House 11 (Labha): Gains, income, aspirations, friendships, elder siblings',
    'House 12 (Vyaya): Expenses, foreign travel, spiritual liberation (Moksha), sleep',
  ];

  static const List<String> _vimshottariPlanets = [
    'Ketu', 'Venus', 'Sun', 'Moon', 'Mars', 'Rahu', 'Jupiter', 'Saturn', 'Mercury',
  ];

  static const List<int> _vimshottariYears = [
    7, 20, 6, 10, 7, 18, 16, 19, 17,
  ];
}
