import 'package:flutter/material.dart';

/// 8-step Source Onboarding Wizard (Phase 3 scaffold).
/// Does NOT auto-approve sources. Final step stays PENDING until a human decides.
class SourceOnboardingWizardScreen extends StatefulWidget {
  const SourceOnboardingWizardScreen({super.key, required this.t});

  final String Function(String key) t;

  @override
  State<SourceOnboardingWizardScreen> createState() =>
      _SourceOnboardingWizardScreenState();
}

class _SourceOnboardingWizardScreenState
    extends State<SourceOnboardingWizardScreen> {
  static const steps = <String>[
    'Enter source URL',
    'SSRF + robots.txt safety scan',
    'Detect connector type',
    'Review terms / allowed fields',
    'Test fetch + sample preview',
    'Set cadence / rate limit',
    'Save regression fixture',
    'Human approval (PENDING → APPROVED)',
  ];

  int _index = 0;
  final _urlController = TextEditingController();
  String _permissionStatus = 'PENDING';

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _index == steps.length - 1;
    return Scaffold(
      appBar: AppBar(title: Text(widget.t('sourcesPending'))),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Step ${_index + 1} / ${steps.length}'),
            const SizedBox(height: 8),
            Text(steps[_index], style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            if (_index == 0)
              TextField(
                controller: _urlController,
                decoration: const InputDecoration(
                  labelText: 'Official source URL',
                  border: OutlineInputBorder(),
                ),
              ),
            if (_index == 3)
              const Text(
                'Reachability is not permission. Keep status PENDING until reviewed.',
              ),
            if (isLast) ...[
              Text('Current permission_status: $_permissionStatus'),
              const SizedBox(height: 8),
              const Text(
                'Agents must not set APPROVED. A human reviewer decides.',
              ),
            ],
            const Spacer(),
            Row(
              children: [
                if (_index > 0)
                  OutlinedButton(
                    onPressed: () => setState(() => _index -= 1),
                    child: const Text('Back'),
                  ),
                const Spacer(),
                FilledButton(
                  onPressed: () {
                    if (!isLast) {
                      setState(() => _index += 1);
                      return;
                    }
                    // Explicitly keep PENDING on finish in this scaffold.
                    setState(() => _permissionStatus = 'PENDING');
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Saved as PENDING. Awaiting human approval.',
                        ),
                      ),
                    );
                  },
                  child: Text(isLast ? 'Finish (keep PENDING)' : 'Next'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
