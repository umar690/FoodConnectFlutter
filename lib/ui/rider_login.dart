import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../repositories/backend.dart';
import '../repositories/registration_repository.dart';
import 'rider_order_popup.dart';
import 'rider_registration_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// A rider profile belongs to the login that made it. With another login on the phone the server
/// refuses the rider's answers and changes: these say so, and how to get going again.
class RiderLogin {
  RiderLogin._();

  static String get title => tr('Your rider profile needs its own login');

  static String get body => tr(
    'It was made with another login on this phone, so orders can’t be answered and nothing can be changed. '
    'Log in with that account again from the Account tab. If you never made an account, register as a rider again.',
  );

  static Widget message(BuildContext context) => StateMessage(
    icon: Icons.manage_accounts_outlined,
    title: title,
    body: body,
    action: tr('Register again'),
    onAction: () => RiderRegistrationScreen.openNew(context),
  );

  /// Before logging in to another account. A guest's rider profile can't be reached again afterwards
  /// (a guest has no password), so the rider decides first. True: go on.
  static Future<bool> okToSwitch(BuildContext context) async {
    if (!Backend.isConfigured || MyRegistrations.instance.riderId == null) return true;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || !user.isAnonymous || RiderOrders.instance.wrongLogin.value) return true;
    return confirm(context);
  }

  @visibleForTesting
  static Future<bool> confirm(BuildContext context) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(tr('This phone has a rider profile')),
          content: Text(
            tr(
              'Logging in to another account disconnects it: you couldn’t answer orders or change it anymore. '
              'To keep it, first tap Sign up in the Account tab and make your own account.',
            ),
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              onPressed: () => Navigator.pop(c, true),
              child: OneLineText(tr('Log in anyway')),
            ),
            FilledButton(onPressed: () => Navigator.pop(c, false), child: OneLineText(tr('Keep my profile'))),
          ],
        ),
      ) ??
      false;
}
