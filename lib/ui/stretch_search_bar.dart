import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import 'theme.dart';

/// A search pill with [beside] next to it. Tapping it stretches it over the whole row while
/// [beside] slides away; the X (or Back) clears the text and shrinks it again.
class StretchSearchBar extends StatefulWidget {
  const StretchSearchBar({super.key, required this.query, required this.hint, required this.beside});

  final TextEditingController query;
  final String hint;
  final Widget beside;

  static final _openBars = <Object>{};

  /// Whether a search bar is stretched open somewhere.
  static bool get anyOpen => _openBars.isNotEmpty;

  @override
  State<StretchSearchBar> createState() => _StretchSearchBarState();
}

class _StretchSearchBarState extends State<StretchSearchBar> with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  late final _stretch = CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);

  /// The magnifier grows and settles when the bar opens.
  late final _iconPop = TweenSequence([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.35), weight: 45),
    TweenSequenceItem(tween: Tween(begin: 1.35, end: 1.0), weight: 55),
  ]).animate(_anim);
  final _focus = FocusNode();
  bool _open = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_sync);
    widget.query.addListener(_sync);
  }

  @override
  void dispose() {
    StretchSearchBar._openBars.remove(this);
    widget.query.removeListener(_sync);
    _focus.dispose();
    _stretch.dispose();
    _anim.dispose();
    super.dispose();
  }

  /// Open while typing or while there is text to search for.
  void _sync() {
    final open = _focus.hasFocus || widget.query.text.isNotEmpty;
    if (open == _open) return;
    setState(() => _open = open);
    open ? StretchSearchBar._openBars.add(this) : StretchSearchBar._openBars.remove(this);
    if (MediaQuery.disableAnimationsOf(context)) {
      _anim.value = open ? 1 : 0;
    } else {
      open ? _anim.forward() : _anim.reverse();
    }
  }

  void _close() {
    widget.query.clear();
    _focus.unfocus();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_open,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _close();
    },
    child: AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        final t = _stretch.value;
        return Row(
          children: [
            Expanded(child: _bar(t)),
            ClipRect(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: 1 - t,
                child: IgnorePointer(
                  ignoring: _open,
                  child: ExcludeSemantics(
                    excluding: _open,
                    child: Opacity(
                      opacity: 1 - t,
                      child: Padding(padding: const EdgeInsetsDirectional.only(start: 8), child: widget.beside),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );

  Widget _bar(double t) => Container(
    height: 46 + 4 * t,
    decoration: BoxDecoration(
      color: Color.lerp(AppColors.surfaceVariant, AppColors.surface, t),
      borderRadius: BorderRadius.circular(25),
      border: Border.all(color: Color.lerp(AppColors.outline, AppColors.primary, t)!, width: 1 + .6 * t),
      boxShadow: [
        BoxShadow(
          color: AppColors.primary.withValues(alpha: .22 * t),
          blurRadius: 14 * t,
          offset: Offset(0, 3 * t),
        ),
      ],
    ),
    child: Row(
      children: [
        const SizedBox(width: 14),
        Transform.scale(
          scale: _anim.status == AnimationStatus.reverse ? 1 : _iconPop.value,
          child: Icon(Icons.search, size: 22, color: Color.lerp(AppColors.textSecondary, AppColors.primary, t)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: TextField(
              controller: widget.query,
              focusNode: _focus,
              textInputAction: TextInputAction.search,
              onTapOutside: (_) => _focus.unfocus(),
              style: TextStyle(fontSize: 15, color: AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: widget.hint,
                hintMaxLines: 1,
                hintStyle: TextStyle(fontSize: 15, color: AppColors.textSecondary, overflow: TextOverflow.ellipsis),
                filled: false,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
          ),
        ),
        if (_open)
          Transform.rotate(
            angle: (1 - t) * 1.6,
            child: Opacity(
              opacity: t,
              child: IconButton(
                tooltip: tr('Clear search'),
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.close, size: 20),
                onPressed: _close,
              ),
            ),
          )
        else
          const SizedBox(width: 14),
      ],
    ),
  );
}

/// Gives its child a quick bounce each time [value] changes.
class PopOnChange extends StatefulWidget {
  const PopOnChange({super.key, required this.value, required this.child});

  final Object? value;
  final Widget child;

  @override
  State<PopOnChange> createState() => _PopOnChangeState();
}

class _PopOnChangeState extends State<PopOnChange> with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 420), value: 1);
  late final _scale = Tween(begin: .86, end: 1.0).animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutBack));

  @override
  void didUpdateWidget(PopOnChange old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value && !MediaQuery.disableAnimationsOf(context)) _anim.forward(from: 0);
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(scale: _scale, child: widget.child);
}
