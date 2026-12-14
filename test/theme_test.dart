import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/ui/settings_screen.dart';
import 'package:foodconnect_pakistan/ui/theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  tearDown(() => AppColors.use(AppPalette.saffron));

  testWidgets('settings has the city, About, privacy policy, contact and version rows', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 6000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: const SettingsScreen()));
    for (final title in ['Your city', 'About City Food Cart', 'Privacy policy', 'Contact us', 'App version']) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    expect(find.text(SettingsScreen.version), findsOneWidget);
    expect(SettingsScreen.supportMail.toString(), 'mailto:cityfoodcart@gmail.com?subject=City%20Food%20Cart%20support');

    await tester.tap(find.text('About City Food Cart'));
    await tester.pumpAndSettle();
    expect(find.textContaining('City Food Cart is a restaurant directory'), findsOneWidget);
  });

  test('every theme has a light and a dark version with readable text', () {
    for (final p in AppPalette.all) {
      AppColors.use(p);
      expect(buildTheme().brightness, Brightness.light, reason: p.name);
      expect(AppColors.textPrimary.computeLuminance(), lessThan(.1), reason: p.name);
      expect(AppColors.primary, p.primary);

      AppColors.use(p, dark: true);
      expect(buildTheme().brightness, Brightness.dark, reason: p.name);
      expect(AppColors.background.computeLuminance(), lessThan(.02), reason: p.name);
      expect(AppColors.textPrimary.computeLuminance(), greaterThan(.7), reason: p.name);
      // Accent text on the tinted boxes stays readable at night.
      expect(AppColors.primaryDark.computeLuminance(), greaterThan(AppColors.primaryContainer.computeLuminance()),
          reason: p.name);
    }
  });

  test('theme ids are unique and unknown ids fall back to the first theme', () {
    expect(AppPalette.all.map((p) => p.id).toSet().length, AppPalette.all.length);
    expect(AppPalette.byId('berry'), AppPalette.berry);
    expect(AppPalette.byId('gone'), AppPalette.saffron);
    expect(AppPalette.byId(null), AppPalette.saffron);
  });

  test('dark mode: system follows the phone', () {
    final s = ThemeSettings.instance..mode = ThemeMode.system;
    expect(s.isDark(Brightness.dark), isTrue);
    expect(s.isDark(Brightness.light), isFalse);
    s.mode = ThemeMode.dark;
    expect(s.isDark(Brightness.light), isTrue);
    s.mode = ThemeMode.light;
    expect(s.isDark(Brightness.dark), isFalse);
  });

  testWidgets('settings screen saves the chosen mode and theme', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final s = ThemeSettings.instance
      ..mode = ThemeMode.system
      ..palette = AppPalette.saffron;
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: const SettingsScreen()));
    for (final p in AppPalette.all) {
      expect(find.text(p.name), findsOneWidget);
    }

    await tester.tap(find.text('Dark'));
    await tester.pump();
    expect(s.mode, ThemeMode.dark);

    await tester.tap(find.text('Berry Pink'));
    await tester.pumpAndSettle();
    expect(s.palette, AppPalette.berry);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('theme_mode'), 'dark');
    expect(prefs.getString('theme_palette'), 'berry');

    // Loading again restores both.
    s
      ..mode = ThemeMode.system
      ..palette = AppPalette.saffron;
    await s.load();
    expect(s.mode, ThemeMode.dark);
    expect(s.palette, AppPalette.berry);
  });
}
