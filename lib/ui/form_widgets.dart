import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../repositories/backend.dart';
import '../utils/account_checks.dart';
import '../utils/formatters.dart';
import '../utils/opening_hours.dart';
import 'rider_dialogs.dart';
import 'theme.dart';

const phoneError = 'Enter a valid Pakistani number, e.g. 0300-1234567';
const fixFieldsMessage = 'Please fix the highlighted fields.';

/// Bold heading between groups of form fields.
class FormSection extends StatelessWidget {
  const FormSection(this.title, {super.key, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(subtitle!, style: TextStyle(color: AppColors.textSecondary)),
            ),
        ]),
      );
}

/// Outlined text field with a label, optional help line and an error shown after Submit.
class FormTextField extends StatelessWidget {
  const FormTextField({
    super.key,
    required this.controller,
    required this.label,
    this.error,
    this.helper,
    this.keyboard,
    this.capitalization = TextCapitalization.none,
    this.maxLines = 1,
    this.inputFormatters,
    this.readOnly = false,
    this.onTap,
    this.suffixIcon,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String? error;
  final String? helper;
  final TextInputType? keyboard;
  final TextCapitalization capitalization;
  final int maxLines;
  final List<TextInputFormatter>? inputFormatters;
  final bool readOnly;
  final VoidCallback? onTap;
  final Widget? suffixIcon;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          controller: controller,
          keyboardType: keyboard ?? (maxLines > 1 ? TextInputType.multiline : null),
          textCapitalization: capitalization,
          minLines: maxLines > 1 ? 2 : 1,
          maxLines: maxLines,
          inputFormatters: inputFormatters,
          readOnly: readOnly,
          onTap: onTap,
          onChanged: onChanged,
          decoration: InputDecoration(
            labelText: label,
            helperText: helper,
            helperMaxLines: 3,
            errorText: error,
            errorMaxLines: 3,
            border: const OutlineInputBorder(),
            suffixIcon: suffixIcon,
          ),
        ),
      );
}

/// A dropdown laid out like [FormTextField].
class FormDropdown extends StatelessWidget {
  const FormDropdown({
    super.key,
    required this.label,
    required this.items,
    required this.value,
    required this.onChanged,
    this.error,
  });

  final String label;
  final List<String> items;
  final String? value;
  final ValueChanged<String?> onChanged;
  final String? error;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: DropdownButtonFormField<String>(
          // A new key when the value changes from outside (for example after loading).
          key: ValueKey('$label=$value'),
          initialValue: items.contains(value) ? value : null,
          isExpanded: true,
          items: [for (final i in items) DropdownMenuItem(value: i, child: Text(i))],
          onChanged: onChanged,
          decoration: InputDecoration(labelText: label, errorText: error, border: const OutlineInputBorder()),
        ),
      );
}

/// Red explanation under a group of chips or a checkbox.
class FieldError extends StatelessWidget {
  const FieldError(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 8),
        child: Text(text, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12.5)),
      );
}

/// Digits only (amounts in rupees).
final digitsOnly = [FilteringTextInputFormatter.digitsOnly];

/// A picked photo and its bytes for the preview.
class PickedPhoto {
  PickedPhoto(this.file, this.bytes);
  final XFile file;
  final Uint8List bytes;
}

/// Lets the user choose a photo from the gallery, shrunk so the longest side is at most [maxSide].
Future<PickedPhoto?> pickPhoto(BuildContext context, {required double maxSide}) async {
  try {
    final file = await ImagePicker()
        .pickImage(source: ImageSource.gallery, maxWidth: maxSide, maxHeight: maxSide, imageQuality: 85);
    if (file == null) return null;
    return PickedPhoto(file, await file.readAsBytes());
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(trf('Couldn’t open your photos: {error}', {'error': e}))));
    }
    return null;
  }
}

