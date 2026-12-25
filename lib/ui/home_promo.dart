import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import 'theme.dart';

/// One banner of the slider on Home.
class PromoSlide {
  const PromoSlide({required this.title, required this.action, required this.picture, required this.onTap});

  final String title;
  final String action;
  final Widget picture;
  final VoidCallback onTap;
}

/// Home's sliding banners: a bold headline with a picture, dots, and a pause button. Slides by
/// itself every few seconds, unless paused or animations are turned off on the phone.
class PromoSlider extends StatefulWidget {
  const PromoSlider(this.slides, {super.key});

  final List<PromoSlide> slides;

  static const height = 150.0;

  @override
  State<PromoSlider> createState() => _PromoSliderState();
}

class _PromoSliderState extends State<PromoSlider> {
  final _pages = PageController();
  Timer? _timer;
  int _page = 0;
  bool _paused = false;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  /// Starts the wait again, so a slide the user just swiped to stays its full time.
  void _restart() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _next());
  }

  void _next() {
    if (!mounted || _paused || widget.slides.length < 2 || !_pages.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context) || ModalRoute.of(context)?.isCurrent == false) return;
    _pages.animateToPage(
      (_page + 1) % widget.slides.length,
      duration: const Duration(milliseconds: 550),
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  void didUpdateWidget(PromoSlider old) {
    super.didUpdateWidget(old);
    if (_page >= widget.slides.length) {
      _page = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pages.hasClients) _pages.jumpToPage(0);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Column(
      children: [
        SizedBox(
          height: PromoSlider.height,
          child: PageView(
            controller: _pages,
            onPageChanged: (i) {
              setState(() => _page = i);
              _restart();
            },
            children: [for (final s in widget.slides) _slide(s)],
          ),
        ),
        SizedBox(
          height: 36,
          width: double.infinity,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (widget.slides.length > 1)
                ExcludeSemantics(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < widget.slides.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _page ? 18 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: AppColors.textPrimary.withValues(alpha: i == _page ? .85 : .25),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                    ],
                  ),
                ),
              if (widget.slides.length > 1 && !still)
                PositionedDirectional(
                  end: 8,
                  child: IconButton(
                    tooltip: _paused ? tr('Play') : tr('Pause'),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() => _paused = !_paused),
                    icon: CustomPaint(
                      size: const Size.square(14),
                      painter: _PausePainter(_paused, AppColors.textPrimary),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _slide(PromoSlide s) => Semantics(
    button: true,
    child: InkWell(
      onTap: s.onTap,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 12, 4),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        s.title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 21,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Flexible(
                          child: OneLineText(
                            s.action,
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const RoundChevron(size: 26, dark: true),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(width: 132, height: 132, child: Center(child: s.picture)),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Two bars (pause) or a triangle (play), drawn because neither icon is in the installed app.
class _PausePainter extends CustomPainter {
  const _PausePainter(this.play, this.color);

  final bool play;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color;
    final w = size.width, h = size.height;
    if (play) {
      canvas.drawPath(Path()..addPolygon([Offset(w * .2, 0), Offset(w, h / 2), Offset(w * .2, h)], true), p);
    } else {
      for (final x in [w * .12, w * .6]) {
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, 0, w * .28, h), const Radius.circular(1.5)), p);
      }
    }
  }

  @override
  bool shouldRepaint(_PausePainter old) => old.play != play || old.color != color;
}

/// An arrow in a circle: "see all" beside a section title, and "go" on a banner.
class RoundChevron extends StatelessWidget {
  const RoundChevron({super.key, this.size = 34, this.dark = false});

  final double size;

  /// Filled with the text color (on banners) instead of a light circle.
  final bool dark;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(shape: BoxShape.circle, color: dark ? AppColors.textPrimary : AppColors.surfaceVariant),
    child: Icon(Icons.chevron_right, size: size * .72, color: dark ? AppColors.surface : AppColors.textPrimary),
  );
}

/// A tall colored card with a headline at the top and a picture at the bottom.
class TallCard extends StatelessWidget {
  const TallCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.picture,
    required this.index,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final Widget picture;

  /// Position in the row; picks the color.
  final int index;
  final VoidCallback onTap;

  static const width = 136.0;
  static const height = 190.0;

  static const _colors = [
    Color(0xFFD81B4A),
    Color(0xFFF08A00),
    Color(0xFF0E8C7F),
    Color(0xFF6A3FC4),
    Color(0xFF1E6FD9),
  ];

  @override
  Widget build(BuildContext context) {
    final c = _colors[index % _colors.length];
    return Container(
      width: width,
      margin: const EdgeInsets.symmetric(horizontal: 5),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.lerp(c, Colors.black, AppColors.isDark ? .25 : .08)!,
                Color.lerp(c, Colors.white, AppColors.isDark ? .04 : .22)!,
              ],
            ),
          ),
          child: InkWell(
            onTap: onTap,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            height: 1.2,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, height: 1.25, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                  Expanded(child: picture),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
