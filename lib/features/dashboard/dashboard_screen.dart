// lib/features/dashboard/dashboard_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/health_data.dart';
import '../../core/services/providers.dart';
import '../../core/utils/decimation.dart';
import '../../presentation/widgets/interactive_chart.dart';
import '../permissions/permissions_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Static scaffold — never rebuilds itself
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const _AppBarTitle(),
        actions: const [_AppBarActions()],
      ),
      body: const _DashboardBody(),
    );
  }
}

// Only rebuilds when simEnabled changes
class _AppBarTitle extends ConsumerWidget {
  const _AppBarTitle();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final simEnabled = ref.watch(simEnabledProvider);
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: simEnabled ? Colors.orange : Colors.green,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: (simEnabled ? Colors.orange : Colors.green)
                    .withOpacity(0.6),
                blurRadius: 6,
                spreadRadius: 2,
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Text(
          simEnabled ? 'Health Dashboard (SIM)' : 'Health Dashboard',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
      ],
    );
  }
}

class _AppBarActions extends ConsumerWidget {
  const _AppBarActions();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final permState = ref.watch(permissionStateProvider);
    final simEnabled = ref.watch(simEnabledProvider);
    final hrSmoothing = ref.watch(hrSmoothingProvider);
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!permState.allGranted && !simEnabled)
          IconButton(
            icon: const Icon(Icons.health_and_safety_outlined,
                color: Colors.orange),
            tooltip: 'Permissions needed',
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const PermissionsScreen())),
          ),
        IconButton(
          icon: Icon(Icons.auto_fix_high_rounded,
              color: hrSmoothing ? theme.colorScheme.primary : null),
          tooltip: hrSmoothing
              ? 'Disable HR smoothing'
              : 'Enable HR smoothing (MA5)',
          onPressed: () =>
              ref.read(hrSmoothingProvider.notifier).state = !hrSmoothing,
        ),
        IconButton(
          icon: const Icon(Icons.settings_rounded),
          onPressed: () => _showSettings(context, ref),
        ),
      ],
    );
  }

  void _showSettings(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => ProviderScope(
        parent: ProviderScope.containerOf(context),
        child: const _SettingsSheet(),
      ),
    );
  }
}

class _DashboardBody extends ConsumerWidget {
  const _DashboardBody();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isLoading =
        ref.watch(dashboardProvider.select((s) => s.isLoading));
    final permState = ref.watch(permissionStateProvider);
    final simEnabled = ref.watch(simEnabledProvider);

    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(dashboardProvider),
      child: CustomScrollView(
        slivers: [
          if (!permState.allGranted && !simEnabled)
            SliverToBoxAdapter(
              child: _PermissionBanner(
                onGrant: () => Navigator.push(context,
                    MaterialPageRoute(
                        builder: (_) => const PermissionsScreen())),
              ),
            ),
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
            sliver: SliverToBoxAdapter(child: _MetricCards()),
          ),
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
            sliver: SliverToBoxAdapter(child: _StepsChartCard()),
          ),
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
            sliver: SliverToBoxAdapter(child: _HrChartCard()),
          ),
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 16),
            sliver: SliverToBoxAdapter(child: _PerfHudWidget()),
          ),
        ],
      ),
    );
  }
}

// Only rebuilds when steps or HR values change
class _MetricCards extends ConsumerWidget {
  const _MetricCards();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final steps =
        ref.watch(dashboardProvider.select((s) => s.totalStepsToday));
    final hr =
        ref.watch(dashboardProvider.select((s) => s.currentHeartRate));
    final hrTime =
        ref.watch(dashboardProvider.select((s) => s.lastHeartRateTime));

    return Row(
      children: [
        Expanded(
          child: _MetricCard(
            icon: Icons.directions_walk_rounded,
            label: 'Steps Today',
            value: _formatSteps(steps),
            subtitle: _stepsProgress(steps),
            color: const Color(0xFF4CAF50),
            progress: (steps / 10000).clamp(0, 1).toDouble(),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _MetricCard(
            icon: Icons.favorite_rounded,
            label: 'Heart Rate',
            value: hr != null ? '$hr bpm' : '-- bpm',
            subtitle: hrTime != null ? _formatAge(hrTime) : 'No data',
            color: const Color(0xFFE53935),
            progress: hr != null
                ? ((hr - 40) / (180 - 40)).clamp(0, 1).toDouble()
                : 0,
          ),
        ),
      ],
    );
  }

  String _formatSteps(int steps) =>
      steps >= 1000 ? '${(steps / 1000).toStringAsFixed(1)}k' : '$steps';

  String _stepsProgress(int steps) =>
      '${((steps / 10000) * 100).round()}% of 10k goal';

  String _formatAge(DateTime ts) {
    final diff = DateTime.now().difference(ts);
    if (diff.inSeconds < 60) return '${diff.inSeconds}s ago';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    return '${diff.inHours}h ago';
  }
}

// Only rebuilds when stepsChartData changes
class _StepsChartCard extends ConsumerWidget {
  const _StepsChartCard();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data =
        ref.watch(dashboardProvider.select((s) => s.stepsChartData));
    return _ChartCard(
      title: 'Steps — Last 60 min',
      subtitle: '${data.length} data points',
      child: InteractiveChart(
        type: ChartType.steps,
        data: data,
        primaryColor: const Color(0xFF4CAF50),
      ),
    );
  }
}

// Only rebuilds when heartRateChartData or smoothing changes
class _HrChartCard extends ConsumerWidget {
  const _HrChartCard();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rawData =
        ref.watch(dashboardProvider.select((s) => s.heartRateChartData));
    final hrSmoothing = ref.watch(hrSmoothingProvider);

