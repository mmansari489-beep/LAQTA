import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/core/l10n/copy.dart';
import 'package:laqta/core/router/app_routes.dart';
import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/services/app_services.dart';
import 'package:laqta/services/auth_service.dart';
import 'package:laqta/shared/haptics.dart';
import 'package:laqta/shared/widgets/chunky_button.dart';
import 'package:laqta/shared/widgets/laqta_header.dart';
import 'package:laqta/shared/widgets/laqta_text_field.dart';
import 'package:laqta/shared/widgets/outline_box.dart';
import 'package:material_ui/material_ui.dart';

/// Login: phone OTP or Google, or «جرّب بدون حساب».
/// [fromAccount]: opened from حسابي by a guest → pop when done, no guest button.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.fromAccount = false});

  final bool fromAccount;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

enum _Busy { none, phone, otp, google, guest, email, reset }

class _LoginPageState extends State<LoginPage> {
  final _phone = TextEditingController();
  final _otp = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _signUp = false;
  String? _verificationId;
  int? _resendToken;
  String _sentTo = '';
  _Busy _busy = _Busy.none;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _otp.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(_Busy kind, Future<void> Function() job) async {
    if (_busy != _Busy.none) return;
    setState(() {
      _busy = kind;
      _error = null;
    });
    try {
      await job();
    } on AuthFailure catch (e) {
      if (!e.cancelled) Haptics.warning();
      if (mounted) setState(() => _error = e.cancelled ? null : e.message);
    } on Object {
      Haptics.warning();
      if (mounted) setState(() => _error = AppStrings.errLogin);
    } finally {
      if (mounted) setState(() => _busy = _Busy.none);
    }
  }

  Future<void> _sendCode({bool resend = false}) => _run(_Busy.phone, () async {
    final auth = AppScope.of(context).auth;
    final start = await auth.startPhone(
      _phone.text,
      resendToken: resend ? _resendToken : null,
    );
    if (start.user != null) return _done(); // Android auto-verified
    if (!mounted) return;
    setState(() {
      _verificationId = start.verificationId;
      _resendToken = start.resendToken;
      _sentTo = normalizeSaudiPhone(_phone.text) ?? _phone.text;
      _otp.clear();
    });
  });

  Future<void> _confirm() => _run(_Busy.otp, () async {
    await AppScope.of(context).auth.confirmPhone(_verificationId!, _otp.text);
    await _done();
  });

  Future<void> _emailAuth() => _run(_Busy.email, () async {
    final auth = AppScope.of(context).auth;
    if (_signUp) {
      await auth.signUpWithEmail(_email.text, _password.text);
    } else {
      await auth.signInWithEmail(_email.text, _password.text);
    }
    await _done();
  });

