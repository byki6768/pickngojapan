import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_locale_controller.dart';
import '../services/auth_service.dart';
import '../services/user_data_service.dart';
import '../theme/app_tokens.dart';
import '../widgets/brand_mark.dart';
import '../widgets/ink_outline_button.dart';
import '../widgets/lobby_home_button.dart';
import '../widgets/locale_toggle.dart';
import '../widgets/yellow_outline_field.dart';

class MyPageScreen extends StatefulWidget {
  const MyPageScreen({
    super.key,
    required this.localeController,
    required this.authService,
    required this.onSignOut,
    this.userDataService,
  });

  final AppLocaleController localeController;
  final AuthService authService;
  final Future<void> Function() onSignOut;
  final UserDataService? userDataService;

  @override
  State<MyPageScreen> createState() => _MyPageScreenState();
}

class _MyPageScreenState extends State<MyPageScreen> {
  late final UserDataService _data;
  final _currentPassword = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();

  bool _loadingHistory = true;
  bool _changingPassword = false;
  String? _passwordMessage;
  String? _passwordError;
  List<SearchHistoryItem> _searches = const [];
  List<SavedRouteItem> _routes = const [];

  @override
  void initState() {
    super.initState();
    _data = widget.userDataService ?? UserDataService();
    _loadHistory();
  }

