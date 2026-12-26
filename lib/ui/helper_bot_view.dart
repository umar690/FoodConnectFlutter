import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/app_data.dart';
import '../repositories/selected_city.dart';
import '../utils/food_pictures.dart';
import '../utils/formatters.dart';
import '../utils/helper_bot.dart';
import '../utils/restaurant_pictures.dart';
import 'food_picture.dart';
import 'map_screen.dart';
import 'menu_screen.dart';
import 'news_screen.dart';
import 'orders_screen.dart';
import 'restaurant_registration_screen.dart';
import 'rider_registration_screen.dart';
import 'settings_screen.dart';
import 'shell.dart';
import 'theme.dart';
import 'widgets.dart';

/// The 3D robot: it floats, blinks and, while [talking], moves its mouth.
class BotFace extends StatefulWidget {
  const BotFace({super.key, required this.size, this.talking = false, this.rests = false});

  final double size;
  final bool talking;

  /// Moves for a moment, then stands still for a while: saves battery where it is always on screen.
  final bool rests;

  @override
  State<BotFace> createState() => _BotFaceState();
}

class _BotFaceState extends State<BotFace> with SingleTickerProviderStateMixin {
  late final _life = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600));
  Timer? _rest;

  void _live() {
    if (!widget.rests) {
      _life.repeat();
      return;
    }
    _life.forward(from: 0).whenComplete(() {
      if (mounted) _rest = Timer(const Duration(seconds: 6), _live);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _rest?.cancel();
      _life.reset();
    } else if (!_life.isAnimating && _rest == null) {
      _live();
    }
  }

  @override
  void dispose() {
    _rest?.cancel();
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AnimatedBuilder(
      animation: _life,
      child: FoodPicture('robot', size: widget.size),
      builder: (context, robot) {
        final t = _life.value;
        return Transform.translate(
          offset: Offset(0, sin(t * 2 * pi) * widget.size * .025),
          child: CustomPaint(foregroundPainter: _FacePainter(t, widget.talking), child: robot),
        );
      },
    ),
  );
}

/// The eyes and smile on the robot's screen.
class _FacePainter extends CustomPainter {
  _FacePainter(this.t, this.talking);

  final double t;
  final bool talking;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width, paint = Paint()..color = const Color(0xFF5CE1F2);
    final middle = Offset(s * .5, s * .335);
    // Two quick blinks per round.
    double blink(double at) => 1 - (1 - ((t - at).abs() / .025).clamp(0.0, 1.0));
    final open = max(.12, min(blink(.45), blink(.53)));
    for (final side in const [-1, 1]) {
      final eye = middle + Offset(side * s * .085, -s * .012);
      canvas.drawArc(
        Rect.fromCenter(center: eye + Offset(0, s * .02 * open), width: s * .07, height: s * .085 * open),
        pi,
        pi,
        true,
        paint,
      );
    }
    final mouth = talking ? .5 + .5 * sin(t * 2 * pi * 9).abs() : 1.0;
    canvas.drawArc(
      Rect.fromCenter(center: middle + Offset(0, s * .038), width: s * .06, height: s * .06 * mouth),
      0,
      pi,
      true,
      paint,
    );
  }

  @override
  bool shouldRepaint(_FacePainter old) => old.t != t || old.talking != talking;
}

/// The robot in the corner of the tabs. It says hello once, then waits to be tapped.
class BotButton extends StatefulWidget {
  const BotButton({super.key});

  @override
  State<BotButton> createState() => _BotButtonState();
}

