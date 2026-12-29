import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/guide_steps.dart';
import 'app_sounds.dart';
import 'theme.dart';
import 'welcome_popup.dart';

/// Marks a button the guide can point at. Costs nothing while no guide is open.
class GuideTarget extends StatefulWidget {
  const GuideTarget(this.id, {super.key, required this.child});

  final String id;
  final Widget child;

  static final Map<String, List<_GuideTargetState>> _all = {};

  static BuildContext? _find(String id) {
    final list = _all[id];
    return list == null || list.isEmpty ? null : list.last.context;
  }

  /// The list inside the target [id] (long pages are wrapped in one), to look further down it.
  static ScrollPosition? _scrollOf(String id) {
    ScrollPosition? found;
    void look(Element e) {
      if (found != null) return;
      if (e is StatefulElement && e.state is ScrollableState) {
        found = (e.state as ScrollableState).position;
      } else {
        e.visitChildren(look);
      }
    }

    final context = _find(id);
    if (context is Element && context.mounted) context.visitChildren(look);
    return found;
  }

  @override
  State<GuideTarget> createState() => _GuideTargetState();
}

class _GuideTargetState extends State<GuideTarget> {
  @override
  void initState() {
    super.initState();
    GuideTarget._all.putIfAbsent(widget.id, () => []).add(this);
  }

  @override
  void didUpdateWidget(GuideTarget old) {
    super.didUpdateWidget(old);
    if (old.id == widget.id) return;
    GuideTarget._all[old.id]?.remove(this);
    GuideTarget._all.putIfAbsent(widget.id, () => []).add(this);
  }

