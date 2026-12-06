import 'package:flutter/material.dart';

import '../services/auth_service.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    required this.t,
    required this.localeCode,
    required this.authService,
    required this.onAuthenticated,
  });

  final String Function(String key) t;
  final String localeCode;
  final AuthService authService;
  final VoidCallback onAuthenticated;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _nicknameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _nicknameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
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
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(widget.t('appName'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text(widget.t('authGuestNotice')),
        const SizedBox(height: 24),
        TextField(
          controller: _nicknameController,
          enabled: !_busy,
          decoration: InputDecoration(
            labelText: widget.t('guestNickname'),
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _busy
              ? null
              : () => _run(() async {
                    await widget.authService.signInAsGuest(
                      nickname: _nicknameController.text,
                      localeCode: widget.localeCode,
                    );
                  }),
          child: Text(widget.t('continueAsGuest')),
        ),
        const SizedBox(height: 32),
        Text(widget.t('emailLogin'), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        TextField(
          controller: _emailController,
          enabled: !_busy,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(
            labelText: widget.t('email'),
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _passwordController,
          enabled: !_busy,
          obscureText: true,
          decoration: InputDecoration(
            labelText: widget.t('password'),
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: _busy
              ? null
              : () => _run(() async {
                    await widget.authService.signInWithEmail(
                      email: _emailController.text.trim(),
                      password: _passwordController.text,
                    );
                  }),
          child: Text(widget.t('emailLogin')),
        ),
        const SizedBox(height: 12),
        Text(widget.t('googleLoginSoon')),
        Text(widget.t('phoneLoginSoon')),
        if (_error != null) ...[
          const SizedBox(height: 16),
          Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ],
        if (_busy) ...[
          const SizedBox(height: 16),
          const Center(child: CircularProgressIndicator()),
        ],
      ],
    );
  }
}