/// Opens a 12-hour clock and returns the time as "HH:mm" (24-hour), the stored format.
Future<String?> pickTime(BuildContext context, {required String title, String? current, required int defaultHour}) async {
  final minutes = OpeningHours.parseMinutes(current);
  final picked = await showTimePicker(
    context: context,
    helpText: title,
    initialTime: minutes >= 0
        ? TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60)
        : TimeOfDay(hour: defaultHour, minute: 0),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: false),
      child: child!,
    ),
  );
  if (picked == null) return null;
  return '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
}

/// The phone's current location as "lat, lon", or null with a message explaining why not.
Future<String?> currentLocationText(BuildContext context) async {
  void say(String message) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  const failed = 'Couldn’t get your location. Turn on location, or paste a Google Maps link.';
  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      say(tr(failed));
      return null;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      say(tr('Location permission is needed to use your current location.'));
      return null;
    }
    Position? position;
    try {
      position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(timeLimit: Duration(seconds: 20)));
    } catch (_) {
      position = await Geolocator.getLastKnownPosition();
    }
    if (position == null) {
      say(tr(failed));
      return null;
    }
    return LocationParser.format(position.latitude, position.longitude);
  } catch (_) {
    say(tr(failed));
    return null;
  }
}

/// Where the phone is now, precise enough for a rider to find, or null after [say] explained why
/// not. Unlike [currentLocationText] it never uses an old or rough location: food would go to the
/// wrong place.
Future<({double lat, double lng, int meters})?> deliveryLocation(void Function(String message) say) async {
  final failed = tr('Couldn’t get your location. Turn on location and try again, or just type your address.');
  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      say(failed);
      return null;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      say(tr('Location permission is needed to use your current location.'));
      return null;
    }
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(timeLimit: Duration(seconds: 20)),
    );
    if (p.accuracy > maxDeliveryAccuracy) {
      say(
        tr(
          'Your phone only gave a rough location. Turn on precise location and try again, or just type your address.',
        ),
      );
      return null;
    }
    return (lat: p.latitude, lng: p.longitude, meters: p.accuracy.ceil());
  } catch (_) {
    say(failed);
    return null;
  }
}

/// The least exact location, in metres, that still helps a rider.
const maxDeliveryAccuracy = 200.0;

/// Explains why a submission failed: not connected, or the error itself.
Future<void> showSubmitError(BuildContext context, Object error) {
  final notConnected = error is NotConfiguredException;
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(notConnected ? tr('Can’t submit yet') : tr('Something went wrong')),
      content: Text(notConnected
          ? tr('This build of the app isn’t connected to Firebase, so registrations can’t be sent. '
              'Your answers are still on the form.')
          : trf('Couldn’t submit: {error}\n\nCheck your internet connection and try again. '
              'Your answers are still on the form.', {'error': _message(error)})),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('OK')))],
    ),
  );
}

/// Asks whether to send the registration without the photos that couldn't be uploaded.
Future<bool> askSubmitWithoutPhotos(BuildContext context, {bool single = false}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(single ? tr('Photo couldn’t be uploaded') : tr('Photos couldn’t be uploaded')),
      content: Text(single
          ? tr('Photo uploads aren’t available right now. Submit without the photo? You can send it later.')
          : tr('Photo uploads aren’t available right now. Submit your restaurant without photos? '
              'You can send photos later.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: OneLineText(tr('Cancel'))),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: OneLineText(single ? tr('Submit without photo') : tr('Submit without photos'))),
      ],
    ),
  );
  return answer ?? false;
}

/// Confirmation after a successful submission; closes the form when dismissed.
Future<void> showSubmitted(BuildContext context, {required String title, required String body}) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('OK')))],
    ),
  );
  if (context.mounted) Navigator.pop(context);
}

String _message(Object e) {
  final text = e.toString();
  return text.startsWith('Exception: ') ? text.substring(11) : text;
}

/// Email endings offered while typing an email ("ali" → ali@gmail.com, "ali@ya" → ali@yahoo.com).
class EmailSuggest {
  EmailSuggest._();

  static const domains = ['gmail.com', 'yahoo.com', 'hotmail.com', 'outlook.com', 'icloud.com'];

