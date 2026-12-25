import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/core/localization/bilingual_text.dart';
import 'package:skavia/core/services/app_language_service.dart';
import 'package:skavia/core/utils/formatters.dart';
import 'package:skavia/core/utils/user_error_text.dart';

const _bengaliDigits = '০১২৩৪৫৬৭৮৯';
final _bengaliLetter = RegExp(r'[\u0980-\u09F1]');

String _asciiDigits(String text) => text.replaceAllMapped(
  RegExp('[$_bengaliDigits]'),
  (m) => _bengaliDigits.indexOf(m[0]!).toString(),
);

List<String> _percentages(String text) =>
    RegExp(r'(\d+)%').allMatches(_asciiDigits(text)).map((m) => m[1]!).toList()
      ..sort();

/// Every simple `pick('English', 'Bengali')` pair written in the app.
List<(String file, String en, String bn)> _pairs() {
  final pair = RegExp(
    r"\b(?:pick|pickText)\(\s*'((?:[^'\\]|\\.)*)',\s*'((?:[^'\\]|\\.)*)',?\s*\)",
  );
  return [
    for (final file in Directory('lib').listSync(recursive: true))
      if (file is File && file.path.endsWith('.dart'))
        for (final m in pair.allMatches(file.readAsStringSync()))
          (file.path, m[1]!, m[2]!),
  ];
}

void main() {
  tearDown(() => AppLanguageService.localeNotifier.value = 'en');

  test('stored values are shown in the chosen language only', () {
    expect(localizedText('Completed'), 'Completed');
    AppLanguageService.localeNotifier.value = 'bn';
    expect(localizedText('Completed'), 'সম্পন্ন');
    // The database and older screens spell the same status differently.
    expect(localizedText('EscrowHeld'), localizedText('Escrow Held'));
    expect(localizedText('IN_PROGRESS'), localizedText('In Progress'));
    // Names and other text we do not know stay as they were written.
    expect(localizedText('Rahim Uddin'), 'Rahim Uddin');
  });

  test('error text follows the language', () {
    expect(
      userErrorText(Exception('x')),
      'Check your connection and try again.',
    );
    AppLanguageService.localeNotifier.value = 'bn';
    expect(userErrorText(Exception('x')), matches(_bengaliLetter));
    expect(
      userErrorText(StateError('Could not create project.')),
      'প্রজেক্ট তৈরি করা যায়নি।',
    );
  });

  test('dates and digits follow the language', () {
    expect(Formatters.localizeDate('Sat, 26 Dec'), 'Sat, 26 Dec');
    expect(Formatters.localizeDigits('1500'), '1500');
    AppLanguageService.localeNotifier.value = 'bn';
    expect(Formatters.localizeDate('Sat, 26 Dec'), 'শনি, ২৬ ডিসেম্বর');
    expect(Formatters.localizeDate('10:05 AM'), '১০:০৫ AM');
    expect(Formatters.localizeDigits('1500'), '১৫০০');
  });

  test('hourly rates passed to the profile keep digits that can be read', () {
    // The profile screen reads the number back out of this text to work out
    // the price, so it must not use Bengali digits in either language.
    for (final path in [
      'lib/features/customer/presentation/screens/category_catalog_screen.dart',
      'lib/features/customer/presentation/widgets/featured_workers_section.dart',
    ]) {
      final source = File(path).readAsStringSync();
      final start = source.indexOf("'hourlyRate':");
      expect(start, greaterThan(0), reason: path);
      final value = source.substring(start, start + 420);
      expect(value, contains('/ঘণ্টা'), reason: path);
      expect(value.split("'skills'").first, isNot(contains('BengaliDigits')));
      expect(value.split("'skills'").first, isNot(contains('localizeDigits')));
    }
  });

  test('Bengali text says the same thing as the English text', () {
    final pairs = _pairs();
    expect(pairs.length, greaterThan(900));
    for (final (file, en, bn) in pairs) {
      final where = '$file\n  $en\n  $bn';
      expect(bn, matches(_bengaliLetter), reason: where);
      expect(_percentages(bn), _percentages(en), reason: where);
    }
  });

  test('Bengali advice never ties the completion code to arrival', () {
    for (final (file, en, bn) in _pairs()) {
      if (!bn.contains('কোড')) continue;
      final sharesCode = RegExp('কোড[^।]*(দিন|দেখান)').hasMatch(bn);
      if (sharesCode) {
        expect(bn, isNot(contains('পৌঁছ')), reason: '$file\n  $en\n  $bn');
      }
    }
  });
}
