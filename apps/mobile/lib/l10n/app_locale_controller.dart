import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// App UI locale. Default is always Japanese for JP-native testing.
/// EN/KO apply only after the user taps To English / To Korean.
class AppLocaleController extends ChangeNotifier {
  String _code = 'ja';
  Map<String, String> _strings = const {};
  bool _ready = false;

  String get code => _code;
  bool get ready => _ready;

  String t(String key) => _strings[key] ?? key;

  Future<void> ensureLoaded() => setLocale('ja');

  Future<void> setLocale(String next) async {
    if (!const {'ja', 'en', 'ko'}.contains(next)) return;
    final raw = await rootBundle.loadString('assets/l10n/$next.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    _code = next;
    _strings = decoded.map((key, value) => MapEntry(key, value.toString()));
    _ready = true;
    notifyListeners();
  }
}
