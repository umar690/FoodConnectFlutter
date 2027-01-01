import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../repositories/app_update.dart';
import 'form_widgets.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'widgets.dart';

/// Administrator: the newest version of each app and where to get it. Phones with an older one then
/// see "New version available".
class AdminVersionScreen extends StatefulWidget {
  const AdminVersionScreen({super.key, this.load = AppUpdate.load, this.save = AppUpdate.save});

  /// Replaced in tests.
  final Future<(AppRelease, AppRelease)> Function() load;
  final Future<void> Function(AppRelease android, AppRelease iphone) save;

  @override
  State<AdminVersionScreen> createState() => _AdminVersionScreenState();
}

class _AdminVersionScreenState extends State<AdminVersionScreen> {
  final _androidVersion = TextEditingController(), _androidLink = TextEditingController();
  final _iphoneVersion = TextEditingController(), _iphoneLink = TextEditingController();
  bool _loading = true, _busy = false, _checked = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_androidVersion, _androidLink, _iphoneVersion, _iphoneLink]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final (android, iphone) = await widget.load();
      if (!mounted) return;
      _androidVersion.text = android.version;
      _androidLink.text = android.link;
      _iphoneVersion.text = iphone.version;
      _iphoneLink.text = iphone.link;
      setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e;
      });
    }
  }

  // An app with both fields empty has no message.
  String? _versionError(TextEditingController v, TextEditingController link) =>
      _checked && (v.text.trim().isNotEmpty || link.text.trim().isNotEmpty) && !AppUpdate.isVersion(v.text)
      ? tr('Write the version like 1.1.8')
      : null;

  String? _linkError(TextEditingController v, TextEditingController link) =>
      _checked && (v.text.trim().isNotEmpty || link.text.trim().isNotEmpty) && !AppUpdate.isLink(link.text)
      ? tr('Add a link that starts with https://')
      : null;

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _checked = true);
    for (final (v, l) in [(_androidVersion, _androidLink), (_iphoneVersion, _iphoneLink)]) {
      if (_versionError(v, l) != null || _linkError(v, l) != null) {
        toast(context, tr(fixFieldsMessage));
        return;
      }
    }
    setState(() => _busy = true);
    try {
      await widget.save(
        AppRelease(_androidVersion.text.trim(), _androidLink.text.trim()),
        AppRelease(_iphoneVersion.text.trim(), _iphoneLink.text.trim()),
      );
      if (!mounted) return;
      toast(context, tr('Saved. Older apps will show the message.'));
      Navigator.maybePop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      await showSubmitError(context, e);
    }
  }

  List<Widget> _app(String title, TextEditingController version, TextEditingController link) => [
    Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 12),
      child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
    ),
    FormTextField(
      controller: version,
      label: tr('Newest version'),
      keyboard: const TextInputType.numberWithOptions(decimal: true),
      error: _versionError(version, link),
    ),
    FormTextField(
      controller: link,
      label: tr('Download link'),
      keyboard: TextInputType.url,
      error: _linkError(version, link),
    ),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: GradientAppBar(title: Text(tr('New app version'))),
    body: _loading
        ? const Skeleton(SkeletonKind.rows)
        : _error != null
        ? StateMessage.error(_error!, () {
            setState(() {
              _error = null;
              _loading = true;
            });
            _load();
          })
        : ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              Text(
                tr(
                  'After you put a new version where people can download it, write it here. Phones with an older version '
                  'then show “New version available” once a day. Leave the boxes empty for no message.',
                ),
                style: TextStyle(height: 1.4, color: AppColors.textSecondary),
              ),
              ..._app(tr('Android app'), _androidVersion, _androidLink),
              ..._app(tr('iPhone app'), _iphoneVersion, _iphoneLink),
              Text(
                trf('This phone has version {version}.', {'version': AppUpdate.current}),
                style: TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: _busy ? null : _save, child: OneLineText(_busy ? tr('Saving…') : tr('Save'))),
            ],
          ),
  );
}
