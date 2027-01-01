import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_language.dart';
import '../repositories/app_update.dart';
import 'theme.dart';
import 'welcome_popup.dart';
import 'widgets.dart';

/// "New version available", once a day until the phone has it.
class UpdateMessage {
  UpdateMessage._();

  /// Looks for a newer version and shows the message when there is one.
  static Future<void> check(BuildContext context) async {
    if (WelcomePopup.inTests) return;
    final r = await AppUpdate.available();
    if (r == null || !await AppUpdate.shouldShow(r, DateTime.now()) || !context.mounted) return;
    await show(context, r);
  }

  static Future<void> show(BuildContext context, AppRelease r) => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Text('✨', textAlign: TextAlign.center, style: TextStyle(fontSize: 40)),
      title: Text(tr('New version available'), textAlign: TextAlign.center),
      content: Text(
        trf('City Food Cart {version} is ready. You have {current}. Update to get the newest features and fixes.', {
          'version': r.version,
          'current': AppUpdate.current,
        }),
        textAlign: TextAlign.center,
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('Later'))),
        FilledButton(
          onPressed: () {
            Navigator.pop(ctx);
            open(context, r);
          },
          child: OneLineText(tr('Update')),
        ),
      ],
    ),
  );

  static Future<void> open(BuildContext context, AppRelease r) async {
    var ok = false;
    try {
      ok = await launchUrl(Uri.parse(r.link), mode: LaunchMode.externalApplication);
    } catch (_) {
      // said below
    }
    if (!ok && context.mounted) toast(context, trf('Couldn’t open {what}', {'what': r.link}));
  }
}