  static List<String> suggestions(String text, {int max = 4}) {
    final t = text.trim();
    if (t.isEmpty || t.contains(' ')) return const [];
    final at = t.indexOf('@');
    final local = at < 0 ? t : t.substring(0, at);
    final typed = at < 0 ? '' : t.substring(at + 1).toLowerCase();
    if (local.isEmpty || typed.contains('@')) return const [];
    return [
      for (final d in domains)
        if (d.startsWith(typed) && d != typed) '$local@$d',
    ].take(max).toList();
  }
}

/// What a new password needs, ticked off while typing.
class PasswordRules extends StatelessWidget {
  const PasswordRules({super.key, required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: controller,
    builder: (context, value, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (text, ok) in AccountChecks.passwordRules(value.text))
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Semantics(
              checked: ok,
              child: Row(
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
                    child: Icon(
                      ok ? Icons.check_circle : Icons.radio_button_off,
                      key: ValueKey(ok),
                      size: 17,
                      color: ok ? RiderColors.online(context) : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      text,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: ok ? RiderColors.onlineText(context) : AppColors.textSecondary,
                        fontWeight: ok ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

/// An email box with the email keyboard and autofill, and tappable endings under it while typing.
class EmailField extends StatefulWidget {
  const EmailField({
    super.key,
    required this.controller,
    this.label,
    this.errorText,
    this.enabled = true,
    this.outlined = false,
    this.textInputAction = TextInputAction.next,
  });

  final TextEditingController controller;
  final String? label;
  final String? errorText;
  final bool enabled;
  final bool outlined;
  final TextInputAction textInputAction;

  @override
  State<EmailField> createState() => _EmailFieldState();
}

class _EmailFieldState extends State<EmailField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
    _focus.addListener(_changed);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _focus.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _pick(String email) {
    widget.controller.value = TextEditingValue(
      text: email,
      selection: TextSelection.collapsed(offset: email.length),
    );
    FocusScope.of(context).nextFocus();
  }

  @override
  Widget build(BuildContext context) {
    final tips = _focus.hasFocus ? EmailSuggest.suggestions(widget.controller.text) : const <String>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: widget.controller,
          focusNode: _focus,
          enabled: widget.enabled,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email, AutofillHints.username],
          autocorrect: false,
          textInputAction: widget.textInputAction,
          decoration: InputDecoration(
            labelText: widget.label ?? tr('Email'),
            errorText: widget.errorText,
            errorMaxLines: 2,
            border: widget.outlined ? const OutlineInputBorder() : null,
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          child: tips.isEmpty
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final e in tips)
                        ActionChip(
                          label: Text(e, style: const TextStyle(fontSize: 13)),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _pick(e),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

/// A password box with the eye button to show or hide what was typed.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    this.label,
    this.errorText,
    this.enabled = true,
    this.outlined = false,
    this.newPassword = false,
    this.helperText,
    this.textInputAction = TextInputAction.done,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String? label;
  final String? errorText;
  final bool enabled;
  final bool outlined;

  /// Sign-up: the phone may offer to save or suggest a strong password.
  final bool newPassword;
  final String? helperText;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hide = true;

  @override
  Widget build(BuildContext context) => TextField(
    controller: widget.controller,
    enabled: widget.enabled,
    obscureText: _hide,
    autocorrect: false,
    enableSuggestions: false,
    autofillHints: [widget.newPassword ? AutofillHints.newPassword : AutofillHints.password],
    textInputAction: widget.textInputAction,
    onSubmitted: widget.onSubmitted,
    decoration: InputDecoration(
      labelText: widget.label ?? tr('Password'),
      helperText: widget.helperText,
      helperMaxLines: 2,
      errorText: widget.errorText,
      errorMaxLines: 3,
      border: widget.outlined ? const OutlineInputBorder() : null,
      suffixIcon: IconButton(
        tooltip: _hide ? tr('Show password') : tr('Hide password'),
        icon: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
          child: Icon(
            _hide ? Icons.visibility_outlined : Icons.visibility_off_outlined,
            key: ValueKey(_hide),
          ),
        ),
        onPressed: () => setState(() => _hide = !_hide),
      ),
    ),
  );
}
