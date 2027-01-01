import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_language.dart';
import '../notifications/app_notifications.dart';
import '../repositories/admin_repository.dart';
import '../repositories/app_update.dart';
import '../repositories/order_cart.dart';
import '../repositories/selected_city.dart';
import '../repositories/user_location.dart';
import 'form_widgets.dart';
import 'location_check.dart';
import 'theme.dart';
import 'update_message.dart';
import 'widgets.dart';

/// Settings: light or dark mode and the color theme (saved on this phone), the user's city,
/// About, privacy policy, contact and the app version.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  /// Shown in Settings and under More.
  static const version = AppUpdate.current;

  static const privacyUrl = 'https://umar690.github.io/foodconnect-legal/';

  static void openPrivacy(BuildContext context) => _launch(context, Uri.parse(privacyUrl), privacyUrl);
  static const supportEmail = 'cityfoodcart@gmail.com';
  static const supportSubject = 'City Food Cart support';

  static Future<void> open(BuildContext context) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));

  /// What the app does and doesn't do.
  static Future<void> showAbout(BuildContext context) => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('City Food Cart'),
      content: SingleChildScrollView(
        child: Text(
          tr(
            'City Food Cart is a restaurant directory and delivery contact platform.\n\n'
            'Discover restaurants → view menus → add dishes to your cart → send the order to the '
            'restaurant on WhatsApp, or call them.\n\n'
            'The app itself does not take orders, payments or bookings: the restaurant confirms your '
            'order, price and delivery. Prices and availability are provided by restaurants; please '
            'confirm with the restaurant before ordering.',
          ),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('OK')))],
    ),
  );

  /// The `mailto:` link for Contact us, with the subject filled in.
  static Uri get supportMail =>
      Uri(scheme: 'mailto', path: supportEmail, query: 'subject=${Uri.encodeComponent(supportSubject)}');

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
      appBar: GradientAppBar(title: Text(tr('Settings'))),
      body: ListenableBuilder(
        listenable: Listenable.merge([settings, AppLanguage.instance, SelectedCity.instance, UserLocation.instance]),
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            FormSection(tr('Appearance')),
            SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: ThemeMode.system,
                  icon: const Icon(Icons.brightness_auto_outlined),
                  label: Text(tr('System')),
                ),
                ButtonSegment(
                  value: ThemeMode.light,
                  icon: const Icon(Icons.light_mode_outlined),
                  label: Text(tr('Light')),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  icon: const Icon(Icons.dark_mode_outlined),
                  label: Text(tr('Dark')),
                ),
              ],
              selected: {settings.mode},
              onSelectionChanged: (s) => settings.setMode(s.first),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                settings.mode == ThemeMode.system
                    ? tr('Follows your phone’s dark mode setting.')
                    : settings.mode == ThemeMode.dark
                    ? tr('Dark colors, easier on the eyes at night.')
                    : tr('Light colors all the time.'),
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
            FormSection(tr('Language')),
            _SettingRow(
              icon: Icons.translate,
              title: tr('Language'),
              subtitle: _languageName(AppLanguage.instance.code),
              onTap: () => _pickLanguage(context),
            ),
            FormSection(tr('Color theme')),
            for (final p in AppPalette.all)
              _PaletteTile(p, selected: p == settings.palette, onTap: () => settings.setPalette(p)),
            FormSection(tr('Location')),
            _SettingRow(
              icon: Icons.location_on_outlined,
              title: tr('Your city'),
              subtitle: UserLocation.instance.checking
                  ? tr('Checking your location…')
                  : trf('{city} · tap to check your location again', {
                      'city': SelectedCity.instance.city?.cityName ?? tr('All Cities'),
                    }),
              onTap: UserLocation.instance.checking ? null : () => checkUserCity(context),
            ),
            FormSection(tr('Notifications')),
            const _NotificationSwitches(),
            FormSection(tr('Carts')),
            ListenableBuilder(
              listenable: OrderCarts.instance,
              builder: (context, _) {
                final n = OrderCarts.instance.totalCount;
                return _SettingRow(
                  icon: Icons.remove_shopping_cart_outlined,
                  title: tr('Clear all carts'),
                  subtitle: n == 0
                      ? tr('Your carts are empty')
                      : trn(n, '1 item in your carts', '{n} items in your carts'),
                  onTap: n == 0 ? null : () => _confirmClearCarts(context),
                );
              },
            ),
            FormSection(tr('About')),
            _SettingRow(
              icon: Icons.info_outline,
              title: tr('About City Food Cart'),
              subtitle: tr('How the app works'),
              onTap: () => showAbout(context),
            ),
            _SettingRow(
              icon: Icons.privacy_tip_outlined,
              title: tr('Privacy policy'),
              subtitle: tr('How the app handles your information'),
              onTap: () => _launch(context, Uri.parse(privacyUrl), privacyUrl),
            ),
            _SettingRow(
              icon: Icons.mail_outline,
              title: tr('Contact us'),
              subtitle: trf('{email} · questions or account deletion', {'email': supportEmail}),
              onTap: () => _launch(context, supportMail, supportEmail),
            ),
            const _VersionRow(),
          ],
        ),
      ),
    );
  }
}

