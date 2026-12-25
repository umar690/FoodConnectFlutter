import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../repositories/login_guard.dart';
import 'cart_refresh.dart';
import 'admin_widgets.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'widgets.dart';

/// Administrator: restaurant logins with wrong passwords. Locked ones (five wrong tries) come first,
/// each with its attempts below it and an Unlock button.
class AdminLoginsScreen extends StatefulWidget {
  const AdminLoginsScreen({super.key});

  @override
  State<AdminLoginsScreen> createState() => _AdminLoginsScreenState();
}

class _AdminLoginsScreenState extends State<AdminLoginsScreen> {
  List<LoginLock>? _all;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final all = await LoginGuard.all();
      if (!mounted) return;
      setState(() {
        _all = all;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _unlock(LoginLock l) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(trf('Unlock {name}?', {'name': l.restaurantName ?? l.email})),
        content: Text(
          tr(
            'Call the restaurant first and check it was really them. They can log in again straight away, '
            'and this list of attempts is removed. If they forgot the password, tell them to use “Forgot password?”.',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: OneLineText(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: OneLineText(tr('Unlock'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await runAdminChange(context, () => LoginGuard.unlock(l), done: tr('Login unlocked'), then: _load);
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    return Scaffold(
      appBar: GradientAppBar(title: Text(tr('Wrong password attempts'))),
      body: _error != null && all == null
          ? StateMessage.error(_error!, () {
              setState(() => _error = null);
              _load();
            })
          : all == null
          ? const Skeleton(SkeletonKind.rows)
          : CartRefresh(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  Text(
                    tr(
                      'A restaurant’s login locks itself after 5 wrong passwords. Logging in correctly before that '
                      'clears its attempts.',
                    ),
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                  if (all.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Text(
                        tr('No wrong passwords. All restaurant logins are fine.'),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  for (final l in all) LoginLockCard(lock: l, onUnlock: l.locked ? () => _unlock(l) : null),
                ],
              ),
            ),
    );
  }
}

/// One restaurant login: its state, then every wrong try (when, which app, which login form).
class LoginLockCard extends StatelessWidget {
  const LoginLockCard({super.key, required this.lock, this.onUnlock});

  final LoginLock lock;
  final VoidCallback? onUnlock;

  static String attemptText(BuildContext context, LoginAttempt a) {
    final m = MaterialLocalizations.of(context);
    final at = a.at;
    final when = at == null
        ? tr('Just now')
        : '${m.formatShortMonthDay(at)}, ${m.formatTimeOfDay(TimeOfDay.fromDateTime(at), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context))}';
    final app = a.app == 'iphone' ? tr('iPhone app') : tr('Android app');
    final form = switch (a.form) {
      LoginGuard.formCustomer => tr('customer login page'),
      LoginGuard.formAdmin => tr('administrator login page'),
      _ => tr('restaurant login page'),
    };
    return '$when · $app · $form';
  }

  @override
  Widget build(BuildContext context) {
    final color = lock.locked ? AppColors.danger : AppColors.primary;
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(lock.locked ? Icons.lock_outline : Icons.history, color: color),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        lock.restaurantName ?? lock.email,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      Text(lock.email, style: TextStyle(color: AppColors.textSecondary)),
                      const SizedBox(height: 4),
                      Text(
                        lock.locked
                            ? tr('Locked after 5 wrong passwords')
                            : trn(lock.count, '1 of 5 wrong passwords', '{n} of 5 wrong passwords'),
                        style: TextStyle(color: color, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (lock.attempts.isNotEmpty) ...[
              const Divider(height: 24),
              for (final (i, a) in lock.attempts.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('${i + 1}. ${attemptText(context, a)}', style: const TextStyle(fontSize: 13)),
                ),
            ],
            if (onUnlock != null) ...[
              const SizedBox(height: 12),
              FilledButton(onPressed: onUnlock, child: OneLineText(tr('Unlock'))),
            ],
          ],
        ),
      ),
    );
  }
}