  Future<void> _reset() => _run(_Busy.reset, () async {
    await AppScope.of(context).auth.sendPasswordReset(_email.text);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            Copy.of(context).english
                ? 'Check your email for the reset link.'
                : 'افتح بريدك، أرسلنا رابط تغيير كلمة المرور.',
          ),
        ),
      );
  });

  Future<void> _google() => _run(_Busy.google, () async {
    await AppScope.of(context).auth.signInWithGoogle();
    await _done();
  });

  Future<void> _guest() => _run(_Busy.guest, () async {
    await AppScope.of(context).auth.continueAsGuest();
    await _next();
  });

  Future<void> _done() async {
    Haptics.success();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text(AppStrings.loginWelcome)));
    await _next();
  }

  Future<void> _next() async {
    if (!mounted) return;
    final navigator = Navigator.of(context);
    if (widget.fromAccount) {
      navigator.pop();
      return;
    }
    final settings = AppScope.of(context).settings;
    navigator.pushReplacementNamed(
      settings.profilePromptDone ? AppRoutes.shell : AppRoutes.profileSetup,
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.of(context).auth;
    final otpStep = _verificationId != null;
    return Scaffold(
      backgroundColor: AppColors.navy,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.fromAccount)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: IconButton(
                    tooltip: 'رجوع',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppColors.gold,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              const Center(child: LogoBadge(size: 72)),
              const SizedBox(height: 18),
              const Text(
                AppStrings.loginTitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 32,
                  height: 1.2,
                  color: AppColors.gold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                AppStrings.loginSub,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  height: 1.6,
                  color: AppColors.white,
                ),
              ),
              if (auth.available) ...[
              const SizedBox(height: 22),
              LaqtaTextField(
                key: const ValueKey('email-field'),
                controller: _email,
                label: Copy.of(context).pick('البريد', 'Email'),
                hint: 'name@email.com',
                keyboardType: TextInputType.emailAddress,
                ltr: true,
              ),
              const SizedBox(height: 10),
              LaqtaTextField(
                key: const ValueKey('password-field'),
                controller: _password,
                label: Copy.of(context).pick('كلمة المرور', 'Password'),
                hint: '••••••',
                ltr: true,
              ),
              const SizedBox(height: 10),
              ChunkyButton(
                label: _signUp
                    ? Copy.of(context).pick('إنشاء حساب', 'Create account')
                    : Copy.of(context).pick('دخول بالبريد', 'Sign in with email'),
                busy: _busy == _Busy.email,
                onPressed: _emailAuth,
              ),
              TextButton(
                onPressed: () => setState(() => _signUp = !_signUp),
                child: Text(
                  _signUp
                      ? Copy.of(context).pick('عندي حساب', 'I already have an account')
                      : Copy.of(context).pick('حساب جديد', 'New account'),
                  style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w800),
                ),
              ),
              TextButton(
                onPressed: _busy == _Busy.none ? _reset : null,
                child: Text(
                  Copy.of(context).pick('نسيت كلمة المرور', 'Forgot password'),
                  style: const TextStyle(color: AppColors.white, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 12),
              OutlineBox(
                radius: 22,
                padding: const EdgeInsets.all(18),
                child: AnimatedSize(
                  duration: const Duration(milliseconds: 200),
                  alignment: Alignment.topCenter,
                  child: otpStep ? _otpStep() : _phoneStep(),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.gold,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              const _OrDivider(),
              const SizedBox(height: 18),
              ChunkyButton(
                label: AppStrings.googleSignIn,
                icon: Icons.g_mobiledata_rounded,
                variant: ChunkyVariant.white,
                busy: _busy == _Busy.google,
                onPressed: _google,
              ),
              ],
              if (!widget.fromAccount) ...[
                const SizedBox(height: 12),
                ChunkyButton(
                  label: AppStrings.tryAsGuest,
                  variant: ChunkyVariant.navy,
                  busy: _busy == _Busy.guest,
                  onPressed: _guest,
                ),
                const SizedBox(height: 8),
                const Text(
                  AppStrings.guestHint,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    color: AppColors.mutedOnNavy,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _phoneStep() => Column(
    key: const ValueKey('phone'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      LaqtaTextField(
        key: const ValueKey('phone-field'),
        controller: _phone,
        label: AppStrings.phoneLabel,
        hint: AppStrings.phoneHint,
        prefixText: '+966 ',
        keyboardType: TextInputType.phone,
        textInputAction: TextInputAction.done,
        ltr: true,
        maxLength: 16,
      ),
      const SizedBox(height: 14),
      ChunkyButton(
        label: AppStrings.sendCode,
        icon: Icons.sms_outlined,
        busy: _busy == _Busy.phone,
        onPressed: _sendCode,
      ),
    ],
  );

  Widget _otpStep() => Column(
    key: const ValueKey('otp'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        AppStrings.otpSentTo,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      ),
      Text(
        _sentTo,
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.right,
        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
      ),
      const SizedBox(height: 12),
      LaqtaTextField(
        key: const ValueKey('otp-field'),
        controller: _otp,
        label: AppStrings.otpLabel,
        hint: AppStrings.otpHint,
        keyboardType: TextInputType.number,
        ltr: true,
        maxLength: 6,
        autofocus: true,
      ),
      const SizedBox(height: 14),
      ChunkyButton(
        label: AppStrings.confirmCode,
        busy: _busy == _Busy.otp,
        onPressed: _confirm,
      ),
      const SizedBox(height: 6),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        children: [
          TextButton(
            onPressed: _busy == _Busy.none
                ? () => _sendCode(resend: true)
                : null,
            child: const Text(
              AppStrings.resendCode,
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          TextButton(
            onPressed: () => setState(() {
              _verificationId = null;
              _error = null;
            }),
            child: const Text(
              AppStrings.changeNumber,
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    ],
  );
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    Widget line() => Expanded(
      child: Container(
        height: 1.5,
        color: AppColors.mutedOnNavy.withValues(alpha: .4),
      ),
    );
    return Row(
      children: [
        line(),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            AppStrings.orDivider,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.mutedOnNavy,
            ),
          ),
        ),
        line(),
      ],
    );
  }
}
