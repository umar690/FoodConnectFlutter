import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_language.dart';
import '../models/user_profile.dart';
import '../repositories/account_repository.dart';
import '../repositories/backend.dart';
import '../repositories/registration_repository.dart';
import '../repositories/selected_city.dart';
import '../utils/account_checks.dart';
import '../utils/phone_utils.dart';
import 'account_favorites_screen.dart';
import 'account_widgets.dart';
import 'form_widgets.dart';
import 'food_art.dart';
import 'orders_screen.dart';
import 'owner_screen.dart';
import 'settings_screen.dart';
import 'rider_login.dart';
import 'theme.dart';
import 'welcome_popup.dart';

/// The customer's account. Logged out: "Continue with phone number" or email + password
/// (log in / sign up / forgot password). Logged in: favourites, order history, delivery details
/// (name, phone, address, used to fill in WhatsApp orders) and log out. Browsing never needs an
/// account. (Google login is not offered, as on Android.)
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, this.welcome = false});

  /// The very first time the app opens: with "Skip", and closing itself after a login.
  final bool welcome;

  static Future<void> open(BuildContext context) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountScreen()));

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> with WidgetsBindingObserver {
  final _repo = AccountRepository.instance;
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _area = TextEditingController();
  final _address = TextEditingController();

  bool _busy = false;
  String? _emailError;
  String? _passwordError;
  String? _phoneError;
  String? _loginError;
  UserProfile? _profile;
  String? _profileFor;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _repo.addListener(_changed);
    _changed();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _repo.removeListener(_changed);
    for (final c in [_email, _password, _again, _newName, _newPhone, _name, _phone, _area, _address]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Back from the confirmation email: hide the "please confirm" note.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final u = _repo.account;
    if (state == AppLifecycleState.resumed && u != null && u.email != null && !u.emailVerified) {
      _repo.reloadAccount();
    }
  }

  void _changed() {
    // Signing up: the page changes once the name and phone are saved too.
    if (!mounted || _creating) return;
    final u = _repo.account;
    if (u != null && widget.welcome) return _closeWelcome();
    if (u != null && _profileFor != u.uid) {
      _profileFor = u.uid;
      _loadProfile();
    } else if (u == null) {
      _profileFor = null;
      _profile = null;
    }
    setState(() {});
  }

  bool _closed = false;

  /// Logged in from the welcome page: on to the app (with any dialog above it closed first).
  void _closeWelcome() {
    final route = ModalRoute.of(context);
    if (_closed || route == null) return;
    _closed = true;
    Navigator.of(context)
      ..popUntil((r) => r == route)
      ..pop();
  }

  bool _firebaseReady() {
    if (Backend.isConfigured) return true;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Can’t log in yet')),
        content: Text(tr(AccountRepository.notConnected)),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('OK')))],
      ),
    );
    return false;
  }

  void _setBusy(bool busy) {
    if (mounted) setState(() => _busy = busy);
  }

  void _showLoginError(Object e) {
    if (mounted) setState(() => _loginError = tr(AccountRepository.loginErrorMessage(e)));
  }

  // ---- Email ----

  Future<void> _emailLogin(bool signUp) async {
    final e = _email.text.trim();
    final p = _password.text;
    setState(() {
      _emailError = AccountChecks.emailError(e, isNew: signUp);
      _passwordError = signUp
          ? AccountChecks.newPasswordError(p, e)
          : AccountRepository.isValidPassword(p)
          ? null
          : tr(AccountRepository.errPassword);
      _againError = signUp ? AccountChecks.repeatError(p, _again.text) : null;
      _newNameError = signUp ? AccountChecks.nameError(_newName.text, required: true) : null;
      _newPhoneError = signUp ? AccountChecks.phoneError(_newPhone.text, required: true) : null;
      _loginError = null;
    });
    final wrong = [_newNameError, _newPhoneError, _emailError, _passwordError, _againError].indexWhere((e) => e != null);
    if (wrong >= 0) {
      // The keyboard may cover it, or it is further up.
      final field = _fields[wrong].currentContext;
      if (field != null) {
        unawaited(Scrollable.ensureVisible(field, alignment: .2, duration: const Duration(milliseconds: 250)));
      }
      return;
    }
    if (!_firebaseReady()) return;
    // Signing up keeps the guest's rider profile; logging in to another account doesn't.
    if (!signUp && (!await RiderLogin.okToSwitch(context) || !mounted)) return;
    _setBusy(true);
    var saved = true;
    try {
      if (signUp) {
        final city = SelectedCity.instance.city;
        final details = UserProfile()
          ..name = _newName.text
          ..phone = PhoneUtils.toMobile(_newPhone.text)
          ..cityId = city?.cityId
          ..cityName = city?.cityName;
        _creating = true;
        saved = await _repo.signUpEmail(e, p, details);
      } else {
        await _repo.signInEmail(e, p);
      }
      _password.clear();
      _again.clear();
      if (mounted) {
        setState(() => _signingUp = false);
        showAccountSnack(
          context,
          !signUp
              ? tr('You’re logged in')
              : saved
              ? tr('Account created. Check your email to confirm it.')
              : tr('Account created, but your name and phone weren’t saved. Please add them in My account.'),
        );
      }
    } catch (err) {
      _showLoginError(err);
    } finally {
      _setBusy(false);
      if (_creating) {
        _creating = false;
        _changed();
      }
    }
  }

  /// An account is being made right now.
  bool _creating = false;

  /// Sign-up: the password is typed twice.
  bool _signingUp = false;
  final _again = TextEditingController();
  final _newName = TextEditingController();
  final _newPhone = TextEditingController();
  String? _againError, _newNameError, _newPhoneError;

  /// Name, phone, email, password and the password again, to scroll to the first mistake.
  final _fields = List.generate(5, (_) => GlobalKey());

  void _setSigningUp(bool on) => setState(() {
    _signingUp = on;
    _again.clear();
    _emailError = _passwordError = _againError = _newNameError = _newPhoneError = _loginError = null;
  });

  Future<void> _forgotPassword() async {
    final e = _email.text.trim();
    if (!AccountRepository.isValidEmail(e)) {
      setState(() => _emailError = tr('Type your email above first'));
      return;
    }
    if (!_firebaseReady()) return;
    try {
      await _repo.sendPasswordReset(e);
      if (mounted) {
        showAccountSnack(
          context,
          trf('If {email} has a login, a password reset link has been sent to it.', {
            'email': AccountRepository.normalizeEmail(e),
          }),
        );
      }
    } catch (err) {
      _showLoginError(err);
    }
  }

  Future<void> _resendVerification() async {
    try {
      await _repo.resendVerification();
      if (mounted) showAccountSnack(context, tr('Confirmation email sent'));
    } catch (e) {
      if (mounted) showAccountSnack(context, trf('Couldn’t save: {error}', {'error': e}));
    }
  }

  // ---- Phone number (SMS code) ----

  String? _verificationId;
  int? _resendToken;
  String? _phoneE164;

  Future<void> _askPhoneNumber() async {
    if (!_firebaseReady()) return;
    final input = TextEditingController();
    final number = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Continue with phone')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('We’ll send a 6-digit code by SMS to this number.')),
            TextField(
              controller: input,
              autofocus: true,
              keyboardType: TextInputType.phone,
              autofillHints: const [AutofillHints.telephoneNumber],
              inputFormatters: const [MobileNumberFormatter()],
              decoration: const InputDecoration(hintText: '03001234567'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, input.text), child: OneLineText(tr('Send code'))),
        ],
      ),
    );
    if (number == null || !mounted) return;
    final problem = AccountChecks.phoneError(number, required: true);
    if (problem != null) {
      showAccountSnack(context, problem);
      return;
    }
    final e164 = PhoneUtils.toE164(number)!;
    await _sendCode(e164, null);
  }

  Future<void> _sendCode(String e164, int? resend) async {
    _phoneE164 = e164;
    setState(() {
      _busy = true;
      _loginError = null;
    });
    try {
      await _repo.sendPhoneCode(
        e164: e164,
        resendToken: resend,
        onAutoVerified: (credential) async {
          // Android read the SMS code by itself.
          if (mounted && Navigator.canPop(context)) {
            Navigator.of(context).popUntil((r) => r.settings.name != _codeRoute);
          }
          await _finishLogin(_repo.signInWithCredential(credential));
        },
        onFailed: (e) {
          _setBusy(false);
          _showLoginError(e);
        },
        onCodeSent: (id, token) {
          _setBusy(false);
          _verificationId = id;
          _resendToken = token;
          _askCode();
        },
      );
    } catch (e) {
      _setBusy(false);
      _showLoginError(e);
    }
  }

  static const _codeRoute = 'sms-code';

  Future<void> _askCode() async {
    if (!mounted) return;
    final input = TextEditingController();
    final answer = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      routeSettings: const RouteSettings(name: _codeRoute),
      builder: (ctx) => AlertDialog(
        title: Text(tr('Enter the code')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(trf('Type the 6-digit code sent to {phone}.', {'phone': _phoneE164})),
            TextField(
              controller: input,
              autofocus: true,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 6,
              decoration: InputDecoration(hintText: tr('6-digit code'), counterText: ''),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(ctx, '\u0000resend'), child: OneLineText(tr('Resend'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, input.text.trim()), child: OneLineText(tr('Verify'))),
        ],
      ),
    );
    if (answer == null || !mounted) return;
    if (answer == '\u0000resend') {
      final e164 = _phoneE164;
      if (e164 != null) await _sendCode(e164, _resendToken);
      return;
    }
    final id = _verificationId;
    if (answer.length < 6 || id == null) {
      showAccountSnack(context, tr(AccountRepository.errCode));
      return _askCode();
    }
    await _finishLogin(_repo.signInWithPhoneCode(id, answer));
  }

  Future<void> _finishLogin(Future<User?> login) async {
    _setBusy(true);
    try {
      await login;
      if (mounted) showAccountSnack(context, tr('You’re logged in'));
    } catch (e) {
      _showLoginError(e);
    } finally {
      _setBusy(false);
    }
  }

  // ---- Profile (delivery details) ----

  Future<void> _loadProfile() async {
    _setBusy(true);
    try {
      final p = await _repo.getProfile();
      final u = _repo.account;
      if (p.name.isEmpty && u?.displayName != null) p.name = u!.displayName;
      if (p.phone.isEmpty && u?.phoneNumber != null) p.phone = u!.phoneNumber;
      _profile = p;
      _name.text = p.name;
      _phone.text = PhoneUtils.toMobile(p.phone) ?? p.phone;
      _area.text = p.area;
      _address.text = p.address;
    } catch (_) {
      _profile = null; // a save would overwrite what we couldn't read
    } finally {
      _setBusy(false);
    }
  }

  String? _nameError, _addressError;

  Future<void> _saveProfile() async {
    final p = _profile;
    if (p == null) {
      showAccountSnack(context, tr('Couldn’t load your details. Check your internet and try again.'));
      _loadProfile();
      return;
    }
    final phone = PhoneUtils.toMobile(_phone.text) ?? '';
    setState(() {
      _phoneError = AccountChecks.phoneError(_phone.text);
      _nameError = AccountChecks.nameError(_name.text);
      _addressError = AccountChecks.addressError(_address.text);
    });
    if (_phoneError != null || _nameError != null || _addressError != null) return;
    p
      ..name = _name.text
      ..phone = phone
      ..area = _area.text
      ..address = _address.text;
    final city = SelectedCity.instance.city;
    if (city != null) {
      p
        ..cityId = city.cityId
        ..cityName = city.cityName;
    }
    _setBusy(true);
    try {
      await _repo.saveProfile(p);
      if (mounted) showAccountSnack(context, tr('Details saved'));
    } catch (e) {
      if (mounted) showAccountSnack(context, trf('Couldn’t save: {error}', {'error': e}));
    } finally {
      _setBusy(false);
    }
  }

  Future<void> _confirmSignOut() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Log out')),
        content: Text(
          tr('Log out of your account on this phone? Your favourites and orders stay saved in your account.'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: OneLineText(tr('Log out'))),
        ],
      ),
    );
    if (ok == true) await _repo.signOut();
  }

  // ---- UI ----

  bool get _welcome => widget.welcome;

  /// Welcome page: the email fields stay hidden until "Continue with email" is tapped.
  late bool _emailOpen = !widget.welcome;

  @override
  Widget build(BuildContext context) {
    final u = _repo.account;
    if (u == null || _welcome) return _loggedOut();
    return Scaffold(
      appBar: GradientAppBar(
        title: Text(tr('My account')),
        bottom: _busy
            ? const PreferredSize(preferredSize: Size.fromHeight(3), child: LinearProgressIndicator(minHeight: 3))
            : null,
      ),
      body: SafeArea(
        top: false,
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 32), children: _loggedIn(u)),
      ),
    );
  }

  /// A colored page with a headline and the smiling cart, and the ways to log in on a white sheet.
  Widget _loggedOut() => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: AppGradients.splash),
        child: SizedBox.expand(
          child: CustomScrollView(
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SafeArea(
                      bottom: false,
                      child: SizedBox(
                        height: 52,
                        child: Row(
                          mainAxisAlignment: _welcome ? MainAxisAlignment.end : MainAxisAlignment.start,
                          children: [
                            if (_welcome)
                              TextButton(
                                style: TextButton.styleFrom(foregroundColor: Colors.white),
                                onPressed: () => Navigator.pop(context),
                                child: OneLineText(
                                  tr('Skip'),
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                ),
                              )
                            else
                              const BackButton(color: Colors.white),
                            const SizedBox(width: 8),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(28, 4, 28, 12),
                      child: Text(
                        tr('Your favourite food, from restaurants near you!'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 27,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    Expanded(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 120),
                        child: Center(child: _BobbingCart(size: _emailOpen ? 130 : 220)),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _loginSheet(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _loginSheet() {
    final mine = MyRegistrations.instance;
    final registered = mine.riderId != null || mine.restaurantId != null;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(20, 22, 20, 16 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr('Sign up or log in'),
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            tr('Save your favourites, your address and your orders'),
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
          ),
          if (_busy) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator(minHeight: 3)),
          if (registered) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.primaryContainer, borderRadius: BorderRadius.circular(12)),
              child: Text(
                tr(
                  'You registered a rider or restaurant on this phone. Sign up for a new account to keep managing it '
                  'from here; logging in to a different account that already exists won’t include it.',
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          _method(Icons.phone_iphone, tr('Continue with phone'), _askPhoneNumber, dark: true),
          if (!_emailOpen) ...[
            const SizedBox(height: 10),
            _method(Icons.mail_outline, tr('Continue with email'), () => setState(() => _emailOpen = true)),
          ] else
            ..._emailForm(),
          if (_loginError != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_loginError!, style: const TextStyle(color: AppColors.danger)),
            ),
          const SizedBox(height: 6),
          Center(
            child: TextButton(
              onPressed: _busy ? null : () => OwnerScreen.open(context),
              child: OneLineText(
                tr('Restaurant owner login'),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
          Center(
            child: Text(
              tr('Browsing and ordering work without an account too.'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ),
          Center(
            child: InkWell(
              onTap: () => SettingsScreen.openPrivacy(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  tr('By signing up you agree to our Privacy policy'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary, decoration: TextDecoration.underline),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// A wide button with its icon at the start and the label in the middle.
  Widget _method(IconData icon, String label, VoidCallback onTap, {bool dark = false}) {
    final back = dark ? AppColors.textPrimary : AppColors.surface;
    final front = dark ? AppColors.surface : AppColors.textPrimary;
    return Material(
      color: back.withValues(alpha: _busy ? .5 : 1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: dark ? BorderSide.none : BorderSide(color: AppColors.textSecondary.withValues(alpha: .5)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _busy ? null : onTap,
        child: SizedBox(
          height: 50,
          child: Row(
            children: [
              const SizedBox(width: 16),
              Icon(icon, size: 22, color: front),
              const SizedBox(width: 8),
              Expanded(
                child: Center(
                  child: OneLineText(
                    label,
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, color: front),
                  ),
                ),
              ),
              const SizedBox(width: 46),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _emailForm() {
    return [
      const SizedBox(height: 14),
      Row(
        children: [
          const Expanded(child: Divider()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(tr('or use your email'), style: TextStyle(color: AppColors.textSecondary)),
          ),
          const Expanded(child: Divider()),
        ],
      ),
      const SizedBox(height: 12),
      if (_signingUp) ...[
        TextField(
          key: _fields[0],
          controller: _newName,
          maxLength: UserProfile.maxName,
          textCapitalization: TextCapitalization.words,
          autofillHints: const [AutofillHints.name],
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(labelText: tr('Your name'), counterText: '', errorText: _newNameError),
        ),
        const SizedBox(height: 12),
        TextField(
          key: _fields[1],
          controller: _newPhone,
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumber],
          inputFormatters: const [MobileNumberFormatter()],
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: tr('Phone number'),
            hintText: '03001234567',
            errorText: _newPhoneError,
            errorMaxLines: 2,
          ),
        ),
        const SizedBox(height: 12),
      ],
      EmailField(key: _fields[2], controller: _email, errorText: _emailError),
      const SizedBox(height: 12),
      PasswordField(
        key: _fields[3],
        controller: _password,
        errorText: _passwordError,
        newPassword: _signingUp,
        textInputAction: _signingUp ? TextInputAction.next : TextInputAction.done,
      ),
      if (_signingUp) ...[
        PasswordRules(controller: _password),
        const SizedBox(height: 12),
        PasswordField(
          key: _fields[4],
          controller: _again,
          label: tr('Confirm password'),
          errorText: _againError,
          newPassword: true,
        ),
      ],
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: FilledButton(
              style: gradientButtonStyle(AppGradients.button, minimumSize: const Size.fromHeight(48)),
              onPressed: _busy ? null : () => _emailLogin(_signingUp),
              child: OneLineText(_signingUp ? tr('Sign up') : tr('Log in')),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: _busy ? null : () => _setSigningUp(!_signingUp),
              child: OneLineText(_signingUp ? tr('Log in') : tr('Sign up')),
            ),
          ),
        ],
      ),
      Align(
        alignment: AlignmentDirectional.centerEnd,
        child: TextButton(onPressed: _busy ? null : _forgotPassword, child: OneLineText(tr('Forgot password?'))),
      ),
    ];
  }

  List<Widget> _loggedIn(User u) {
    final verifyNote = AccountRepository.notEmpty(u.email) && !u.emailVerified && AccountRepository.hasPasswordLogin(u);
    Widget option(IconData icon, String title, String subtitle, VoidCallback onTap) => Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: ListTile(
        leading: GradientIconCircle(icon),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
    return [
      Text(
        trf('Logged in as {name}', {'name': AccountRepository.label(u)}),
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      if (verifyNote)
        Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 4, 4),
          decoration: BoxDecoration(color: AppColors.primaryContainer, borderRadius: BorderRadius.circular(12)),
          child: Row(
            children: [
              Expanded(child: Text(tr('Please confirm your email (we sent you a link).'))),
              TextButton(onPressed: _resendVerification, child: OneLineText(tr('Resend'))),
            ],
          ),
        ),
      const SizedBox(height: 12),
      option(
        Icons.favorite_border,
        tr('My favourites'),
        tr('Restaurants and riders you saved'),
        () => AccountFavoritesScreen.open(context),
      ),
      option(
        Icons.receipt_long_outlined,
        tr('My orders'),
        tr('Orders you sent on WhatsApp'),
        () => OrdersScreen.open(context),
      ),
      const SizedBox(height: 20),
      Text(
        tr('Delivery details'),
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
      ),
      Text(tr('Filled in for you when you order on WhatsApp.'), style: TextStyle(color: AppColors.textSecondary)),
      const SizedBox(height: 12),
      TextField(
        controller: _name,
        maxLength: UserProfile.maxName,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: tr('Your name'), counterText: '', errorText: _nameError),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _phone,
        keyboardType: TextInputType.phone,
        inputFormatters: const [MobileNumberFormatter()],
        decoration: InputDecoration(labelText: tr('Phone number'), errorText: _phoneError, errorMaxLines: 2),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _area,
        maxLength: UserProfile.maxArea,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: tr('Area (e.g. Model Town)'), counterText: ''),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _address,
        maxLength: UserProfile.maxAddress,
        minLines: 1,
        maxLines: 3,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: tr('House / street address'),
          counterText: '',
          errorText: _addressError,
          errorMaxLines: 2,
        ),
      ),
      const SizedBox(height: 16),
      FilledButton(
        style: gradientButtonStyle(AppGradients.button, minimumSize: const Size.fromHeight(48)),
        onPressed: _busy ? null : _saveProfile,
        child: OneLineText(tr('Save details')),
      ),
      const SizedBox(height: 24),
      OutlinedButton.icon(
        onPressed: _busy ? null : _confirmSignOut,
        icon: const Icon(Icons.logout),
        label: OneLineText(tr('Log out')),
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      ),
    ];
  }
}

/// The welcome page, once per phone: log in, sign up or skip.
class FirstWelcome {
  FirstWelcome._();

  static const _key = 'first_welcome_seen';

  /// Shows it when it hasn't been seen and nobody is logged in; true when it was shown.
  static Future<bool> show(BuildContext context) async {
    if (WelcomePopup.inTests) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_key) ?? false) return false;
      await prefs.setBool(_key, true);
    } catch (e) {
      debugPrint('Welcome: $e');
      return false;
    }
    if (AccountRepository.instance.account != null || !context.mounted) return false;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => const AccountScreen(welcome: true)),
    );
    return true;
  }
}

/// The smiling cart, gently bobbing (still when animations are turned off).
class _BobbingCart extends StatefulWidget {
  const _BobbingCart({required this.size});

  final double size;

  @override
  State<_BobbingCart> createState() => _BobbingCartState();
}

class _BobbingCartState extends State<_BobbingCart> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) || WelcomePopup.inTests) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, child) =>
        Transform.translate(offset: Offset(0, -8 * Curves.easeInOut.transform(_c.value)), child: child),
    child: FoodArt(FoodArt.cart, size: widget.size),
  );
}
