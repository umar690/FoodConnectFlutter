import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_update.dart';
import 'backend.dart';

/// One error a phone sent.
class AppError {
  const AppError({
    required this.id,
    required this.message,
    this.details = '',
    this.app = '',
    this.version = '',
    this.system = '',
    this.at,
  });

  final String id;
  final String message;
  final String details;
  final String app;
  final String version;
  final String system;
  final DateTime? at;

  factory AppError.fromMap(String id, Map<String, dynamic> m) {
    String text(String key) => m[key] is String ? m[key] as String : '';
    return AppError(
      id: id,
      message: text('message'),
      details: text('details'),
      app: text('app'),
      version: text('version'),
      system: text('system'),
      at: m['createdAt'] is Timestamp ? (m['createdAt'] as Timestamp).toDate() : null,
    );
  }
}

/// The same error from one or more phones, newest first.
class AppErrorGroup {
  const AppErrorGroup(this.errors);

  final List<AppError> errors;
  AppError get last => errors.first;
}

/// Errors in the app, so an administrator sees them without anyone having to tell. A phone keeps an
/// error until it could be sent, sends each one once a day, and five a day at most. Only what went
/// wrong in the code is sent: emails, numbers and links are taken out.
class AppErrors {
  AppErrors._();

  static const collection = 'AppErrors';
  static const slots = 5;
  static const _kWaiting = 'app_errors.waiting';
  static const _kSent = 'app_errors.sent';
  static const _kSlot = 'app_errors.slot';

  static CollectionReference<Map<String, dynamic>> get _col => Backend.db.collection(collection);

  /// Listens for errors nobody caught (only in the real app: while developing they're on the screen).
  static void listen() {
    if (!kReleaseMode) return;
    final before = FlutterError.onError;
    FlutterError.onError = (d) {
      before?.call(d);
      unawaited(report(d.exception, d.stack));
    };
    PlatformDispatcher.instance.onError = (e, s) {
      unawaited(report(e, s));
      return false; // also written to the phone's log, as before
    };
  }

  /// A lost connection or a refused read isn't a mistake in the app.
  static bool isOrdinary(Object e) {
    if (e is FirebaseException) {
      return const {
        'unavailable',
        'permission-denied',
        'deadline-exceeded',
        'cancelled',
        'aborted',
        'network-request-failed',
      }.contains(e.code);
    }
    if (e is TimeoutException || e is IOException) return true;
    final s = '$e';
    return s.contains('ClientException') || s.contains('SocketException') || s.contains('NetworkImageLoadException');
  }

  /// [text] without anything that could belong to a person.
  static String clean(String text, int max) {
    final t = text
        .replaceAll(RegExp(r'[\w.+-]+@[\w-]+(\.[\w-]+)+'), '[email]')
        .replaceAll(RegExp(r'https?://\S+'), '[link]')
        .replaceAll(RegExp(r'\+?\d[\d\s-]{5,}\d'), '[number]')
        .trim();
    return t.length > max ? t.substring(0, max) : t;
  }

  /// The error in a few words; a text the user typed (FormatException's source) is left out.
  static String messageOf(Object e) {
    final text = e is FormatException ? e.message : '$e';
    final m = clean('${e.runtimeType}: $text', 500);
    return m.isEmpty ? 'Unknown error' : m;
  }

  static String _today(DateTime now) => '${now.year}-${now.month}-${now.day}';

  /// Keeps the error, unless this phone had the same one today, and sends what is waiting.
  static Future<void> report(Object e, StackTrace? stack, {DateTime? now}) async {
    try {
      if (isOrdinary(e)) return;
      final p = await SharedPreferences.getInstance();
      final message = messageOf(e);
      final key = '${_today(now ?? DateTime.now())}|$message';
      final sent = p.getStringList(_kSent) ?? const [];
      final day = key.substring(0, key.indexOf('|') + 1);
      final today = [for (final s in sent) if (s.startsWith(day)) s];
      if (today.contains(key) || today.length >= slots) return;
      await p.setStringList(_kSent, [...today, key]);
      final waiting = p.getStringList(_kWaiting) ?? const [];
      if (waiting.length >= slots) return;
      await p.setStringList(_kWaiting, [
        ...waiting,
        jsonEncode({'message': message, 'details': clean('${stack ?? ''}', 4000), 'version': AppUpdate.current}),
      ]);
      await flush();
    } catch (x) {
      debugPrint('Error report: $x'); // never an error because of an error
    }
  }

  static bool _sending = false;

  /// Sends what is waiting; what can't go now (offline) stays for the next start.
  static Future<void> flush() async {
    if (_sending || !Backend.isConfigured) return;
    _sending = true;
    try {
      final p = await SharedPreferences.getInstance();
      for (final raw in p.getStringList(_kWaiting) ?? const <String>[]) {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        final uid = (await Backend.withUser()).uid;
        final slot = '${(p.getInt(_kSlot) ?? 0) % slots}';
        try {
          await _col.doc('${uid}_$slot').set({
            ...m,
            'uid': uid,
            'slot': slot,
            'app': AppUpdate.isIPhone ? 'iphone' : 'android',
            'system': clean('${Platform.operatingSystem} ${Platform.operatingSystemVersion}', 80),
            'createdAt': FieldValue.serverTimestamp(),
          }).timeout(const Duration(seconds: 20));
        } on FirebaseException catch (e) {
          // Refused (five were sent today, or the rules aren't published): dropped. Else it waits.
          if (e.code != 'permission-denied') rethrow;
        }
        await p.setInt(_kSlot, int.parse(slot) + 1);
        await p.setStringList(_kWaiting, [
          for (final w in p.getStringList(_kWaiting) ?? const <String>[])
            if (w != raw) w,
        ]);
      }
    } catch (e) {
      debugPrint('Error reports wait: $e');
    } finally {
      _sending = false;
    }
  }

  // ---- Administrator ----

  static Future<List<AppError>> recent() async {
    final snap = await _col
        .orderBy('createdAt', descending: true)
        .limit(200)
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 20));
    return [for (final d in snap.docs) AppError.fromMap(d.id, d.data())];
  }

  /// The same error in the same app together, the newest first.
  static List<AppErrorGroup> grouped(Iterable<AppError> all) {
    final groups = <String, List<AppError>>{};
    for (final e in all) {
      groups.putIfAbsent('${e.app}|${e.message}', () => []).add(e);
    }
    return [for (final g in groups.values) AppErrorGroup(g)];
  }

  static Future<void> remove(AppErrorGroup g) async {
    final batch = Backend.db.batch();
    for (final e in g.errors) {
      batch.delete(_col.doc(e.id));
    }
    await batch.commit().timeout(const Duration(seconds: 15));
  }
}
