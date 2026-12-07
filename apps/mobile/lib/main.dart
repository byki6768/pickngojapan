import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/supabase_config.dart';
import 'l10n/app_locale_controller.dart';
import 'layout/breakpoints.dart';
import 'models/tokyo_area.dart';
import 'screens/ai_pick_flow_screen.dart';
import 'screens/area_picker_screen.dart';
import 'screens/auth_screen.dart';
import 'screens/event_list_screen.dart';
import 'screens/event_mode_screen.dart';
import 'screens/intro_screen.dart';
import 'screens/lobby_screen.dart';
import 'screens/my_page_screen.dart';
import 'screens/route_planner_screen.dart';
import 'services/area_service.dart';
import 'services/auth_service.dart';
import 'services/event_service.dart';
import 'services/user_data_service.dart';
import 'theme/app_theme.dart';
import 'theme/app_tokens.dart';
import 'widgets/app_hud_actions.dart';
import 'widgets/lobby_home_button.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ja');
  await initializeDateFormatting('en');
  await initializeDateFormatting('ko');

  var supabaseReady = false;
  if (SupabaseConfig.hasAnonKey) {
    await Supabase.initialize(
      url: SupabaseConfig.projectUrl,
      publishableKey: SupabaseConfig.anonKey,
    );
    supabaseReady = true;
  } else if (kDebugMode) {
    debugPrint(
      'SUPABASE_ANON_KEY missing. Run with --dart-define=SUPABASE_ANON_KEY=...',
    );
  }

  runApp(PickNGoTokyoApp(supabaseReady: supabaseReady));
}

class PickNGoTokyoApp extends StatefulWidget {
  const PickNGoTokyoApp({super.key, this.supabaseReady = false});

  final bool supabaseReady;

  @override
  State<PickNGoTokyoApp> createState() => _PickNGoTokyoAppState();
}

enum _AppStep { intro, auth, lobby, aiPick, areaPicker, eventMode, eventList }

class _PickNGoTokyoAppState extends State<PickNGoTokyoApp> {
  final AppLocaleController _locale = AppLocaleController();
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  _AppStep _step = _AppStep.intro;
  List<TokyoArea> _selectedAreas = const [];
  DateTime? _startDate;
  DateTime? _endDate;
  bool _participatoryOnly = false;
  String _interestQuery = '';
  List<String> _categoryIds = const [];

  late final AuthService _authService;
  late final AreaService _areaService;
  late final EventService _eventService;
  late final UserDataService _userDataService;

  @override
  void initState() {
    super.initState();
    _locale.ensureLoaded();
    if (widget.supabaseReady) {
      _authService = AuthService();
      _areaService = AreaService();
      _eventService = EventService();
      _userDataService = UserDataService();
      // OAuth return / refresh: skip intro when a session already exists.
      if (Supabase.instance.client.auth.currentSession != null) {
        _step = _AppStep.lobby;
        _authService.ensureAppUserRow(localeCode: _locale.code);
      }
      Supabase.instance.client.auth.onAuthStateChange.listen((data) {
        final session = data.session;
        if (session == null) return;
        _authService.ensureAppUserRow(localeCode: _locale.code);
        if (!mounted) return;
        if (_step == _AppStep.auth || _step == _AppStep.intro) {
          setState(() => _step = _AppStep.lobby);
        }
      });
    }
  }

  Future<void> _recordManualSearch({
    required List<TokyoArea> areas,
    required DateTime startDate,
    required DateTime endDate,
    String interestQuery = '',
    List<String> categoryIds = const [],
    bool participatoryOnly = false,
  }) async {
    try {
      await _userDataService.recordSearch(
        areas: areas,
        startDate: startDate,
        endDate: endDate,
        interestQuery: interestQuery,
        categoryIds: categoryIds,
        participatoryOnly: participatoryOnly,
        source: 'manual',
        localeCode: _locale.code,
      );
    } catch (_) {
      // History persistence must not block navigation.
    }
  }

  void _finishIntro() {
    if (!widget.supabaseReady) {
      setState(() => _step = _AppStep.auth);
      return;
    }
    final hasSession =
        Supabase.instance.client.auth.currentSession != null;
    setState(() => _step = hasSession ? _AppStep.lobby : _AppStep.auth);
  }

  @override
  void dispose() {
    _locale.dispose();
    super.dispose();
  }

  Future<void> _signOut() async {
    await _authService.signOut();
    await _locale.setLocale('ja');
    setState(() {
      _step = _AppStep.auth;
      _selectedAreas = const [];
      _startDate = null;
      _endDate = null;
      _interestQuery = '';
      _categoryIds = const [];
    });
  }

  void _goToLobby() {
    _navigatorKey.currentState?.popUntil((route) => route.isFirst);
    setState(() => _step = _AppStep.lobby);
  }

