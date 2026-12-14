import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';

/// A strip that says "You’re offline · showing saved info" while the phone has no internet, and
/// "Back online · pull down to refresh" for a moment when it returns. Checks only while the app
/// is in the foreground.
class OfflineBanner extends StatefulWidget {
  const OfflineBanner({super.key});

  /// How often the connection is checked while the app is open.
  static const checkEvery = Duration(seconds: 10);
  static const backOnlineFor = Duration(milliseconds: 2500);

  /// Whether the internet can be reached (replaced in tests).
  @visibleForTesting
  static Future<bool> Function() isOnline = _lookup;

  static Future<bool> _lookup() async {
    try {
      final found = await InternetAddress.lookup('firestore.googleapis.com').timeout(const Duration(seconds: 5));
      return found.isNotEmpty && found.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false; // SocketException, TimeoutException, ...
    }
  }

  @override
  State<OfflineBanner> createState() => _OfflineBannerState();
}

enum _Show { none, offline, back }

class _OfflineBannerState extends State<OfflineBanner> with WidgetsBindingObserver {
  static const _grey = Color(0xFF6B625B);
  static const _green = Color(0xFF1B5E20);

  Timer? _timer;
  Timer? _hide;
  bool _offline = false;
  bool _checking = false;
  _Show _show = _Show.none;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _hide?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _start();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _start() {
    _timer?.cancel();
    _timer = Timer.periodic(OfflineBanner.checkEvery, (_) => _check());
    _check();
  }

  Future<void> _check() async {
    if (_checking) return;
    _checking = true;
    final online = await OfflineBanner.isOnline();
    _checking = false;
    if (!mounted || online == !_offline) return;
    _offline = !online;
    _hide?.cancel();
    setState(() => _show = _offline ? _Show.offline : _Show.back);
    if (!_offline) {
      _hide = Timer(OfflineBanner.backOnlineFor, () {
        if (mounted) setState(() => _show = _Show.none);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final strip = _show == _Show.none
        ? const SizedBox(width: double.infinity)
        : Semantics(
            liveRegion: true,
            child: Container(
              width: double.infinity,
              color: _show == _Show.offline ? _grey : _green,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Text(
                _show == _Show.offline ? tr('You’re offline · showing saved info') : tr('Back online · pull down to refresh'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
            ),
          );
    return AnimatedSize(duration: const Duration(milliseconds: 200), alignment: Alignment.topCenter, child: strip);
  }
}
