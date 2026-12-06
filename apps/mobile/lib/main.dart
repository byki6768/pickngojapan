import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/supabase_config.dart';
import 'models/tokyo_area.dart';
import 'screens/area_picker_screen.dart';
import 'screens/auth_screen.dart';
import 'screens/event_list_screen.dart';
import 'screens/route_planner_screen.dart';
import 'services/area_service.dart';
import 'services/auth_service.dart';
import 'services/event_service.dart';
import 'theme/app_theme.dart';
import 'widgets/language_menu.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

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

enum _AppStep { auth, areaPicker, eventList }

class _PickNGoTokyoAppState extends State<PickNGoTokyoApp> {
  String _localeCode = 'ja';
  Map<String, String> _strings = const {};
  _AppStep _step = _AppStep.auth;
  TokyoArea? _selectedArea;
  DateTime? _startDate;
  DateTime? _endDate;

  late final AuthService _authService;
  late final AreaService _areaService;
  late final EventService _eventService;

  @override
  void initState() {
    super.initState();
    if (widget.supabaseReady) {
      _authService = AuthService();
      _areaService = AreaService();
      _eventService = EventService();
      if (Supabase.instance.client.auth.currentSession != null) {
        _step = _AppStep.areaPicker;
      }
    }
    _loadLocale(_localeCode);
  }

  Future<void> _loadLocale(String code) async {
    final raw = await rootBundle.loadString('assets/l10n/$code.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    setState(() {
      _localeCode = code;
      _strings = decoded.map((key, value) => MapEntry(key, value.toString()));
    });
  }

  String t(String key) => _strings[key] ?? key;

  Future<void> _signOut() async {
    await _authService.signOut();
    setState(() {
      _step = _AppStep.auth;
      _selectedArea = null;
      _startDate = null;
      _endDate = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = widget.supabaseReady && _step != _AppStep.auth;

    return MaterialApp(
      title: t('appName'),
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      locale: Locale(_localeCode),
      home: Scaffold(
        appBar: AppBar(
          title: Text(t('appName')),
          actions: [
            LanguageMenu(
              localeCode: _localeCode,
              tooltip: t('languageToggle'),
              onSelected: _loadLocale,
            ),
            if (signedIn)
              IconButton(
                tooltip: t('signOut'),
                onPressed: _signOut,
                icon: const Icon(Icons.logout),
              ),
          ],
        ),
        body: !widget.supabaseReady
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Text(t('supabaseKeyMissing')),
              )
            : switch (_step) {
                _AppStep.auth => AuthScreen(
                    t: t,
                    localeCode: _localeCode,
                    authService: _authService,
                    onAuthenticated: () => setState(() => _step = _AppStep.areaPicker),
                  ),
                _AppStep.areaPicker => AreaPickerScreen(
                    t: t,
                    localeCode: _localeCode,
                    areaService: _areaService,
                    onPickNGo: (result) {
                      setState(() {
                        _selectedArea = result.area;
                        _startDate = result.startDate;
                        _endDate = result.endDate;
                        _step = _AppStep.eventList;
                      });
                    },
                  ),
                _AppStep.eventList => Builder(
                    builder: (context) {
                      return EventListScreen(
                        t: t,
                        localeCode: _localeCode,
                        area: _selectedArea!,
                        startDate: _startDate!,
                        endDate: _endDate!,
                        eventService: _eventService,
                        onGoToAnotherCity: () =>
                            setState(() => _step = _AppStep.areaPicker),
                        onPlanVisitSchedule: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => RoutePlannerScreen(
                                t: t,
                                localeCode: _localeCode,
                                area: _selectedArea!,
                                initialStart: _startDate!,
                                initialEnd: _endDate!,
                                eventService: _eventService,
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
  }
}
