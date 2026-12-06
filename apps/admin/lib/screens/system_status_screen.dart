import 'package:flutter/material.dart';

import '../config/supabase_config.dart';

class SystemStatusScreen extends StatelessWidget {
  const SystemStatusScreen({
    super.key,
    required this.t,
    this.activeSources = 0,
    this.pendingSources = 0,
    this.totalEvents = 0,
    this.recentLogs = const <Map<String, String>>[],
  });

  final String Function(String key) t;
  final int activeSources;
  final int pendingSources;
  final int totalEvents;
  final List<Map<String, String>> recentLogs;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('systemStatus'))),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text('${t('appName')} — ${t('systemStatus')}'),
          const SizedBox(height: 12),
          Text('Supabase: ${SupabaseConfig.projectUrl}'),
          Text(
            SupabaseConfig.hasAnonKey
                ? 'Anon key: configured via dart-define'
                : 'Anon key: missing (local only)',
          ),
          const SizedBox(height: 16),
          _metric('Active sources', '$activeSources'),
          _metric(t('sourcesPending'), '$pendingSources'),
          _metric('Total events', '$totalEvents'),
          const SizedBox(height: 16),
          Text('Recent crawl_logs', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (recentLogs.isEmpty)
            const Text('No crawl logs yet (connect DB + run collector).')
          else
            ...recentLogs.map(
              (log) => ListTile(
                dense: true,
                title: Text(log['source'] ?? 'unknown'),
                subtitle: Text(
                  '${log['status'] ?? '-'} · fetched=${log['fetched'] ?? '0'}',
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _metric(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