class _BotButtonState extends State<BotButton> with SingleTickerProviderStateMixin {
  /// 0 to .15 the bubble opens, then it stays, and closes at the end.
  late final _hello = AnimationController(vsync: this, duration: const Duration(seconds: 7));
  static bool _said = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_said || MediaQuery.disableAnimationsOf(context)) return;
    _said = true;
    _hello.forward();
  }

  @override
  void dispose() {
    _hello.dispose();
    super.dispose();
  }

  void _open() {
    _hello.value = 1;
    BotChat.open(context);
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      AnimatedBuilder(
        animation: _hello,
        builder: (context, child) {
          final t = _hello.value;
          final shown = t == 0 || t == 1 ? 0.0 : min(t / .06, (1 - t) / .06).clamp(0.0, 1.0);
          if (shown == 0) return const SizedBox.shrink();
          return Transform.scale(
            scale: Curves.easeOutBack.transform(shown),
            alignment: AlignmentDirectional.centerEnd.resolve(Directionality.of(context)),
            child: child,
          );
        },
        child: GestureDetector(
          onTap: _open,
          child: Container(
            margin: const EdgeInsetsDirectional.only(end: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 3))],
            ),
            child: Text(
              tr('Hungry? Ask me!'),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
            ),
          ),
        ),
      ),
      Semantics(
        button: true,
        label: tr('Ask Cart Bot'),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: Color(0x40000000), blurRadius: 12, offset: Offset(0, 4))],
          ),
          child: Material(
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            color: AppColors.primary,
            child: InkWell(
              onTap: _open,
              child: Ink(
                width: 62,
                height: 62,
                decoration: BoxDecoration(gradient: AppGradients.button),
                child: const Center(child: RepaintBoundary(child: BotFace(size: 56, rests: true))),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

class _Line {
  _Line.mine(this.mine) : reply = null;
  _Line.bot(this.reply) : mine = null;

  final String? mine;
  final BotReply? reply;
}

/// The chat window that grows out of the robot's corner.
class BotChat extends StatefulWidget {
  const BotChat._(this.host);

  /// A page under the tabs, for opening other pages after the chat closes.
  final BuildContext host;

  static Future<void> open(BuildContext host) => showGeneralDialog<void>(
    context: host,
    barrierDismissible: true,
    barrierLabel: tr('Close'),
    barrierColor: const Color(0x66000000),
    transitionDuration: const Duration(milliseconds: 320),
    pageBuilder: (_, _, _) => BotChat._(host),
    transitionBuilder: (context, animation, _, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final grow = CurvedAnimation(parent: animation, curve: Curves.easeOutBack, reverseCurve: Curves.easeInCubic);
      return FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween(begin: .2, end: 1.0).animate(grow),
          alignment: AlignmentDirectional.bottomEnd.resolve(Directionality.of(context)),
          child: child,
        ),
      );
    },
  );

  @override
  State<BotChat> createState() => _BotChatState();
}

class _BotChatState extends State<BotChat> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  final _lines = <_Line>[_Line.bot(HelperBot.greeting())];
  bool _thinking = false;
  int _asked = 0;

  @override
  void initState() {
    super.initState();
    if (!AppData.instance.loaded) AppData.instance.reload();
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _ask(String question) async {
    final q = question.trim();
    if (q.isEmpty || _thinking) return;
    _text.clear();
    setState(() {
      _lines.add(_Line.mine(q));
      _thinking = true;
    });
    _toEnd();
    await Future<void>.delayed(const Duration(milliseconds: 550));
    if (!mounted) return;
    final data = AppData.instance;
    final reply = HelperBot.answer(
      q,
      restaurants: data.inCity(SelectedCity.instance.city?.cityId),
      dishes: data.menuItems,
      now: DateTime.now(),
      seed: DateTime.now().minute + ++_asked,
    );
    setState(() {
      _thinking = false;
      _lines.add(_Line.bot(reply));
    });
    _toEnd();
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!_scroll.hasClients) return;
    final end = _scroll.position.maxScrollExtent;
    MediaQuery.disableAnimationsOf(context)
        ? _scroll.jumpTo(end)
        : _scroll.animateTo(end, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
  });

  /// Closes the chat, then opens a page.
  void _leave(void Function(BuildContext host) open) {
    Navigator.pop(context);
    if (widget.host.mounted) open(widget.host);
  }

  (IconData, String, void Function(BuildContext)) _button(BotAction a) => switch (a) {
    BotAction.restaurants => (Icons.restaurant, tr('Restaurants'), (c) => Shell.goTo(c, ShellTab.restaurants)),
    BotAction.deals => (Icons.local_offer_outlined, tr('News & deals'), NewsScreen.open),
    BotAction.orders => (Icons.receipt_long_outlined, tr('My orders'), OrdersScreen.open),
    BotAction.riders => (Icons.delivery_dining, tr('Riders'), (c) => Shell.goTo(c, ShellTab.riders)),
    BotAction.map => (Icons.map_outlined, tr('Map'), (c) => MapScreen.open(c, SelectedCity.instance.city?.cityId)),
    BotAction.registerRestaurant => (Icons.storefront, tr('Register restaurant'), RestaurantRegistrationScreen.open),
    BotAction.registerRider => (Icons.two_wheeler, tr('Register as a rider'), RiderRegistrationScreen.open),
    BotAction.contact => (Icons.help_outline, tr('Settings'), SettingsScreen.open),
  };

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, 12, 12, 12 + max(0, media.viewInsets.bottom - media.padding.bottom)),
        child: Align(
          alignment: AlignmentDirectional.bottomEnd,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 440, maxHeight: min(640, media.size.height * .82)),
            child: Material(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(24),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  _header(),
                  Expanded(child: _talk()),
                  _chips(),
                  _input(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() => Container(
    decoration: BoxDecoration(gradient: AppGradients.button),
    padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 4, 8),
    child: Row(
      children: [
        BotFace(size: 54, talking: _thinking),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('Cart Bot'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white),
              ),
              Text(
                tr('Answers from the menus in the app'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, color: Colors.white),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: tr('Close'),
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close, color: Colors.white),
        ),
      ],
    ),
  );

  Widget _talk() => ListView(
    controller: _scroll,
    padding: const EdgeInsets.symmetric(vertical: 12),
    children: [
      for (final (i, line) in _lines.indexed)
        _Appear(key: ValueKey(i), child: line.mine != null ? _bubble(line.mine!, mine: true) : _reply(line.reply!)),
      if (_thinking) _Appear(key: const ValueKey('dots'), child: _bubble('• • •', mine: false)),
    ],
  );

  Widget _bubble(String text, {required bool mine}) => Align(
    alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
    child: Container(
      constraints: const BoxConstraints(maxWidth: 310),
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: mine ? AppColors.primary : AppColors.surfaceVariant,
        borderRadius: BorderRadiusDirectional.only(
          topStart: const Radius.circular(18),
          topEnd: const Radius.circular(18),
          bottomStart: Radius.circular(mine ? 18 : 4),
          bottomEnd: Radius.circular(mine ? 4 : 18),
        ),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 14.5, height: 1.35, color: mine ? Colors.white : AppColors.textPrimary),
      ),
    ),
  );

  Widget _reply(BotReply r) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _bubble(r.text, mine: false),
      if (r.dishes.isNotEmpty) _cards([for (final d in r.dishes) _dish(d)]),
      if (r.places.isNotEmpty) _cards([for (final p in r.places) _place(p)]),
      if (r.actions.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
          child: Wrap(
            spacing: 8,
            children: [
              for (final (icon, label, open) in r.actions.map(_button))
                ActionChip(
                  avatar: Icon(icon, size: 18, color: AppColors.primary),
                  label: Text(label),
                  onPressed: () => _leave(open),
                ),
            ],
          ),
        ),
    ],
  );

  Widget _cards(List<Widget> cards) => SizedBox(
    height: 178,
    child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(12, 4, 4, 6), children: cards),
  );

  Widget _card({
    required String picture,
    ImageProvider? photo,
    required String title,
    required String sub,
    String? price,
    required VoidCallback onTap,
  }) {
    final art = Center(child: FoodPicture(picture, size: 74));
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: SizedBox(
        width: 132,
        child: Material(
          color: AppColors.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: AppColors.outline),
          ),
          child: InkWell(
            onTap: onTap,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 84,
                    width: double.infinity,
                    color: AppColors.primaryContainer,
                    child: photo == null ? art : Image(image: photo, fit: BoxFit.cover, errorBuilder: (_, _, _) => art),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 5, 8, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: price == null ? 2 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                        ),
                        Text(
                          sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                        if (price != null)
                          Text(
                            price,
                            maxLines: 1,
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.primaryDark),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _dish(MenuItem d) {
    final r = AppData.instance.findRestaurant(d.restaurantId ?? '');
    return _card(
      picture: FoodPictures.forDish(d.itemName, d.category),
      photo: notBlank(d.imageUrl) ? NetworkImage(d.imageUrl!) : null,
      title: d.itemName ?? '',
      sub: r?.restaurantName ?? '',
      price: '${Formatters.pkr(d.price)}${r?.menuIsSample == true ? ' ${tr('(est.)')}' : ''}',
      onTap: () => _leave((c) => MenuScreen.open(c, d.restaurantId!, itemId: d.itemId)),
    );
  }

  Widget _place(Restaurant r) {
    final own = RestaurantPictures.tile(r);
    return _card(
      picture: FoodPictures.forRestaurant(r.category),
      photo: own == null ? null : RestaurantPictures.image(own),
      title: r.restaurantName ?? '',
      sub: r.category ?? r.area ?? '',
      onTap: () => _leave((c) => MenuScreen.open(c, r.restaurantId)),
    );
  }

  Widget _chips() => SizedBox(
    height: 46,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      children: [
        for (final s in HelperBot.suggestions())
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: ActionChip(label: Text(s), onPressed: _thinking ? null : () => _ask(s)),
          ),
      ],
    ),
  );

  Widget _input() => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 8, 10),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            controller: _text,
            textInputAction: TextInputAction.send,
            onSubmitted: _ask,
            maxLength: 200,
            decoration: InputDecoration(
              hintText: tr('Ask for a dish or a price…'),
              counterText: '',
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: BorderSide(color: AppColors.outline),
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        IconButton.filled(
          tooltip: tr('Send'),
          onPressed: () => _ask(_text.text),
          icon: const Icon(Icons.send, size: 20),
        ),
      ],
    ),
  );
}

/// Slides up and fades in once.
class _Appear extends StatelessWidget {
  const _Appear({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: MediaQuery.disableAnimationsOf(context) ? 1 : 0, end: 1),
    duration: const Duration(milliseconds: 260),
    curve: Curves.easeOutCubic,
    child: child,
    builder: (_, t, child) => Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, 14 * (1 - t)), child: child),
    ),
  );
}
