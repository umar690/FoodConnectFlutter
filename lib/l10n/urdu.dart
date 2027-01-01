import 'ur_1.dart';
import 'ur_10.dart';
import 'ur_11.dart';
import 'ur_2.dart';
import 'ur_3.dart';
import 'ur_4.dart';
import 'ur_5.dart';
import 'ur_6.dart';
import 'ur_7.dart';
import 'ur_8.dart';
import 'ur_9.dart';

/// Every Urdu translation: English text (exactly as in the code, with {name} placeholders) -> Urdu.
final Map<String, String> urduTexts = {
  ...urPart1,
  ...urPart2,
  ...urPart3,
  ...urPart4,
  ...urPart5,
  ...urPart6,
  ...urPart7,
  ...urPart8,
  ...urPart9,
  ...urPart10,
  ...urPart11,
  // Templates without words (same in both languages).
  '{place} · {text}': '{place} · {text}',
  '📰 {title}': '📰 {title}',
  // Settings → Language
  'Language': 'زبان',
  'Phone’s language': 'فون کی زبان',
};
