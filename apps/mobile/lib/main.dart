import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/system_status_screen.dart';

void main() {
  runApp(const PickNGoTokyoApp());
}

class PickNGoTokyoApp extends StatefulWidget {
  const PickNGoTokyoApp({super.key});

  @override
  State<PickNGoTokyoApp> createState() => _PickNGoTokyoAppState();
}

class _PickNGoTokyoAppState extends State<PickNGoTokyoApp> {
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
      home: Scaffold(
        appBar: AppBar(
          title: Text(t('appName')),
          actions: [
            PopupMenuButton<String>(
              tooltip: t('languageToggle'),
              initialValue: _localeCode,
              onSelected: _loadLocale,
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'ja', child: Text('日本語')),
                PopupMenuItem(value: 'en', child: Text('English')),
                PopupMenuItem(value: 'ko', child: Text('한국어')),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Center(child: Text(_localeCode.toUpperCase())),
              ),
            ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t('authGuestNotice')),
              const SizedBox(height: 16),
              Text('${t('pickNGo')} / ${t('letsGo')}'),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SystemStatusScreen(t: t),
                    ),
                  );
                },
                child: const Text('System status'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