  void _openMyPage(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MyPageScreen(
          localeController: _locale,
          authService: _authService,
          onSignOut: _signOut,
        ),
      ),
    );
  }

  String _layoutLabel(AppLayoutKind kind) {
    switch (kind) {
      case AppLayoutKind.desktop:
        return _locale.t('layoutDesktop');
      case AppLayoutKind.mobileLandscape:
        return _locale.t('layoutLandscape');
      case AppLayoutKind.mobilePortrait:
        return _locale.t('layoutPortrait');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _locale,
      builder: (context, _) {
        final t = _locale.t;
        final localeCode = _locale.code;
        final signedIn = widget.supabaseReady &&
            _step != _AppStep.auth &&
            _step != _AppStep.intro;
        final onAuth = _step == _AppStep.auth;
        final hideChrome =
            onAuth || _step == _AppStep.aiPick || _step == _AppStep.intro;

        return MaterialApp(
          title: t('appName'),
          navigatorKey: _navigatorKey,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(localeCode: localeCode),
          locale: Locale(localeCode),
          builder: (context, child) {
            return LobbyNavigationScope(
              goToLobby: _goToLobby,
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: LayoutBuilder(
            builder: (context, constraints) {
              final kind = AppBreakpoints.of(
                Size(constraints.maxWidth, constraints.maxHeight),
              );
              return Scaffold(
                appBar: hideChrome
                    ? null
                    : AppBar(
                        automaticallyImplyLeading: false,
                        leadingWidth: 48,
                        leading: LobbyHomeButton(
                          tooltip: t('backToLobby'),
                          onPressed: _goToLobby,
                        ),
                        title: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t('appName')),
                            Text(
                              _layoutLabel(kind),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                        actions: [
                          AppHudActions(
                            localeCode: localeCode,
                            onLocaleSelected: _locale.setLocale,
                            myPageLabel: t('myPage'),
                            signOutTooltip: t('signOut'),
                            onMyPage: () => _openMyPage(context),
                            onSignOut: _signOut,
                            leading: signedIn && _authService.isGuest
                                ? Padding(
                                    padding: const EdgeInsets.only(right: 2),
                                    child: Center(
                                      child: Text(
                                        '${t('guestBadge')}'
                                        '${_authService.guestNickname == null || _authService.guestNickname!.isEmpty ? '' : ': ${_authService.guestNickname}'}',
                                        style: const TextStyle(fontSize: 10),
                                      ),
                                    ),
                                  )
                                : null,
                          ),
                        ],
                      ),
                body: ColoredBox(
                  color: onAuth ? AppTokens.loginCanvas : AppTokens.background,
                  child: !widget.supabaseReady
                      ? Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(t('supabaseKeyMissing')),
                        )
                      : switch (_step) {
                          _AppStep.intro => IntroScreen(
                              onFinished: _finishIntro,
                            ),
                          _AppStep.auth => AuthScreen(
                              t: t,
                              localeCode: localeCode,
                              authService: _authService,
                              onLocaleSelected: _locale.setLocale,
                              onAuthenticated: () =>
                                  setState(() => _step = _AppStep.lobby),
                            ),
                          _AppStep.lobby => LobbyScreen(
                              t: t,
                              onAiPickNGo: () {
                                // Dedicated app step (not eventMode) so AI never
                                // skips into the manual event list path. Avoid
                                // named Navigator routes — Flutter web would set
                                // `#/ai-pick-n-go` with no matching route table.
                                setState(() => _step = _AppStep.aiPick);
                              },
                              onMyPickNGo: () {
                                setState(() => _step = _AppStep.areaPicker);
                              },
                            ),
                          _AppStep.aiPick => AiPickFlowScreen(
                              key: const ValueKey('ai-pick-flow'),
                              localeController: _locale,
                              areaService: _areaService,
                              eventService: _eventService,
                              authService: _authService,
                              onSignOut: _signOut,
                              onExitToLobby: () =>
                                  setState(() => _step = _AppStep.lobby),
                            ),
                          _AppStep.areaPicker => AreaPickerScreen(
                              t: t,
                              localeCode: localeCode,
                              areaService: _areaService,
                              onPickNGo: (result) {
                                setState(() {
                                  _selectedAreas = result.areas;
                                  _startDate = result.startDate;
                                  _endDate = result.endDate;
                                  _interestQuery = result.interestQuery;
                                  _categoryIds = result.categoryIds;
                                  _step = _AppStep.eventMode;
                                });
                                _recordManualSearch(
                                  areas: result.areas,
                                  startDate: result.startDate,
                                  endDate: result.endDate,
                                  interestQuery: result.interestQuery,
                                  categoryIds: result.categoryIds,
                                );
                              },
                            ),
                          _AppStep.eventMode => EventModeScreen(
                              t: t,
                              localeCode: localeCode,
                              areas: _selectedAreas,
                              startDate: _startDate!,
                              endDate: _endDate!,
                              onViewAll: () => setState(() {
                                _participatoryOnly = false;
                                _step = _AppStep.eventList;
                              }),
                              onViewParticipatory: () => setState(() {
                                _participatoryOnly = true;
                                _step = _AppStep.eventList;
                              }),
                              onGoToAnotherCity: () =>
                                  setState(() => _step = _AppStep.areaPicker),
                            ),
                          _AppStep.eventList => Builder(
                              builder: (context) {
                                return EventListScreen(
                                  t: t,
                                  localeCode: localeCode,
                                  areas: _selectedAreas,
                                  startDate: _startDate!,
                                  endDate: _endDate!,
                                  eventService: _eventService,
                                  participatoryOnly: _participatoryOnly,
                                  interestQuery: _interestQuery,
                                  categoryIds: _categoryIds,
                                  localeController: _locale,
                                  onBackToMode: () =>
                                      setState(() => _step = _AppStep.eventMode),
                                  onGoToAnotherCity: () =>
                                      setState(() => _step = _AppStep.areaPicker),
                                  onPlanVisitSchedule: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => RoutePlannerScreen(
                                          localeController: _locale,
                                          areas: _selectedAreas,
                                          initialStart: _startDate!,
                                          initialEnd: _endDate!,
                                          eventService: _eventService,
                                          categoryIds: _categoryIds,
                                          interestQuery: _interestQuery,
                                          authService: _authService,
                                          onSignOut: _signOut,
                                        ),
                                      ),
                                    );
                                  },
                                );
                              },
                            ),
                        },
                ),
              );
            },
          ),
        );
      },
    );
  }
}
