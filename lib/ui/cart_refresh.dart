import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'cart_mascot.dart';

/// Pull down to reload, with the app's own icon instead of a spinning circle: the red badge comes
/// down with the finger, the smiling cart drives through it while loading, then it slides away.
class CartRefresh extends StatefulWidget {
  const CartRefresh({super.key, required this.onRefresh, required this.child});

  final RefreshCallback onRefresh;
  final Widget child;

  @override
  State<CartRefresh> createState() => _CartRefreshState();
}

class _CartRefreshState extends State<CartRefresh> with TickerProviderStateMixin {
  static const _size = 54.0;

  /// How far a finger pulls until the badge is fully down.
  static const _pullLength = 110.0;

  /// 0 = hidden above the page, 1 = down.
  late final _down = AnimationController(vsync: this, duration: const Duration(milliseconds: 260));
  late final _drive = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));

  double _pulled = 0;
  bool _loading = false;

  @override
  void dispose() {
    _down.dispose();
    _drive.dispose();
    super.dispose();
  }

  void _status(RefreshIndicatorStatus? s) {
    if (!mounted) return;
    switch (s) {
      case RefreshIndicatorStatus.snap || RefreshIndicatorStatus.refresh:
        if (_loading) return;
        _loading = true;
        _down.animateTo(1, curve: Curves.easeOutBack);
        if (!MediaQuery.disableAnimationsOf(context)) _drive.repeat();
      case RefreshIndicatorStatus.done || RefreshIndicatorStatus.canceled || null:
        _loading = false;
        _pulled = 0;
        _down.animateTo(0, curve: Curves.easeInCubic).whenComplete(() {
          if (mounted && !_loading) _drive.reset();
        });
      default:
        break;
    }
  }

  /// Follows the finger. iPhone lists move past their top; Android lists report the extra pull.
  bool _scrolled(ScrollNotification n) {
    if (n.depth != 0 || _loading) return false;
    if (n is OverscrollNotification && n.dragDetails != null) {
      _pulled -= n.overscroll;
    } else if (n is ScrollUpdateNotification) {
      final past = n.metrics.minScrollExtent - n.metrics.pixels;
      if (past > 0) {
        if (n.dragDetails == null) return false; // springing back: the status says what is next
        _pulled = past;
      } else {
        // Pushed back up. (Scrolling towards the top of a long page is not a pull.)
        _pulled -= math.max(0, n.scrollDelta ?? 0);
      }
    } else if (n is ScrollEndNotification) {
      return false;
    }
    if (_pulled < 0) _pulled = 0;
    final to = (_pulled / _pullLength).clamp(0.0, 1.0);
    if (to != _down.value) _down.value = to;
    return false;
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough, // the page keeps its full size, so it can be pulled anywhere
    children: [
      NotificationListener<ScrollNotification>(
        onNotification: _scrolled,
        child: RefreshIndicator.noSpinner(
          onRefresh: widget.onRefresh,
          onStatusChange: _status,
          semanticsLabel: MaterialLocalizations.of(context).refreshIndicatorSemanticLabel,
          child: widget.child,
        ),
      ),
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: IgnorePointer(
          child: ClipRect(
            child: SizedBox(
              height: _size + 40,
              child: AnimatedBuilder(
                animation: Listenable.merge([_down, _drive]),
                builder: (context, _) => _down.value == 0
                    ? const SizedBox.shrink()
                    : Align(
                        alignment: Alignment.topCenter,
                        child: Transform.translate(
                          offset: Offset(0, -_size - 10 + (_size + 26) * _down.value),
                          child: CartBadge(size: _size, drive: _drive.isAnimating ? _drive.value : null),
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

/// The app icon as a badge. [drive] 0..1 is one trip of the cart: in from the left, a blink in the
/// middle, out on the right. Null = the cart stands still.
class CartBadge extends StatelessWidget {
  const CartBadge({super.key, required this.size, this.drive});

  final double size;
  final double? drive;

  /// The cart's place: -1 = out on the left, 0 = middle, 1 = out on the right.
  static double place(double t) => t < .35
      ? Curves.easeOutCubic.transform(t / .35) - 1
      : t < .7
      ? 0
      : Curves.easeInCubic.transform(((t - .7) / .3).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final t = drive;
    final blink = t != null && t > .48 && t < .57;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: CartMascot.red,
        borderRadius: BorderRadius.circular(size * .3),
        boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 10, offset: Offset(0, 3))],
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: Transform.translate(
        offset: Offset(t == null ? 0 : place(t) * size, 0),
        child: CartMascot(size: size * .72, eyes: blink ? .1 : 1),
      ),
    );
  }
}
