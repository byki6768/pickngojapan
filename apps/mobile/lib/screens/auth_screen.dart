import 'package:flutter/material.dart';

import '../layout/breakpoints.dart';
import '../services/auth_service.dart';
import '../theme/app_tokens.dart';
import '../widgets/brand_mark.dart';
import '../widgets/ink_outline_button.dart';
import '../widgets/locale_toggle.dart';
import '../widgets/login_canvas.dart';
import '../widgets/yellow_outline_field.dart';

enum _AuthPanel {
  hub,
  emailLogin,
  phoneLogin,
  guest,
  signUpHub,
  emailSignUp,
  phoneSignUp,
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    required this.t,
    required this.localeCode,
    required this.authService,
    required this.onAuthenticated,
    required this.onLocaleSelected,
  });

  final String Function(String key) t;
  final String localeCode;
  final AuthService authService;
  final VoidCallback onAuthenticated;
  final ValueChanged<String> onLocaleSelected;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  _AuthPanel _panel = _AuthPanel.hub;

  final _nicknameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordConfirmController = TextEditingController();
  final _countryController = TextEditingController(text: '+82');
  final _phoneController = TextEditingController();

  bool _busy = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  String? _error;

  @override
  void dispose() {
    _nicknameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _passwordConfirmController.dispose();
    _countryController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _clearSecrets() {
    _passwordController.clear();
    _passwordConfirmController.clear();
  }

  void _go(_AuthPanel panel) {
    setState(() {
      _panel = panel;
      _error = null;
      _clearSecrets();
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      widget.onAuthenticated();
    } catch (error) {
      setState(() => _error = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startGoogleSignIn() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.authService.signInWithGoogle(localeCode: widget.localeCode);
      // Web OAuth redirects away before a session exists locally.
      if (widget.authService.currentSession != null) {
        widget.onAuthenticated();
      }
    } catch (error) {
      if (mounted) setState(() => _error = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _friendlyError(Object error) {
    final raw = error.toString();
    final lower = raw.toLowerCase();
    if (raw.contains('ANONYMOUS_DISABLED') || lower.contains('anonymous')) {
      return widget.t('guestAnonymousDisabled');
    }
    if (raw.contains('EMAIL_CONFIRM_REQUIRED')) {
      return widget.t('emailConfirmDisabledRequired');
    }
    if (raw.contains('rate limit') || raw.contains('429')) {
      return widget.t('guestAuthRateLimited');
    }
    if (lower.contains('invalid login') || lower.contains('invalid credentials')) {
      return widget.t('authInvalidCredentials');
    }
    if (lower.contains('already registered') || lower.contains('user already')) {
      return widget.t('authAlreadyRegistered');
    }
    if (error is ArgumentError) {
      final msg = error.message?.toString() ?? raw;
      if (msg.contains('Password must be at least')) {
        return widget.t('passwordTooShort');
      }
      if (msg.contains('Guest nickname')) {
        return widget.t('guestNicknameRequired');
      }
      if (msg.contains('email')) return widget.t('emailInvalid');
      if (msg.contains('mobile') || msg.contains('phone') || msg.contains('country')) {
        return widget.t('phoneInvalid');
      }
      return msg;
    }
    return raw;
  }

  void _assertPasswordMatch() {
    if (_passwordController.text != _passwordConfirmController.text) {
      throw ArgumentError(widget.t('passwordMismatch'));
    }
  }

  Widget _sectionTitle(String title, {String? hint}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        if (hint != null) ...[
          const SizedBox(height: AppTokens.spaceSm),
          Text(
            hint,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppTokens.muted,
                ),
          ),
        ],
      ],
    );
  }

  Widget _passwordField({
    required TextEditingController controller,
    required String label,
    required bool obscure,
    required VoidCallback onToggle,
  }) {
    return TextField(
      controller: controller,
      enabled: !_busy,
      obscureText: obscure,
      decoration: YellowOutlineField.decoration(labelText: label).copyWith(
        suffixIcon: IconButton(
          onPressed: onToggle,
          icon: Icon(obscure ? Icons.visibility_off : Icons.visibility),
        ),
      ),
    );
  }

  Widget _phoneRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 96,
          child: TextField(
            controller: _countryController,
            enabled: !_busy,
            keyboardType: TextInputType.phone,
            decoration: YellowOutlineField.decoration(
              labelText: widget.t('countryCode'),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            controller: _phoneController,
            enabled: !_busy,
            keyboardType: TextInputType.phone,
            decoration: YellowOutlineField.decoration(
              labelText: widget.t('mobilePhone'),
            ).copyWith(hintText: '10 1234 5678'),
          ),
        ),
      ],
    );
  }

  Widget _hub() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(child: BrandMark()),
        const SizedBox(height: AppTokens.spaceMd),
        Text(
          widget.t('authHeadline'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: AppTokens.spaceSm),
        Text(
          widget.t('authTagline'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppTokens.muted,
              ),
        ),
        const SizedBox(height: AppTokens.spaceLg),
        InkOutlineButton(
          label: widget.t('emailLogin'),
          backgroundColor: AppTokens.emailButton,
          icon: const Icon(Icons.mail_outline),
          onPressed: _busy ? null : () => _go(_AuthPanel.emailLogin),
        ),
        const SizedBox(height: AppTokens.spaceSm),
        InkOutlineButton(
          label: widget.t('mobilePhoneLogin'),
          backgroundColor: AppTokens.phoneButton,
          icon: const Icon(Icons.smartphone),
          onPressed: _busy ? null : () => _go(_AuthPanel.phoneLogin),
        ),
        const SizedBox(height: AppTokens.spaceSm),
        InkOutlineButton(
          label: widget.t('googleLogin'),
          backgroundColor: AppTokens.googleButton,
          foregroundColor: AppTokens.ink,
          icon: const Icon(Icons.g_mobiledata, size: 28),
          enabled: !_busy,
          onPressed: _busy ? null : _startGoogleSignIn,
        ),
        const SizedBox(height: AppTokens.spaceSm),
        InkOutlineButton(
          label: widget.t('continueAsGuest'),
          backgroundColor: AppTokens.guestButton,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.auto_awesome),
          onPressed: _busy ? null : () => _go(_AuthPanel.guest),
        ),
        const SizedBox(height: AppTokens.spaceMd),
        TextButton(
          onPressed: _busy ? null : () => _go(_AuthPanel.signUpHub),
          child: Text(
            widget.t('signUpLink'),
            style: const TextStyle(
              decoration: TextDecoration.underline,
              fontWeight: FontWeight.w600,
              color: AppTokens.ink,
            ),
          ),
        ),
      ],
    );
  }

  Widget _signUpHub() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(widget.t('signUpTitle'), hint: widget.t('signUpHint')),
        const SizedBox(height: AppTokens.spaceLg),
        InkOutlineButton(
          label: widget.t('emailSignUp'),
          backgroundColor: AppTokens.emailButton,
          icon: const Icon(Icons.mail_outline),
          onPressed: _busy ? null : () => _go(_AuthPanel.emailSignUp),
        ),
        const SizedBox(height: AppTokens.spaceSm),
        InkOutlineButton(
          label: widget.t('mobilePhoneSignUp'),
          backgroundColor: AppTokens.phoneButton,
          icon: const Icon(Icons.smartphone),
          onPressed: _busy ? null : () => _go(_AuthPanel.phoneSignUp),
        ),
        TextButton(
          onPressed: _busy ? null : () => _go(_AuthPanel.hub),
          child: Text(widget.t('backToLogin')),
        ),
      ],
    );
  }

  Widget _emailLogin() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(widget.t('emailLogin'), hint: widget.t('passwordIdHint')),
        const SizedBox(height: AppTokens.spaceMd),
        TextField(
          controller: _emailController,
          enabled: !_busy,
          keyboardType: TextInputType.emailAddress,
          decoration: YellowOutlineField.decoration(labelText: widget.t('email')),
        ),
        const SizedBox(height: AppTokens.spaceMd),
        _passwordField(
          controller: _passwordController,
          label: widget.t('password'),
          obscure: _obscurePassword,
          onToggle: () => setState(() => _obscurePassword = !_obscurePassword),
        ),
        const SizedBox(height: AppTokens.spaceMd),
        InkOutlineButton(
          label: widget.t('loginAction'),
          backgroundColor: AppTokens.emailButton,
          onPressed: _busy
              ? null
              : () => _run(() async {
                    await widget.authService.signInWithEmail(
                      email: _emailController.text,
                      password: _passwordController.text,
                      localeCode: widget.localeCode,
                    );
                  }),
        ),
        TextButton(
          onPressed: _busy ? null : () => _go(_AuthPanel.hub),
          child: Text(widget.t('backToLogin')),
        ),
      ],
    );
  }

  Widget _phoneLogin() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(
          widget.t('mobilePhoneLogin'),
          hint: widget.t('passwordIdHint'),
        ),
        const SizedBox(height: AppTokens.spaceMd),
        _phoneRow(),
        const SizedBox(height: AppTokens.spaceMd),
        _passwordField(
          controller: _passwordController,
          label: widget.t('password'),
          obscure: _obscurePassword,
          onToggle: () => setState(() => _obscurePassword = !_obscurePassword),
        ),
        const SizedBox(height: AppTokens.spaceMd),
        InkOutlineButton(
          label: widget.t('loginAction'),
          backgroundColor: AppTokens.phoneButton,
          onPressed: _busy
              ? null
              : () => _run(() async {
                    await widget.authService.signInWithPhone(
                      countryCode: _countryController.text,
                      phoneLocal: _phoneController.text,
                      password: _passwordController.text,
                      localeCode: widget.localeCode,
                    );
                  }),
        ),
        TextButton(
          onPressed: _busy ? null : () => _go(_AuthPanel.hub),
          child: Text(widget.t('backToLogin')),
        ),
      ],
    );
  }

  Widget _emailSignUp() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(widget.t('emailSignUp'), hint: widget.t('noEmailVerifyHint')),
        const SizedBox(height: AppTokens.spaceMd),
        TextField(
          controller: _emailController,
          enabled: !_busy,
          keyboardType: TextInputType.emailAddress,
          decoration: YellowOutlineField.decoration(labelText: widget.t('email')),
        ),
        const SizedBox(height: AppTokens.spaceMd),
        _passwordField(
          controller: _passwordController,
          label: widget.t('password'),
          obscure: _obscurePassword,
          onToggle: () => setState(() => _obscurePassword = !_obscurePassword),
        ),
        const SizedBox(height: AppTokens.spaceMd),
        _passwordField(
          controller: _passwordConfirmController,
          label: widget.t('passwordConfirm'),
          obscure: _obscureConfirm,
          onToggle: () => setState(() => _obscureConfirm = !_obscureConfirm),
        ),
        const SizedBox(height: AppTokens.spaceMd),
        InkOutlineButton(
          label: widget.t('signUpAction'),
          backgroundColor: AppTokens.emailButton,
          onPressed: _busy
              ? null
              : () => _run(() async {
                    _assertPasswordMatch();
                    await widget.authService.signUpWithEmail(
                      email: _emailController.text,
                      password: _passwordController.text,
                      localeCode: widget.localeCode,
                    );
                  }),
        ),
        TextButton(
          onPressed: _busy ? null : () => _go(_AuthPanel.signUpHub),
          child: Text(widget.t('backToSignUp')),
        ),
      ],
    );
  }

  Widget _phoneSignUp() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(
          widget.t('mobilePhoneSignUp'),
          hint: widget.t('noSmsVerifyHint'),
        ),
        const SizedBox(height: AppTokens.spaceMd),
        _phoneRow(),
        const SizedBox(height: AppTokens.spaceMd),
        _passwordField(
          controller: _passwordController,
          label: widget.t('password'),
          obscure: _obscurePassword,
          onToggle: () => setState(() => _obscurePassword = !_obscurePassword),
        ),
        const SizedBox(height: AppTokens.spaceMd),
        _passwordField(
          controller: _passwordConfirmController,
          label: widget.t('passwordConfirm'),
          obscure: _obscureConfirm,
          onToggle: () => setState(() => _obscureConfirm = !_obscureConfirm),
        ),
        const SizedBox(height: AppTokens.spaceMd),
        InkOutlineButton(
          label: widget.t('signUpAction'),
          backgroundColor: AppTokens.phoneButton,
          onPressed: _busy
              ? null
              : () => _run(() async {
                    _assertPasswordMatch();
                    await widget.authService.signUpWithPhone(
                      countryCode: _countryController.text,
                      phoneLocal: _phoneController.text,
                      password: _passwordController.text,
                      localeCode: widget.localeCode,
                    );
                  }),
        ),
        TextButton(
          onPressed: _busy ? null : () => _go(_AuthPanel.signUpHub),
          child: Text(widget.t('backToSignUp')),
        ),
      ],
    );
  }

  Widget _guestPanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(widget.t('guestLogin')),
        const SizedBox(height: AppTokens.spaceMd),
        Material(
          color: AppTokens.warning.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          child: Padding(
            padding: const EdgeInsets.all(AppTokens.spaceMd),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.t('authGuestNotice'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(widget.t('guestFullAccessNote')),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppTokens.spaceMd),
        TextField(
          controller: _nicknameController,
          enabled: !_busy,
          decoration: YellowOutlineField.decoration(
            labelText: widget.t('guestNickname'),
          ),
        ),
        const SizedBox(height: AppTokens.spaceMd),
        InkOutlineButton(
          label: widget.t('continueAsGuest'),
          backgroundColor: AppTokens.guestButton,
          foregroundColor: Colors.white,
          onPressed: _busy
              ? null
              : () => _run(() async {
                    await widget.authService.signInAsGuest(
                      nickname: _nicknameController.text,
                      localeCode: widget.localeCode,
                    );
                  }),
        ),
        TextButton(
          onPressed: _busy ? null : () => _go(_AuthPanel.hub),
          child: Text(widget.t('backToLogin')),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final kind = AppBreakpoints.ofContext(context);
    final panel = switch (_panel) {
      _AuthPanel.hub => _hub(),
      _AuthPanel.emailLogin => _emailLogin(),
      _AuthPanel.phoneLogin => _phoneLogin(),
      _AuthPanel.guest => _guestPanel(),
      _AuthPanel.signUpHub => _signUpHub(),
      _AuthPanel.emailSignUp => _emailSignUp(),
      _AuthPanel.phoneSignUp => _phoneSignUp(),
    };

    final card = Container(
      constraints: const BoxConstraints(maxWidth: AppTokens.maxLoginCardWidth),
      margin: EdgeInsets.symmetric(
        horizontal: kind == AppLayoutKind.mobilePortrait ? 16 : 24,
        vertical: kind == AppLayoutKind.mobilePortrait ? 24 : 32,
      ),
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppTokens.radiusXl),
        border: Border.all(color: AppTokens.ink, width: AppTokens.inkBorder),
        boxShadow: [
          BoxShadow(
            color: AppTokens.ink.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          panel,
          if (_error != null) ...[
            const SizedBox(height: AppTokens.spaceMd),
            Text(_error!, style: const TextStyle(color: AppTokens.error)),
          ],
          if (_busy) ...[
            const SizedBox(height: AppTokens.spaceMd),
            const Center(child: CircularProgressIndicator()),
          ],
          const SizedBox(height: AppTokens.spaceLg),
          Center(
            child: LocaleToggle(
              localeCode: widget.localeCode,
              onSelected: widget.onLocaleSelected,
              style: LocaleToggleStyle.full,
            ),
          ),
        ],
      ),
    );

    return LoginCanvas(
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                vertical: kind == AppLayoutKind.desktop ? 48 : 16,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight - 32),
                child: Center(child: card),
              ),
            );
          },
        ),
      ),
    );
  }
}
