import 'dart:convert';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/user_profile.dart';
import '../repositories/account_repository.dart';
import '../repositories/places_repository.dart';
import '../utils/account_checks.dart';
import '../utils/formatters.dart';
import 'account_widgets.dart';
import 'theme.dart';

/// Edit the profile shown in the Profile tab: photo, name, bio and food interests.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => const EditProfileScreen()));

  /// Longest side of the stored photo in pixels; enough for a sharp profile circle.
  static const photoSides = [320.0, 240.0, 160.0];

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _repo = AccountRepository.instance;
  final _name = TextEditingController();
  final _bio = TextEditingController();
  UserProfile? _profile;

  /// Photo being edited (base64, "" = none).
  String _photo = '';
  final List<String> _picked = [];
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_repo.account == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pop(context);
      });
      return;
    }
    try {
      final p = await _repo.getProfile();
      if (!mounted) return;
      setState(() {
        _profile = p;
        _name.text = p.name;
        _bio.text = p.bio;
        _photo = p.photo;
        _picked
          ..clear()
          ..addAll(p.interests);
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      // Without the saved profile a save could overwrite it, so stop here.
      showAccountSnack(context, trf('Couldn’t save: {error}', {'error': e}));
      Navigator.pop(context);
    }
  }

  /// Picks a picture, shrunk by the photo library to a small JPEG that fits the profile document.
  Future<void> _pickPhoto() async {
    setState(() => _busy = true);
    String? encoded;
    try {
      for (final side in EditProfileScreen.photoSides) {
        final file = await ImagePicker()
            .pickImage(source: ImageSource.gallery, maxWidth: side, maxHeight: side, imageQuality: side > 200 ? 80 : 60);
        if (file == null) break; // closed the picker
        final b64 = base64Encode(await file.readAsBytes());
        if (b64.length <= UserProfile.maxPhoto) {
          encoded = b64;
          break;
        }
        // Too big even shrunk: ask once more at a smaller size.
        if (side == EditProfileScreen.photoSides.last) throw StateError('Photo too large');
        if (!mounted) return;
        showAccountSnack(context, tr('That picture is too big. Please choose it again.'));
      }
    } catch (_) {
      if (mounted) showAccountSnack(context, tr('Couldn’t use that picture. Try another one.'));
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (encoded != null) _photo = encoded;
    });
  }

  /// One chip per food category, plus any saved interest that is no longer a category.
  List<String> _options() {
    final options = <String>[];
    for (final c in CategoryRepository.instance.allCategoriesIncludingInactive) {
      if (c.categoryName.isNotEmpty && !options.contains(c.categoryName)) options.add(c.categoryName);
    }
    for (final s in _picked) {
      if (!options.contains(s)) options.add(s);
    }
    return options;
  }

  void _toggle(String name, bool on) {
    setState(() {
      if (on && !_picked.contains(name)) {
        if (_picked.length >= UserProfile.maxInterests) {
          showAccountSnack(context, trf('Interests are full ({max} max)', {'max': UserProfile.maxInterests}));
          return;
        }
        _picked.add(name);
      } else if (!on) {
        _picked.remove(name);
      }
    });
  }

  String? _nameError;

  Future<void> _save() async {
    final p = _profile;
    if (p == null) return;
    setState(() => _nameError = AccountChecks.nameError(_name.text));
    if (_nameError != null) return;
    p
      ..name = _name.text
      ..bio = _bio.text
      ..interests = _picked
      ..photo = _photo;
    setState(() => _busy = true);
    try {
      await _repo.saveProfile(p);
      if (!mounted) return;
      showAccountSnack(context, tr('Profile saved'));
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAccountSnack(context, trf('Couldn’t save: {error}', {'error': e}));
    }
  }

  @override
  Widget build(BuildContext context) {
    final loaded = _profile != null;
    return Scaffold(
      appBar: GradientAppBar(
        title: Text(tr('Edit profile')),
        bottom: _busy
            ? const PreferredSize(preferredSize: Size.fromHeight(3), child: LinearProgressIndicator(minHeight: 3))
            : null,
      ),
      body: !loaded
          ? const SizedBox.shrink()
          : SafeArea(
              top: false,
              child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 32), children: [
                Center(
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _busy ? null : _pickPhoto,
                    child: ProfileAvatar(photo: _photo, name: _name.text, size: 112),
                  ),
                ),
                const SizedBox(height: 8),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  TextButton.icon(
                    onPressed: _busy ? null : _pickPhoto,
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: OneLineText(tr('Change photo')),
                  ),
                  if (_photo.isNotEmpty)
                    TextButton(
                      onPressed: _busy ? null : () => setState(() => _photo = ''),
                      child: OneLineText(tr('Remove')),
                    ),
                ]),
                const SizedBox(height: 12),
                TextField(
                  controller: _name,
                  maxLength: UserProfile.maxName,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) => setState(() {}), // initials follow the name
                  decoration: InputDecoration(labelText: tr('Your name'), counterText: '', errorText: _nameError),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _bio,
                  maxLength: UserProfile.maxBio,
                  minLines: 2,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(labelText: tr('Bio'), hintText: tr('Biryani lover from Bahawalpur 🍛')),
                ),
                const SizedBox(height: 16),
                Text(tr('Food interests'),
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                Text(trf('Pick what you love: {count} of {max}', {'count': _picked.length, 'max': UserProfile.maxInterests}),
                    style: TextStyle(color: AppColors.textSecondary)),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final name in _options())
                    FilterChip(
                      label: Text('${CategoryIcons.forCategory(name)} $name'),
                      selected: _picked.contains(name),
                      onSelected: (on) => _toggle(name, on),
                    ),
                ]),
                const SizedBox(height: 24),
                FilledButton(
                  style: gradientButtonStyle(AppGradients.button, minimumSize: const Size.fromHeight(48)),
                  onPressed: _busy ? null : _save,
                  child: OneLineText(tr('Save profile')),
                ),
              ]),
            ),
    );
  }
}