    final data = hrSmoothing && rawData.isNotEmpty
        ? movingAverage(rawData, 5)
        : rawData;

    return _ChartCard(
      title: 'Heart Rate — Rolling Window',
      subtitle: hrSmoothing
          ? 'MA(5) smoothing · ${data.length} pts'
          : '${data.length} pts (LTTB decimated)',
      child: InteractiveChart(
        type: ChartType.heartRate,
        data: data,
        showSmoothed: hrSmoothing,
        primaryColor: const Color(0xFFE53935),
      ),
    );
  }
}

// Only rebuilds when performanceMonitor emits new metrics
class _PerfHudWidget extends ConsumerWidget {
  const _PerfHudWidget();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metrics = ref.watch(performanceMonitorProvider).metrics;
    return _PerformanceHUD(metrics: metrics);
  }
}

class _MetricCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String subtitle;
  final Color color;
  final double progress;

  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.subtitle,
    required this.color,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withOpacity(0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.2), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              const Spacer(),
              Text(label,
                  style: TextStyle(
                      fontSize: 11,
                      color: theme.colorScheme.onSurface.withOpacity(0.5),
                      fontWeight: FontWeight.w500)),
            ],
          ),
          const SizedBox(height: 12),
          Text(value,
              style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.onSurface,
                  letterSpacing: -0.5)),
          const SizedBox(height: 4),
          Text(subtitle,
              style: TextStyle(
                  fontSize: 11,
                  color: theme.colorScheme.onSurface.withOpacity(0.45))),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: color.withOpacity(0.1),
              valueColor: AlwaysStoppedAnimation(color),
              minHeight: 4,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const _ChartCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 220,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withOpacity(0.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Row(
              children: [
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 14)),
                const Spacer(),
                Text(subtitle,
                    style: TextStyle(
                        fontSize: 10,
                        color:
                            theme.colorScheme.onSurface.withOpacity(0.4))),
              ],
            ),
          ),
          const Expanded(child: SizedBox()),
          Expanded(
            flex: 5,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 0, 8, 8),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

class _PerformanceHUD extends StatelessWidget {
  final PerformanceMetrics metrics;
  const _PerformanceHUD({required this.metrics});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final metOk = metrics.avgBuildTimeMs <= 8.0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: metOk
            ? Colors.green.withOpacity(0.08)
            : Colors.orange.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: metOk
                ? Colors.green.withOpacity(0.2)
                : Colors.orange.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Icon(Icons.speed_rounded,
              size: 14, color: metOk ? Colors.green : Colors.orange),
          const SizedBox(width: 8),
          Text('PERF HUD',
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: metOk ? Colors.green : Colors.orange,
                  letterSpacing: 1.2)),
          const SizedBox(width: 16),
          _HudStat(
              label: 'Build',
              value: '${metrics.avgBuildTimeMs.toStringAsFixed(1)}ms',
              ok: metrics.avgBuildTimeMs <= 8.0),
          const SizedBox(width: 12),
          _HudStat(
              label: 'Paint',
              value: '${metrics.lastPaintTimeMs.toStringAsFixed(1)}ms',
              ok: true),
          const SizedBox(width: 12),
          _HudStat(
              label: 'FPS',
              value: metrics.fpsEstimate.toStringAsFixed(0),
              ok: metrics.fpsEstimate >= 55),
          const SizedBox(width: 12),
          _HudStat(
              label: 'Jank',
              value: metrics.jankFrameCount.toString(),
              ok: metrics.jankFrameCount == 0),
        ],
      ),
    );
  }
}

class _HudStat extends StatelessWidget {
  final String label;
  final String value;
  final bool ok;
  const _HudStat({required this.label, required this.value, required this.ok});

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(value,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: ok ? Colors.green : Colors.red)),
          Text(label,
              style: TextStyle(
                  fontSize: 9,
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withOpacity(0.4))),
        ],
      );
}

class _PermissionBanner extends StatelessWidget {
  final VoidCallback onGrant;
  const _PermissionBanner({required this.onGrant});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.orange.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.orange.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.warning_rounded,
                color: Colors.orange, size: 18),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Health Connect permissions needed for live data.',
                style: TextStyle(color: Colors.orange, fontSize: 12),
              ),
            ),
            TextButton(
              onPressed: onGrant,
              child: const Text('Grant',
                  style: TextStyle(color: Colors.orange)),
            ),
          ],
        ),
      );
}

class _SettingsSheet extends ConsumerWidget {
  const _SettingsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final simEnabled = ref.watch(simEnabledProvider);
    final hrSmoothing = ref.watch(hrSmoothingProvider);

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Settings',
              style:
                  TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          const SizedBox(height: 20),
          SwitchListTile(
            title: const Text('HR Smoothing (MA-5)'),
            subtitle: const Text('Moving average over 5 samples'),
            value: hrSmoothing,
            onChanged: (v) =>
                ref.read(hrSmoothingProvider.notifier).state = v,
          ),
          const Divider(),
          ListTile(
            title: const Text('Permissions'),
            leading: const Icon(Icons.health_and_safety_outlined),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const PermissionsScreen()));
            },
          ),
          const Divider(),
          const Text('DEBUG',
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                  color: Colors.orange)),
          SwitchListTile(
            title: const Text('SimSource (Debug only)'),
            subtitle: const Text(
                'Synthetic data — bypasses Health Connect'),
            value: simEnabled,
            activeColor: Colors.orange,
            onChanged: (v) {
              ref.read(simEnabledProvider.notifier).state = v;
              ref.invalidate(dashboardProvider);
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}