  @override
  void dispose() {
    _currentPassword.dispose();
    _newPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    setState(() => _loadingHistory = true);
    try {
      final searches = await _data.listSearchHistory();
      final routes = await _data.listSavedRoutes();
      if (!mounted) return;
      setState(() {
        _searches = searches;
        _routes = routes;
        _loadingHistory = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingHistory = false);
    }
  }

  Future<void> _changePassword(String Function(String) t) async {
    setState(() {
      _changingPassword = true;
      _passwordError = null;
      _passwordMessage = null;
    });
    try {
      if (_newPassword.text != _confirmPassword.text) {
        throw ArgumentError(t('passwordMismatch'));
      }
      await widget.authService.changePassword(
        currentPassword: _currentPassword.text,
        newPassword: _newPassword.text,
      );
      _currentPassword.clear();
      _newPassword.clear();
      _confirmPassword.clear();
      setState(() => _passwordMessage = t('passwordChanged'));
    } catch (e) {
      setState(() {
        _passwordError = e is ArgumentError
            ? (e.message?.toString() ?? e.toString())
            : t('passwordChangeFailed');
      });
    } finally {
      if (mounted) setState(() => _changingPassword = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.localeController,
      builder: (context, _) {
        final t = widget.localeController.t;
        final localeCode = widget.localeController.code;
        final dateFmt = DateFormat.yMMMd(localeCode);
        final provider = widget.authService.authProviderLabel;
        final canChangePassword = !widget.authService.isGuest &&
            provider != 'google';

        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            leadingWidth: 96,
            leading: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                LobbyHomeButton(
                  tooltip: t('backToLobby'),
                  onPressed: () => LobbyNavigationScope.goHome(context),
                ),
                IconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
            title: Text(t('myPage')),
            actions: [
              LocaleToggle(
                localeCode: localeCode,
                onSelected: widget.localeController.setLocale,
                style: LocaleToggleStyle.compact,
                onPrimary: true,
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(AppTokens.spaceLg),
            children: [
              const BrandMark(compact: true),
              const SizedBox(height: AppTokens.spaceLg),
              Text(t('profileSection'), style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: AppTokens.spaceSm),
              _row(t('displayName'), widget.authService.displayName ?? '—'),
              _row(t('loginId'), widget.authService.loginId ?? '—'),
              _row(t('authProvider'), t('provider_$provider')),
              if (widget.authService.isGuest) ...[
                const SizedBox(height: AppTokens.spaceSm),
                Material(
                  color: AppTokens.warning.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  child: Padding(
                    padding: const EdgeInsets.all(AppTokens.spaceMd),
                    child: Text(t('guestFullAccessNote')),
                  ),
                ),
              ] else ...[
                const SizedBox(height: AppTokens.spaceSm),
                Material(
                  color: AppTokens.aiTeal.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  child: Padding(
                    padding: const EdgeInsets.all(AppTokens.spaceMd),
                    child: Text(t('registeredRetentionNote')),
                  ),
                ),
              ],
              if (canChangePassword) ...[
                const SizedBox(height: AppTokens.spaceLg),
                Text(
                  t('changePassword'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppTokens.spaceSm),
                Text(
                  t('passwordChangeHint'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppTokens.muted,
                      ),
                ),
                const SizedBox(height: AppTokens.spaceSm),
                TextField(
                  controller: _currentPassword,
                  obscureText: true,
                  decoration: YellowOutlineField.decoration(
                    labelText: t('currentPassword'),
                  ),
                ),
                const SizedBox(height: AppTokens.spaceSm),
                TextField(
                  controller: _newPassword,
                  obscureText: true,
                  decoration: YellowOutlineField.decoration(
                    labelText: t('newPassword'),
                  ),
                ),
                const SizedBox(height: AppTokens.spaceSm),
                TextField(
                  controller: _confirmPassword,
                  obscureText: true,
                  decoration: YellowOutlineField.decoration(
                    labelText: t('passwordConfirm'),
                  ),
                ),
                const SizedBox(height: AppTokens.spaceSm),
                InkOutlineButton(
                  label: t('savePassword'),
                  backgroundColor: AppTokens.emailButton,
                  onPressed: _changingPassword ? null : () => _changePassword(t),
                ),
                if (_passwordMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _passwordMessage!,
                      style: const TextStyle(color: AppTokens.success),
                    ),
                  ),
                if (_passwordError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _passwordError!,
                      style: const TextStyle(color: AppTokens.error),
                    ),
                  ),
              ],
              const SizedBox(height: AppTokens.spaceLg),
              Text(
                t('savedRoutesSection'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppTokens.spaceSm),
              if (_loadingHistory)
                const Center(child: CircularProgressIndicator())
              else if (_routes.isEmpty)
                Text(t('noSavedRoutes'), style: const TextStyle(color: AppTokens.muted))
              else
                ..._routes.map((r) {
                  final stopCount = r.routeStops.length;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(
                        '${t('candidate')} ${r.candidateIndex}'
                        '${r.themeProfile == null ? '' : ' · ${r.themeProfile}'}',
                      ),
                      subtitle: Text(
                        '${dateFmt.format(r.startDate)} – ${dateFmt.format(r.endDate)}'
                        ' · $stopCount ${t('stopsCount')}',
                      ),
                    ),
                  );
                }),
              const SizedBox(height: AppTokens.spaceLg),
              Text(
                t('searchHistorySection'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppTokens.spaceSm),
              if (_loadingHistory)
                const SizedBox.shrink()
              else if (_searches.isEmpty)
                Text(
                  t('noSearchHistory'),
                  style: const TextStyle(color: AppTokens.muted),
                )
              else
                ..._searches.map((s) {
                  final areas = s.areaLabels.isNotEmpty
                      ? s.areaLabels.join(' · ')
                      : s.areaCodes.join(' · ');
                  final range = (s.startDate != null && s.endDate != null)
                      ? '${dateFmt.format(s.startDate!)} – ${dateFmt.format(s.endDate!)}'
                      : '—';
                  final interest = (s.interestQuery ?? '').trim();
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(areas, maxLines: 2, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        [
                          range,
                          if (interest.isNotEmpty) interest,
                          dateFmt.format(s.createdAt.toLocal()),
                        ].join(' · '),
                      ),
                    ),
                  );
                }),
              const SizedBox(height: AppTokens.spaceLg),
              Text(t('languageToggle'), style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: AppTokens.spaceSm),
              LocaleToggle(
                localeCode: localeCode,
                onSelected: widget.localeController.setLocale,
                style: LocaleToggleStyle.full,
              ),
              const SizedBox(height: AppTokens.spaceXl),
              InkOutlineButton(
                label: t('signOut'),
                backgroundColor: Colors.white,
                foregroundColor: AppTokens.error,
                icon: const Icon(Icons.logout),
                onPressed: () async {
                  await widget.onSignOut();
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: const TextStyle(color: AppTokens.muted)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
