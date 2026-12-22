import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import 'theme.dart';
import 'widgets.dart';

/// One row of the administrator lists (restaurants, riders, cities, categories): icon, title,
/// subtitle, optional detail line and badge, an optional on/off switch and delete button.
class AdminRowCard extends StatelessWidget {
  const AdminRowCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.detail,
    this.badge,
    this.switchOn,
    this.onToggle,
    this.onTap,
    this.onDelete,
  });

  final String icon;
  final String title;
  final String subtitle;
  final String? detail;
  final String? badge;

  /// null = no switch.
  final bool? switchOn;
  final ValueChanged<bool>? onToggle;
  final VoidCallback? onTap;

  /// Shows a bin button when set.
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 5, 12, 5),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 8, 12),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: AppGradients.soft),
              child: Text(icon, style: TextStyle(fontSize: 20, color: AppColors.primaryDark)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                if (subtitle.isNotEmpty)
                  Text(subtitle, style: TextStyle(color: AppColors.textSecondary)),
                if ((detail ?? '').isNotEmpty)
                  Text(detail!, style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                if ((badge ?? '').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(badge!,
                        style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
              ]),
            ),
            if (switchOn != null)
              Column(mainAxisSize: MainAxisSize.min, children: [
                Switch(value: switchOn!, onChanged: onToggle),
                Text(switchOn! ? tr('On') : tr('Off'),
                    style: TextStyle(
                        fontSize: 12, color: switchOn! ? AppColors.secondary : AppColors.textSecondary)),
              ]),
            if (onDelete != null)
              IconButton(tooltip: trf('Delete {name}', {'name': title}), icon: const Icon(Icons.delete_outline), onPressed: onDelete),
          ]),
        ),
      ),
    );
  }
}

/// One choice in [showAdminActions].
class AdminAction {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool destructive;

  const AdminAction(this.label, this.icon, this.onTap, {this.destructive = false});
}

/// A bottom sheet listing what the administrator can do with one entry.
Future<void> showAdminActions(BuildContext context, String title, List<AdminAction> actions) async {
  final chosen = await showModalBottomSheet<AdminAction>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          for (final a in actions)
            ListTile(
              leading: Icon(a.icon, color: a.destructive ? Theme.of(ctx).colorScheme.error : null),
              title: Text(a.label,
                  style: TextStyle(color: a.destructive ? Theme.of(ctx).colorScheme.error : null)),
              onTap: () => Navigator.pop(ctx, a),
            ),
        ]),
      ),
    ),
  );
  chosen?.onTap();
}

/// Asks before a permanent deletion. True when confirmed.
Future<bool> confirmDelete(BuildContext context, String title, String body) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: OneLineText(tr('Cancel'))),
          FilledButton(
            style: plainButtonStyle(Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: OneLineText(tr('Delete')),
          ),
        ],
      ),
    ) ==
    true;

/// Runs one administrator write: a toast either way, then [then] (usually a reload).
Future<void> runAdminChange(BuildContext context, Future<void> Function() change,
    {String? done, VoidCallback? then}) async {
  try {
    await change();
    if (context.mounted) toast(context, done ?? tr('Done'));
  } catch (e) {
    if (context.mounted) toast(context, trf('Couldn’t do that: {error}', {'error': e}));
  }
  then?.call();
}
