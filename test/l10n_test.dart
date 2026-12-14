import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/l10n/app_language.dart';
import 'package:foodconnect_pakistan/l10n/urdu.dart';
import 'package:foodconnect_pakistan/repositories/account_repository.dart';
import 'package:foodconnect_pakistan/repositories/map_places.dart';
import 'package:foodconnect_pakistan/utils/opening_hours.dart';
import 'package:foodconnect_pakistan/utils/rider_online.dart';
import 'package:foodconnect_pakistan/utils/rider_ratings.dart';

/// A Dart single-quoted literal body: anything but quote, backslash or newline, or an escape.
const _lit = r"'((?:[^'\\\n]|\\.)*)'";

/// One or more adjacent single-quoted literals ('a' 'b'), joined.
const _lits = "((?:$_lit\\s*)+)";

final _trCall = RegExp('\\btrf?\\(\\s*$_lits[,)]');
final _trnCall = RegExp('\\btrn\\([^,()]*(?:\\([^()]*\\))?[^,()]*,\\s*$_lits,\\s*$_lits[,)]');
final _oneLit = RegExp(_lit);

/// Joins adjacent literals and undoes the simple escapes (\' \" \\ \n \$).
String _join(String lits) => _oneLit
    .allMatches(lits)
    .map((m) => m.group(1)!.replaceAllMapped(RegExp(r'\\(.)'), (e) {
          final c = e.group(1)!;
          return c == 'n' ? '\n' : c;
        }))
    .join();

/// Every English key used in tr/trf/trn calls in lib/, with the files using it.
Map<String, Set<String>> _keysInCode() {
  final keys = <String, Set<String>>{};
  final files = Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
  for (final f in files) {
    final path = f.path.replaceAll('\\', '/');
    if (path.contains('/l10n/')) continue;
    final src = f.readAsStringSync();
    for (final m in _trCall.allMatches(src)) {
      keys.putIfAbsent(_join(m.group(1)!), () => {}).add(path);
    }
    for (final m in _trnCall.allMatches(src)) {
      for (final g in [m.group(1)!, m.group(3)!]) {
        keys.putIfAbsent(_join(g), () => {}).add(path);
      }
    }
  }
  // Interpolated texts ('$x') can't be keys; they are reported separately by the analyzer review.
  keys.removeWhere((k, _) => k.contains(r'$'));
  return keys;
}

void main() {
  tearDown(() => AppLanguage.instance.setForTest('en'));

  group('Urdu', () {
    test('tr, trf and trn return Urdu with the values filled in', () {
      AppLanguage.instance.setForTest('ur');
      expect(tr('Open now'), 'ابھی کھلا ہے');
      expect(trf('Opens in {min} min', {'min': 40}), '40 منٹ میں کھلے گا');
      expect(trn(1, '1 item', '{n} items'), '1 آئٹم');
      expect(trn(3, '1 item', '{n} items'), '3 آئٹمز');
      expect(OpeningHours.statusAt('11:00', '23:00', DateTime(2026, 1, 1, 8))!.text, 'بند · 11:00 AM کھلے گا');
      expect(OpeningHours.formatRange('00:00', '00:00'), '24 گھنٹے کھلا ہے');
      expect(RiderRatings.line(const RatingSummary(4.5, 12)), '★ 4.5 (12 ریٹنگز)');
      expect(RiderDeliveryKind.message(RiderDeliveryKind.food.phrase, 'Model Town'),
          contains('Model Town میں ریسٹورنٹ سے کھانا کی ڈیلیوری'));
      expect(trf('Did {name} deliver for you? Rate them', {'name': 'Ali'}), isNot(contains('{name}')));
      // Constants translated where they are returned (keys must match the English exactly).
      for (final english in [
        AccountRepository.errPassword, AccountRepository.errExists, AccountRepository.errCode,
        AccountRepository.errPhone, AccountRepository.errLogin, AccountRepository.errNotEnabled,
        AccountRepository.errNetwork, AccountRepository.errTooMany, AccountRepository.notConnected,
        MapPlacesDownloader.busyMessage,
      ]) {
        expect(urduTexts.containsKey(english), isTrue, reason: english);
      }
    });

    test('English stays English', () {
      AppLanguage.instance.setForTest('en');
      expect(tr('Open now'), 'Open now');
      expect(trn(2, '1 item', '{n} items'), '2 items');
    });

    test(
      'every tr/trf/trn text in lib/ has an Urdu translation',
      () {
        final keys = _keysInCode();
        final missing = keys.keys.where((k) => !urduTexts.containsKey(k)).toList()..sort();
        for (final k in missing) {
          // ignore: avoid_print
          print('Missing Urdu: "$k"  (${keys[k]!.join(', ')})');
        }
        // ignore: avoid_print
        print('${keys.length} texts in code, ${missing.length} without Urdu.');
        expect(missing, isEmpty);
      },
    );
  });
}
