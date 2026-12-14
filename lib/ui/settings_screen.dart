import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_language.dart';
import '../notifications/app_notifications.dart';
import '../repositories/order_cart.dart';
import '../repositories/selected_city.dart';
import '../repositories/user_location.dart';
import 'form_widgets.dart';
import 'location_check.dart';
import 'theme.dart';
import 'widgets.dart';

/// Settings: light or dark mode and the color theme (saved on this phone), the user's city,
/// About, privacy policy, contact and the app version.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  /// Shown in Settings and under More; keep in step with `version:` in pubspec.yaml.
  static const version = '1.0.0';

  static const privacyUrl = 'https://umar690.github.io/foodconnect-legal/';
  static const supportEmail = 'cityfoodcart@gmail.com';
  static const supportSubject = 'City Food Cart support';

  static Future<void> open(BuildContext context) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));

  /// What the app does and doesn't do.
  static Future<void> showAbout(BuildContext context) => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('City Food Cart'),
          content: const SingleChildScrollView(
            child: Text('City Food Cart is a restaurant directory and delivery contact platform.\n\n'
                'Discover restaurants → view menus → add dishes to your cart → send the order to the '
                'restaurant on WhatsApp, or call them.\n\n'
                'The app itself does not take orders, payments or bookings: the restaurant confirms your '
                'order, price and delivery. Prices and availability are provided by restaurants; please '
                'confirm with the restaurant before ordering.'),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
        ),
      );

  /// The `mailto:` link for Contact us, with the subject filled in.
  static Uri get supportMail => Uri(
        scheme: 'mailto',
        path: supportEmail,
        query: 'subject=${Uri.encodeComponent(supportSubject)}',
      );

  /// Opens [uri] in another app; shows [fallback] (the address) when nothing can open it.
  static Future<void> _launch(BuildContext context, Uri uri, String fallback) async {
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!opened && context.mounted) toast(context, fallback);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ThemeSettings.instance;
    return Scaffold(
      appBar: GradientAppBar(title: const Text('Settings')),
      body: ListenableBuilder(
        listenable: Listenable.merge([settings, AppLanguage.instance, SelectedCity.instance, UserLocation.instance]),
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
          FormSection(tr('Language')),
          _SettingRow(
            icon: Icons.translate,
            title: tr('Language'),
            subtitle: _languageName(AppLanguage.instance.code),
            onTap: () => _pickLanguage(context),
          ),
          const FormSection('Color theme'),
          for (final p in AppPalette.all)
            _PaletteTile(p, selected: p == settings.palette, onTap: () => settings.setPalette(p)),
          const FormSection('Location'),
          _SettingRow(
            icon: Icons.location_on_outlined,
            title: 'Your city',
            subtitle: UserLocation.instance.checking
                ? 'Checking your location…'
                : '${SelectedCity.instance.city?.cityName ?? 'All Cities'} · tap to check your location again',
            onTap: UserLocation.instance.checking ? null : () => checkUserCity(context),
          ),
          const FormSection('Notifications'),
          const _NotificationSwitches(),
          const FormSection('Carts'),
          ListenableBuilder(
            listenable: OrderCarts.instance,
            builder: (context, _) {
              final n = OrderCarts.instance.totalCount;
              return _SettingRow(
                icon: Icons.remove_shopping_cart_outlined,
                title: 'Clear all carts',
                subtitle: n == 0 ? 'Your carts are empty' : (n == 1 ? '1 item in your carts' : '$n items in your carts'),
                onTap: n == 0 ? null : () => _confirmClearCarts(context),
              );
            },
          ),
          const FormSection('About'),
          _SettingRow(
            icon: Icons.info_outline,
            title: 'About City Food Cart',
            subtitle: 'How the app works',
            onTap: () => showAbout(context),
          ),
          _SettingRow(
            icon: Icons.privacy_tip_outlined,
            title: 'Privacy policy',
            subtitle: 'How the app handles your information',
            onTap: () => _launch(context, Uri.parse(privacyUrl), privacyUrl),
          ),
          _SettingRow(
            icon: Icons.mail_outline,
            title: 'Contact us',
            subtitle: '$supportEmail · questions or account deletion',
            onTap: () => _launch(context, supportMail, supportEmail),
          ),
          const _SettingRow(icon: Icons.settings_outlined, title: 'App version', subtitle: version),
        ]),
      ),
    );
  }
}

Future<void> _confirmClearCarts(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      content: const Text('Remove every dish from all your carts?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Clear')),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  OrderCarts.instance.clearAll();
  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Carts cleared')));
}

/// News, rider approval and order reminder on or off (saved on this phone).
class _NotificationSwitches extends StatefulWidget {
  const _NotificationSwitches();

  @override
  State<_NotificationSwitches> createState() => _NotificationSwitchesState();
}

class _NotificationSwitchesState extends State<_NotificationSwitches> {
  final _n = AppNotifications.instance;

  @override
  void initState() {
    super.initState();
    _n.load();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _n,
        builder: (context, _) => Column(children: [
          for (final (type, icon, title, what) in const [
            (AppNotifications.typeNews, Icons.newspaper, 'News and deals', 'new posts for your city'),
            (AppNotifications.typeRider, Icons.delivery_dining_outlined, 'Rider approval',
                'when your rider profile is approved'),
            (AppNotifications.typeOrder, Icons.receipt_long_outlined, 'Order reminder',
                '30 minutes after sending an order'),
          ])
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: SwitchListTile(
                secondary: GradientIconCircle(icon),
                title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${_n.isEnabled(type) ? 'On' : 'Off'} · $what'),
                value: _n.isEnabled(type),
                onChanged: (on) => _n.setEnabled(type, on),
              ),
            ),
        ]),
      );
}

String _languageName(String code) => switch (code) {
      'en' => 'English',
      'ur' => 'اردو',
      _ => tr('Phone’s language'),
    };

/// Phone's language, English or Urdu; the whole app switches at once (Urdu right to left).
Future<void> _pickLanguage(BuildContext context) async {
  final current = AppLanguage.instance.code;
  final picked = await showDialog<String>(
    context: context,
    builder: (c) => SimpleDialog(
      title: Text(tr('Language')),
      children: [
        for (final code in const ['', 'en', 'ur'])
          ListTile(
            leading: Icon(code == current ? Icons.radio_button_checked : Icons.radio_button_off),
            title: Text(_languageName(code)),
            onTap: () => Navigator.pop(c, code),
          ),
      ],
    ),
  );
  if (picked != null) await AppLanguage.instance.set(picked);
}

/// One settings row; without [onTap] it is plain text (no arrow).
class _SettingRow extends StatelessWidget {
  const _SettingRow({required this.icon, required this.title, required this.subtitle, this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: ListTile(
          leading: GradientIconCircle(icon),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(subtitle),
          trailing: onTap == null ? null : const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      );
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