Future<void> _confirmClearCarts(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      content: Text(tr('Remove every dish from all your carts?')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: OneLineText(tr('Cancel'))),
        TextButton(onPressed: () => Navigator.pop(c, true), child: OneLineText(tr('Clear'))),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  OrderCarts.instance.clearAll();
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Carts cleared'))));
}

/// News, rider approval and order reminder on or off (saved on this phone).
class _NotificationSwitches extends StatefulWidget {
  const _NotificationSwitches();

  @override
  State<_NotificationSwitches> createState() => _NotificationSwitchesState();
}

class _NotificationSwitchesState extends State<_NotificationSwitches> {
  final _n = AppNotifications.instance;

  /// Only administrators see the admin alerts switch.
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    _n.load();
    _checkAdmin();
  }

  Future<void> _checkAdmin() async {
    try {
      final admin = await AdminRepository.instance.isCurrentAdmin();
      if (mounted && admin) setState(() => _isAdmin = true);
    } catch (_) {
      // not shown
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _n,
    builder: (context, _) => Column(
      children: [
        for (final (type, icon, title, what) in [
          (AppNotifications.typeNews, Icons.newspaper, tr('News and deals'), tr('new posts for your city')),
          (
            AppNotifications.typeRider,
            Icons.delivery_dining_outlined,
            tr('Rider alerts'),
            tr('deliveries for you, and when your profile is approved'),
          ),
          (
            AppNotifications.typeOrder,
            Icons.receipt_long_outlined,
            tr('Order reminder'),
            tr('30 minutes after sending an order'),
          ),
          if (_isAdmin)
            (
              AppNotifications.typeAdmin,
              Icons.notifications_none,
              tr('Admin alerts'),
              tr('new riders, restaurants, owner deals and reports'),
            ),
        ])
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: SwitchListTile(
              secondary: GradientIconCircle(icon),
              title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                _n.isEnabled(type) ? trf('On · {what}', {'what': what}) : trf('Off · {what}', {'what': what}),
              ),
              value: _n.isEnabled(type),
              onChanged: (on) => _n.setEnabled(type, on),
            ),
          ),
      ],
    ),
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

/// The app's version; when there is a newer one, tapping it opens the download.
class _VersionRow extends StatefulWidget {
  const _VersionRow();

  @override
  State<_VersionRow> createState() => _VersionRowState();
}

class _VersionRowState extends State<_VersionRow> {
  AppRelease? _newer;

  @override
  void initState() {
    super.initState();
    AppUpdate.available().then((r) {
      if (mounted && r != null) setState(() => _newer = r);
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = _newer;
    return _SettingRow(
      icon: Icons.settings_outlined,
      title: tr('App version'),
      subtitle: r == null
          ? AppUpdate.current
          : '${AppUpdate.current} · ${trf('Version {version} is ready. Tap to update.', {'version': r.version})}',
      onTap: r == null ? null : () => UpdateMessage.open(context, r),
    );
  }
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
      margin: const EdgeInsetsDirectional.only(start: 6),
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
        label: trf('{name} color theme', {'name': tr(palette.name)}),
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 76,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: palette.header,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    tr(palette.name),
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                dot(palette.button),
                dot(palette.rider),
                dot(palette.soft),
                const SizedBox(width: 12),
                Icon(selected ? Icons.check_circle : Icons.circle_outlined, color: Colors.white, size: 28),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
