import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/source_onboarding_wizard_screen.dart';
import 'screens/system_status_screen.dart';

void main() {
  runApp(const PickNGoAdminApp());
}

class PickNGoAdminApp extends StatefulWidget {
  const PickNGoAdminApp({super.key});

  @override
  State<PickNGoAdminApp> createState() => _PickNGoAdminAppState();
}

class _PickNGoAdminAppState extends State<PickNGoAdminApp> {
  String _localeCode = 'ja';
  Map<String, String> _strings = const {};

  @override
  void initState() {
    super.initState();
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

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: t('appName'),
      debugShowCheckedModeBanner: false,
      locale: Locale(_localeCode),
      home: _AdminHome(
        t: t,
        localeCode: _localeCode,
        onLocaleSelected: _loadLocale,
      ),
    );
  }
}

class _AdminHome extends StatelessWidget {
  const _AdminHome({
    required this.t,
    required this.localeCode,
    required this.onLocaleSelected,
  });

  final String Function(String key) t;
  final String localeCode;
  final Future<void> Function(String code) onLocaleSelected;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(t('appName')),
        actions: [
          PopupMenuButton<String>(
            tooltip: t('languageToggle'),
            initialValue: localeCode,
            onSelected: onLocaleSelected,
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'ja', child: Text('日本語')),
              PopupMenuItem(value: 'en', child: Text('English')),
              PopupMenuItem(value: 'ko', child: Text('한국어')),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(child: Text(localeCode.toUpperCase())),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t('systemStatus')),
            const SizedBox(height: 8),
            Text(t('sourcesPending')),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SystemStatusScreen(t: t),
                  ),
                );
              },
              child: Text(t('systemStatus')),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SourceOnboardingWizardScreen(t: t),
                  ),
                );
              },
              child: Text(t('sourcesPending')),
            ),
          ],
        ),
      ),
    );
  }
}
