// lib/features/debug/debug_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/data/local_database.dart';
import '../../core/services/providers.dart';
import '../../core/utils/salt.dart';

class DebugScreen extends ConsumerWidget {
  const DebugScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final simEnabled = ref.watch(simEnabledProvider);
    final metrics = ref.watch(performanceMonitorProvider).metrics;
    final db = ref.watch(localDatabaseProvider);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('Debug'),
        backgroundColor: Colors.orange.withOpacity(0.1),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SectionHeader(title: 'SimSource'),
          _DebugCard(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Enable SimSource'),
                  subtitle: const Text(
                      'Streams synthetic steps/HR through the same interface as Health Connect'),
                  value: simEnabled,
                  activeColor: Colors.orange,
                  onChanged: (v) {
                    ref.read(simEnabledProvider.notifier).state = v;
                    ref.invalidate(dashboardProvider);
                  },
                ),
                if (simEnabled)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.science_rounded,
                            color: Colors.orange, size: 16),
                        SizedBox(width: 8),
                        Text(
                          'SimSource active — steps every 10s, HR every 5s',
                          style:
                              TextStyle(color: Colors.orange, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SectionHeader(title: 'Test Data'),
          _DebugCard(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.add_chart_rounded),
                  title: const Text('Seed Synthetic Dataset'),
                  subtitle: const Text(
                      'Inserts 60min of deterministic test data for golden/integration tests'),
                  trailing: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.blue,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () async {
                      await db.seedTestData();
                      ref.invalidate(dashboardProvider);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Test data seeded')),
                        );
                      }
                    },
                    child: const Text('Seed'),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.delete_sweep_rounded,
                      color: Colors.red),
                  title: const Text('Clear All Data'),
                  subtitle: const Text('Wipes local database'),
                  trailing: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () async {
                      await db.clearAll();
                      ref.invalidate(dashboardProvider);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Data cleared')),
                        );
                      }
                    },
                    child: const Text('Clear'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SectionHeader(title: 'Performance'),
          _DebugCard(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _MetricRow(
                    label: 'Avg Build Time',
                    value: '${metrics.avgBuildTimeMs.toStringAsFixed(2)} ms',
                    ok: metrics.avgBuildTimeMs <= 8.0,
                    target: '≤ 8ms',
                  ),
                  _MetricRow(
                    label: 'Last Paint Time',
                    value:
                        '${metrics.lastPaintTimeMs.toStringAsFixed(2)} ms',
                    ok: metrics.lastPaintTimeMs <= 16.67,
                    target: '≤ 16.67ms',
                  ),
                  _MetricRow(
                    label: 'FPS Estimate',
                    value: metrics.fpsEstimate.toStringAsFixed(1),
                    ok: metrics.fpsEstimate >= 55,
                    target: '≥ 60 fps',
                  ),
                  _MetricRow(
                    label: 'Jank Frames',
                    value: metrics.jankFrameCount.toString(),
                    ok: metrics.jankFrameCount == 0,
                    target: '0 jank',
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: metrics.meetsTargets
                          ? Colors.green.withOpacity(0.1)
                          : Colors.red.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      metrics.meetsTargets
                          ? '✓ All performance targets met'
                          : '✗ Performance targets not met',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color:
                            metrics.meetsTargets ? Colors.green : Colors.red,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _SectionHeader(title: 'Anti-Plagiarism'),
          _DebugCard(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'SALT = SHA256(packageName:firstGitCommitHash)',
                    style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey),
                  ),
                  const SizedBox(height: 8),
                  SelectableText(
                    AppSalt.value,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: Colors.cyan,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          title.toUpperCase(),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
          ),
        ),
      );
}

class _DebugCard extends StatelessWidget {
  final Widget child;
  const _DebugCard({required this.child});

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context)
              .colorScheme
              .surfaceContainerHighest
              .withOpacity(0.5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: child,
      );
}

class _MetricRow extends StatelessWidget {
  final String label;
  final String value;
  final bool ok;
  final String target;

  const _MetricRow(
      {required this.label,
      required this.value,
      required this.ok,
      required this.target});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(ok ? Icons.check_circle_rounded : Icons.cancel_rounded,
              color: ok ? Colors.green : Colors.red, size: 14),
          const SizedBox(width: 8),
          Expanded(
              child: Text(label,
                  style: const TextStyle(fontSize: 13))),
          Text(value,
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: ok ? Colors.green : Colors.red,
                  fontSize: 13)),
          const SizedBox(width: 8),
          Text('($target)',
              style: TextStyle(
                  fontSize: 10,
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withOpacity(0.4))),
        ],
      ),
    );
  }
}
