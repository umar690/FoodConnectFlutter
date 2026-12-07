import 'package:material_ui/material_ui.dart';

import 'form_widgets.dart';
import 'theme.dart';

/// Appearance settings: light or dark mode and the color theme. Saved on this phone.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));

  @override
  Widget build(BuildContext context) {
    final settings = ThemeSettings.instance;
    return Scaffold(
      appBar: GradientAppBar(title: const Text('Settings')),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
          const FormSection('Appearance'),
          SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.brightness_auto_outlined), label: Text('System')),
              ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_outlined), label: Text('Light')),
              ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_outlined), label: Text('Dark')),
            ],
            selected: {settings.mode},
            onSelectionChanged: (s) => settings.setMode(s.first),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
                settings.mode == ThemeMode.system
                    ? 'Follows your phone’s dark mode setting.'
                    : settings.mode == ThemeMode.dark
                        ? 'Dark colors, easier on the eyes at night.'
                        : 'Light colors all the time.',
                style: TextStyle(color: AppColors.textSecondary)),
          ),
          const FormSection('Color theme'),
          for (final p in AppPalette.all)
            _PaletteTile(p, selected: p == settings.palette, onTap: () => settings.setPalette(p)),
        ]),
      ),
    );
  }
}

/// One color theme: a strip of its gradients with its name, ticked when chosen.
class _PaletteTile extends StatelessWidget {
  const _PaletteTile(this.palette, {required this.selected, required this.onTap});

  final AppPalette palette;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Widget dot(List<Color> colors) => Container(
          width: 22,
          height: 22,
          margin: const EdgeInsets.only(left: 6),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(colors: colors),
            border: Border.all(color: Colors.white, width: 2),
          ),
        );
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: selected ? AppColors.primary : Colors.transparent, width: 2.5),
      ),
      child: Semantics(
        selected: selected,
        button: true,
        label: '${palette.name} color theme',
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 76,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topLeft, end: Alignment.bottomRight, colors: palette.header),
            ),
            child: Row(children: [
              Expanded(
                child: Text(palette.name,
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              ),
              dot(palette.button),
              dot(palette.rider),
              dot(palette.soft),
              const SizedBox(width: 12),
              Icon(selected ? Icons.check_circle : Icons.circle_outlined, color: Colors.white, size: 28),
            ]),
          ),
        ),
      ),
    );
  }
}
