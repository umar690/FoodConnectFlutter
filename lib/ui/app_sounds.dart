import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';

import '../l10n/app_language.dart';
import '../notifications/app_notifications.dart';

/// The app's sounds and buzzes, played with what every phone already has (no sound files):
/// the phone's notification sound for things worth hearing (a new order for the restaurant, the
/// customer's order sent / confirmed / ready / delivered), and the system click with a vibration
/// pattern for moments like switching to the restaurant, administrator or customer app.
class AppSounds {
  AppSounds._();

  /// Silent in widget tests (no phone sound or vibration there).
  static bool get _on {
    try {
      return !Platform.environment.containsKey('FLUTTER_TEST');
    } catch (_) {
      return false;
    }
  }

  static Future<void> _pause(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

  static void _click() => SystemSound.play(SystemSoundType.click);

  /// A new order for the restaurant: the phone's alert sound and three strong buzzes.
  static Future<void> newOrder(int count) async {
    if (!_on) return;
    unawaited(
      AppNotifications.instance.ping(
        count > 1 ? trf('🔔 {n} new orders', {'n': count}) : tr('🔔 New order!'),
        tr('Open Orders to confirm it.'),
        clearAfter: const Duration(minutes: 2),
      ),
    );
    SystemSound.play(SystemSoundType.alert);
    for (var i = 0; i < 3; i++) {
      await HapticFeedback.heavyImpact();
      await _pause(180);
    }
  }

  /// A delivery for this rider: as loud as a new order.
  static Future<void> riderOrder(String restaurant) async {
    if (!_on) return;
    unawaited(
      AppNotifications.instance.ping(
        tr('🛵 New delivery for you!'),
        trf('From {restaurant}. Open the app to answer.', {'restaurant': restaurant}),
        clearAfter: const Duration(minutes: 2),
      ),
    );
    SystemSound.play(SystemSoundType.alert);
    for (var i = 0; i < 3; i++) {
      await HapticFeedback.heavyImpact();
      await _pause(180);
    }
  }

  /// The customer's order went to the restaurant.
  static Future<void> orderPlaced(String restaurant) async {
    if (!_on) return;
    unawaited(
      AppNotifications.instance.ping(
        trf('✅ Order sent to {restaurant}', {'restaurant': restaurant}),
        tr('We’ll tell you when they confirm it.'),
      ),
    );
    await HapticFeedback.mediumImpact();
    await _pause(120);
    await HapticFeedback.lightImpact();
  }

  /// The order card moved on (confirmed, ready, delivered) while the customer is looking.
  static Future<void> orderStep(String title, String body) async {
    if (!_on) return;
    unawaited(AppNotifications.instance.ping(title, body));
    SystemSound.play(SystemSoundType.alert);
    await HapticFeedback.mediumImpact();
  }

  /// Switching between the customer, restaurant and administrator apps: a whoosh of buzzes
  /// timed with the switch animation, with a click as it starts and as it lands.
  static Future<void> modeSwitch() async {
    if (!_on) return;
    _click();
    await HapticFeedback.selectionClick();
    await _pause(160);
    await HapticFeedback.lightImpact();
    await _pause(420);
    await HapticFeedback.mediumImpact();
    await _pause(520);
    _click();
    await HapticFeedback.heavyImpact();
  }

  /// The welcome popup opening.
  static Future<void> welcome() async {
    if (!_on) return;
    _click();
    await HapticFeedback.lightImpact();
    await _pause(140);
    await HapticFeedback.selectionClick();
  }

  /// Something saved / done (a rating sent, a menu item saved).
  static Future<void> success() async {
    if (!_on) return;
    _click();
    await HapticFeedback.mediumImpact();
  }
}