  @override
  void dispose() {
    GuideTarget._all[widget.id]?.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The Urdu guide: the screen darkens, one real button at a time stays bright with a pointing
/// hand on it, and a card explains it. Tapping that button (or "اگلا") goes on to the next.
class TapGuide {
  TapGuide._();

  static bool _open = false;

  /// The bright spot on the screen right now, for tests.
  @visibleForTesting
  static Rect? light;

  static String _key(GuideRole role) => 'guide_seen_${role.name}';

  /// The first time only. Not in widget tests, and not over something else that is already open:
  /// then it waits for the next time.
  static Future<void> showOnce(
    BuildContext context,
    GuideRole role, {
    void Function(String tab)? goTab,
    bool onRiderProfile = false,
  }) async {
    if (WelcomePopup.inTests || _open) return;
    final p = await SharedPreferences.getInstance();
    if (p.getBool(_key(role)) ?? false) return;
    if (!context.mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    await show(
      context,
      GuideSteps.of(role, onRiderProfile: onRiderProfile),
      goTab: goTab,
      role: role,
    );
  }

  /// Shows [steps]; [goTab] switches the tab under the guide.
  static Future<void> show(
    BuildContext context,
    List<GuideStep> steps, {
    void Function(String tab)? goTab,
    GuideRole? role,
  }) async {
    if (_open || steps.isEmpty) return;
    _open = true;
    try {
      if (role != null) {
        SharedPreferences.getInstance().then((p) => p.setBool(_key(role), true)).ignore();
      }
      await Navigator.of(context, rootNavigator: true).push<void>(
        PageRouteBuilder<void>(
          opaque: false,
          transitionDuration: const Duration(milliseconds: 260),
          reverseTransitionDuration: const Duration(milliseconds: 200),
          pageBuilder: (_, _, _) => _Guide(steps: steps, goTab: goTab),
          transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
        ),
      );
    } finally {
      _open = false;
    }
  }
}

class _Guide extends StatefulWidget {
  const _Guide({required this.steps, this.goTab});

  final List<GuideStep> steps;
  final void Function(String tab)? goTab;

  @override
  State<_Guide> createState() => _GuideState();
}

class _GuideState extends State<_Guide> with TickerProviderStateMixin {
  /// The hand's tapping and the ring around the button.
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));

  /// The light moving from the last button to this one.
  late final _move = AnimationController(vsync: this, duration: const Duration(milliseconds: 380), value: 1);

  int _i = 0;
  Rect? _from;
  Rect? _hole;

  /// Bumped at every step, so a slow search for an old step's button is ignored.
  int _turn = 0;

  GuideStep get _step => widget.steps[_i];
  bool get _first => _i == 0;
  bool get _last => _i == widget.steps.length - 1;
  bool get _still => MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!_still) _pulse.repeat();
      _enter();
    });
  }

  @override
  void dispose() {
    _pulse.dispose();
    _move.dispose();
    super.dispose();
  }

  /// Opens the step's tab and brings its button on screen.
  Future<void> _enter() async {
    final turn = ++_turn;
    final step = _step;
    if (step.tab != null) widget.goTab?.call(step.tab!);
    final id = step.target;
    if (id == null) return;
    // The tab may still be building or loading: look for the button for a moment.
    for (var n = 0; n < 20; n++) {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || turn != _turn) return;
      final target = GuideTarget._find(id);
      // Rows far down (or up) a long page aren't built yet: go through it from the top.
      if (target == null && n >= 2 && step.tab != null) {
        final page = GuideTarget._scrollOf('list_${step.tab}');
        if (page != null && page.hasContentDimensions) {
          final next = n == 2 ? 0.0 : page.pixels + page.viewportDimension * .7;
          page.jumpTo(math.min(next, page.maxScrollExtent));
          continue;
        }
      }
      if (target != null && target.mounted) {
        await Scrollable.ensureVisible(
          target,
          alignment: .3,
          duration: _still ? Duration.zero : const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        );
        if (!mounted || turn != _turn) return;
        setState(() {});
        if (!_still) _move.forward(from: 0);
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
      if (!mounted || turn != _turn) return;
    }
  }

  void _go(int to) {
    if (to < 0) return;
    if (to >= widget.steps.length) {
      AppSounds.success();
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _from = _hole;
      _hole = null;
      _i = to;
      // The light waits on the last button until this one is on the screen.
      if (_from != null && !_still) _move.value = 0;
    });
    _enter();
  }

  void _next() => _go(_i + 1);

  /// Where the step's button is now (it can move while the page under the guide loads).
  Rect? _measure(Size screen) {
    final id = _step.target;
    if (id == null) return null;
    final target = GuideTarget._find(id);
    final box = target != null && target.mounted ? target.findRenderObject() : null;
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final r = (box.localToGlobal(Offset.zero) & box.size).inflate(6).intersect((Offset.zero & screen).deflate(4));
    return r.width < 12 || r.height < 12 ? null : r;
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Material(
      type: MaterialType.transparency,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: AnimatedBuilder(
          animation: Listenable.merge([_pulse, _move]),
          builder: (context, _) => _frame(context, MediaQuery.sizeOf(context)),
        ),
      ),
    ),
  );

  Widget _frame(BuildContext context, Size screen) {
    final target = _measure(screen);
    _hole = TapGuide.light = target;
    final shown = target == null || _from == null || _move.value == 1
        ? target
        : Rect.lerp(_from, target, Curves.easeOutCubic.transform(_move.value));
    final safe = MediaQuery.paddingOf(context);
    // The card goes on the side with more room, the hand between it and the button.
    final below = target != null && screen.height - safe.bottom - target.bottom >= target.top - safe.top;
    const hand = 56.0;
    final top = below ? target.bottom + hand : safe.top + 12;
    final bottom = target != null && !below ? screen.height - target.top + hand : safe.bottom + 12;
    final cramped = target != null && screen.height - top - bottom < 190;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) {
              if (target != null && target.inflate(8).contains(d.globalPosition)) _next();
            },
            child: CustomPaint(painter: _Shade(shown, _pulse.value)),
          ),
        ),
        if (shown != null)
          Positioned(
            left: (shown.center.dx - 22).clamp(4.0, math.max(4.0, screen.width - 48)),
            top: below ? shown.bottom + 2 + _tap * 10 : shown.top - 46 - _tap * 10,
            child: IgnorePointer(child: _Hand(down: !below)),
          ),
        Positioned(
          left: 16,
          right: 16,
          top: cramped ? safe.top + 12 : top,
          bottom: cramped ? safe.bottom + 12 : bottom,
          child: Align(
            alignment: target == null
                ? Alignment.center
                : below
                ? Alignment.topCenter
                : Alignment.bottomCenter,
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: _card(context)),
          ),
        ),
      ],
    );
  }

  /// 0..1..0: the hand moves away from the button and taps it again.
  double get _tap => _still ? 0 : .5 - .5 * math.cos(_pulse.value * 2 * math.pi);

  Widget _card(BuildContext context) {
    final step = _step;
    final sample = step.sample;
    return AnimatedSwitcher(
      duration: _still ? Duration.zero : const Duration(milliseconds: 260),
      switchInCurve: Curves.easeOutCubic,
      // The old card goes at once: two texts over each other can't be read.
      switchOutCurve: const Threshold(1),
      child: Container(
        key: ValueKey(_i),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 10))],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LinearProgressIndicator(
              value: (_i + 1) / widget.steps.length,
              minHeight: 5,
              color: AppColors.primary,
              backgroundColor: AppColors.primaryContainer,
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          ExcludeSemantics(child: Text(step.emoji, style: const TextStyle(fontSize: 28))),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              step.title,
                              style: TextStyle(
                                fontSize: 19,
                                height: 1.5,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${_i + 1} / ${widget.steps.length}',
                            textDirection: TextDirection.ltr,
                            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(step.body, style: TextStyle(fontSize: 16, height: 1.75, color: AppColors.textPrimary)),
                      if (sample != null) _sample(sample),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 14, 12),
              // Under each other when the text is too large for one line.
              child: OverflowBar(
                alignment: MainAxisAlignment.spaceBetween,
                overflowAlignment: OverflowBarAlignment.end,
                overflowSpacing: 4,
                children: [
                  if (_last)
                    const SizedBox.shrink()
                  else
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
                      child: OneLineText(_first ? 'ابھی نہیں' : 'چھوڑ دیں'),
                    ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!_first) TextButton(onPressed: () => _go(_i - 1), child: const OneLineText('پیچھے')),
                      const SizedBox(width: 6),
                      FilledButton(
                        style: gradientButtonStyle(AppGradients.button, minimumSize: const Size(96, 44)),
                        onPressed: _next,
                        child: OneLineText(
                          _first
                              ? 'شروع کریں'
                              : _last
                              ? 'ختم'
                              : 'اگلا',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// "مثال": what the screen looks like with a real order, with the button to try.
  Widget _sample(GuideSample s) => Container(
    margin: const EdgeInsets.only(top: 12, bottom: 6),
    padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
    decoration: BoxDecoration(
      color: AppColors.surfaceVariant,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.outline),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'مثال',
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.textSecondary),
        ),
        for (final line in s.lines)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(line, style: TextStyle(fontSize: 15, height: 1.6, color: AppColors.textPrimary)),
          ),
        if (s.code case final code?)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              textDirection: TextDirection.ltr,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final digit in code.split(''))
                  Container(
                    width: 42,
                    height: 48,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.primaryContainer,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.primary, width: 1.5),
                    ),
                    child: Text(
                      digit,
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.primaryDark),
                    ),
                  ),
              ],
            ),
          ),
        if (s.button case final label?) ...[
          const SizedBox(height: 12),
          FilledButton(
            style: gradientButtonStyle(AppGradients.button, minimumSize: const Size.fromHeight(46)),
            onPressed: _next,
            child: OneLineText(label),
          ),
          SizedBox(
            height: 46,
            child: Align(
              alignment: Alignment.topCenter,
              child: Transform.translate(
                offset: Offset(0, _tap * 8),
                child: const IgnorePointer(child: _Hand()),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

/// The pointing hand (up, or down for the buttons at the bottom of the screen).
class _Hand extends StatelessWidget {
  const _Hand({this.down = false});

  final bool down;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: MediaQuery.withNoTextScaling(
      child: SizedBox(
        width: 44,
        child: Text(down ? '👇' : '👆', textAlign: TextAlign.center, style: const TextStyle(fontSize: 34, height: 1.2)),
      ),
    ),
  );
}

/// The dark layer with the button left bright, and a ring growing out of it.
class _Shade extends CustomPainter {
  _Shade(this.hole, this.pulse);

  final Rect? hole;
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final dark = Paint()..color = const Color(0xC4000000);
    final h = hole;
    if (h == null) {
      canvas.drawRect(Offset.zero & size, dark);
      return;
    }
    final radius = Radius.circular(math.min(18, h.shortestSide / 2));
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRRect(RRect.fromRectAndRadius(h, radius)),
      dark,
    );
    Paint line(double alpha, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = Colors.white.withValues(alpha: alpha);
    canvas.drawRRect(RRect.fromRectAndRadius(h, radius), line(1, 2.5));
    canvas.drawRRect(RRect.fromRectAndRadius(h, radius).inflate(12 * pulse), line(.8 * (1 - pulse), 3));
  }

  @override
  bool shouldRepaint(_Shade old) => old.hole != hole || old.pulse != pulse;
}

/// "Whose guide?": for customers, riders and restaurants. Gives back the choice.
Future<GuideRole?> pickGuide(BuildContext context) => showModalBottomSheet<GuideRole>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (ctx) {
    Widget row(String emoji, String title, String text, GuideRole role) => ListTile(
      leading: Text(emoji, style: const TextStyle(fontSize: 28)),
      title: Text(title, style: const TextStyle(fontSize: 17, height: 1.6, fontWeight: FontWeight.w600)),
      subtitle: Text(text, style: const TextStyle(height: 1.6)),
      onTap: () => Navigator.pop(ctx, role),
    );
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  'کون سی گائیڈ دیکھنی ہے؟',
                  style: TextStyle(fontSize: 19, height: 1.6, fontWeight: FontWeight.bold),
                ),
              ),
              row('🍔', 'گاہک', 'کھانا ڈھونڈنا، آرڈر کرنا اور ڈیلیوری', GuideRole.customer),
              row('🛵', 'رائیڈر', 'رجسٹر ہونا اور ڈیلیوری مکمل کرنا', GuideRole.rider),
              row('🏪', 'ریسٹورنٹ', 'اپنا ریسٹورنٹ ایپ میں لانا', GuideRole.restaurant),
            ],
          ),
        ),
      ),
    );
  },
);
