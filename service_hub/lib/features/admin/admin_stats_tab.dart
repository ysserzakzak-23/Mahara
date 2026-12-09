import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/theme/admin_theme.dart';
import '../../core/utils/error_text.dart';
import 'data/admin_models.dart';
import 'data/admin_service.dart';

/// «الإحصائيات»: the platform's numbers as cards and charts (fl_chart).
///
/// Every figure comes from GET /admin/stats — nothing is computed twice or
/// invented here; the charts only draw what [PlatformStats] already holds.
class AdminStatsTab extends StatefulWidget {
  const AdminStatsTab({super.key, required this.admin});

  final AdminService admin;

  @override
  State<AdminStatsTab> createState() => _AdminStatsTabState();
}

class _AdminStatsTabState extends State<AdminStatsTab> {
  late Future<PlatformStats> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.admin.stats();
  }

  Future<void> _reload() async {
    final future = widget.admin.stats();
    setState(() => _future = future);
    await future.then<void>((_) {}, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PlatformStats>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                Padding(
                  padding: const EdgeInsets.all(40),
                  child: Column(
                    children: [
                      Text(errorText(snapshot.error), textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: _reload,
                        child: const Text('إعادة المحاولة'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        final s = snapshot.data!;
        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              _KpiGrid(stats: s),
              const SizedBox(height: 16),
              _OverviewBarChart(stats: s),
              const SizedBox(height: 16),
              _AppointmentsDonut(stats: s),
              const SizedBox(height: 16),
              _RatingCard(stats: s),
            ],
          ),
        );
      },
    );
  }
}

/// A card in the console's style: dark surface, thin grey border.
class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.title});

  final Widget child;
  final String? title;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AdminColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AdminColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Text(
              title!,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: AdminColors.text,
              ),
            ),
            const SizedBox(height: 14),
          ],
          child,
        ],
      ),
    );
  }
}

class _KpiGrid extends StatelessWidget {
  const _KpiGrid({required this.stats});

  final PlatformStats stats;

  @override
  Widget build(BuildContext context) {
    final tiles = <(String, String, IconData)>[
      ('إجمالي المستخدمين', '${stats.totalUsers}', Icons.group_outlined),
      ('مزوّدو الخدمة', '${stats.totalProviders}', Icons.handyman_outlined),
      ('الخدمات النشطة', '${stats.activeServices}', Icons.work_outline),
      ('التقييمات', '${stats.totalReviews}', Icons.star_outline),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        // Two per row on a phone, four on a wide screen.
        final perRow = constraints.maxWidth >= 620 ? 4 : 2;
        const gap = 12.0;
        final width =
            (constraints.maxWidth - gap * (perRow - 1)) / perRow;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final t in tiles)
              SizedBox(width: width, child: _KpiTile(label: t.$1, value: t.$2, icon: t.$3)),
          ],
        );
      },
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({required this.label, required this.value, required this.icon});

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      decoration: BoxDecoration(
        color: AdminColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AdminColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AdminColors.redDeep.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 16, color: AdminColors.redSoft),
              ),
              const Spacer(),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: AdminColors.text,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: AdminColors.muted),
          ),
        ],
      ),
    );
  }
}

class _OverviewBarChart extends StatelessWidget {
  const _OverviewBarChart({required this.stats});

  final PlatformStats stats;

  @override
  Widget build(BuildContext context) {
    // Short axis words, deliberately different from the card labels above
    // so nothing is written on this screen twice.
    final bars = <(String, int)>[
      ('مستخدمون', stats.totalUsers),
      ('مزوّدون', stats.totalProviders),
      ('خدمات', stats.activeServices),
      ('مواعيد', stats.totalAppointments),
      ('تقييمات', stats.totalReviews),
    ];
    final highest = bars.map((b) => b.$2).fold<int>(0, (a, b) => a > b ? a : b);
    // A flat zero everywhere would collapse the chart; keep an axis anyway.
    final maxY = (highest == 0 ? 1 : highest) * 1.25;

    return _Panel(
      title: 'نظرة عامة على التطبيق',
      child: SizedBox(
        height: 190,
        child: BarChart(
          key: const Key('admin-overview-bars'),
          BarChartData(
            maxY: maxY,
            alignment: BarChartAlignment.spaceAround,
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: maxY / 4,
              getDrawingHorizontalLine: (_) =>
                  const FlLine(color: AdminColors.line, strokeWidth: 1),
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 30,
                  getTitlesWidget: (value, _) {
                    final i = value.toInt();
                    if (i < 0 || i >= bars.length) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        bars[i].$1,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AdminColors.muted,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => AdminColors.elevated,
                getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                  '${bars[group.x].$1}\n${rod.toY.toInt()}',
                  const TextStyle(color: AdminColors.text, fontSize: 12),
                ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < bars.length; i++)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: bars[i].$2.toDouble(),
                      width: 18,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(6),
                      ),
                      gradient: const LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [AdminColors.redDeep, AdminColors.red],
                      ),
                      backDrawRodData: BackgroundBarChartRodData(
                        show: true,
                        toY: maxY,
                        color: AdminColors.elevated,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppointmentsDonut extends StatelessWidget {
  const _AppointmentsDonut({required this.stats});

  final PlatformStats stats;

  @override
  Widget build(BuildContext context) {
    final total = stats.totalAppointments;
    final done = stats.completedAppointments;
    // Never negative, even if the two counters disagree for a moment.
    final rest = total - done < 0 ? 0 : total - done;
    final donePercent = total == 0 ? 0 : (done * 100 / total).round();

    return _Panel(
      title: 'المواعيد',
      child: Row(
        children: [
          SizedBox(
            height: 150,
            width: 150,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  key: const Key('admin-appointments-donut'),
                  PieChartData(
                    startDegreeOffset: -90,
                    sectionsSpace: 2,
                    centerSpaceRadius: 42,
                    sections: total == 0
                        ? [
                            PieChartSectionData(
                              value: 1,
                              color: AdminColors.elevated,
                              radius: 22,
                              showTitle: false,
                            ),
                          ]
                        : [
                            PieChartSectionData(
                              value: done.toDouble(),
                              color: AdminColors.red,
                              radius: 22,
                              showTitle: false,
                            ),
                            PieChartSectionData(
                              value: rest.toDouble(),
                              color: AdminColors.elevated,
                              radius: 22,
                              showTitle: false,
                            ),
                          ],
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$donePercent%',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AdminColors.text,
                      ),
                    ),
                    const Text(
                      'مكتملة',
                      style: TextStyle(fontSize: 11, color: AdminColors.muted),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _LegendRow(
                  color: AdminColors.red,
                  label: 'المواعيد المكتملة',
                  value: '$done',
                ),
                const SizedBox(height: 12),
                _LegendRow(
                  color: AdminColors.elevated,
                  label: 'قيد التنفيذ أو ملغاة',
                  value: '$rest',
                ),
                const SizedBox(height: 12),
                _LegendRow(
                  color: AdminColors.muted,
                  label: 'الإجمالي',
                  value: '$total',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({
    required this.color,
    required this.label,
    required this.value,
  });

  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: AdminColors.muted),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: AdminColors.text,
          ),
        ),
      ],
    );
  }
}

class _RatingCard extends StatelessWidget {
  const _RatingCard({required this.stats});

  final PlatformStats stats;

  @override
  Widget build(BuildContext context) {
    final rating = stats.averagePlatformRating;
    return _Panel(
      title: 'متوسط التقييم',
      child: Row(
        children: [
          Text(
            rating.toStringAsFixed(2),
            style: const TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.bold,
              color: AdminColors.text,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    for (var i = 1; i <= 5; i++)
                      Icon(
                        rating >= i
                            ? Icons.star_rounded
                            : (rating >= i - 0.5
                                  ? Icons.star_half_rounded
                                  : Icons.star_outline_rounded),
                        size: 20,
                        color: AdminColors.red,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: (rating / 5).clamp(0.0, 1.0),
                    minHeight: 8,
                    backgroundColor: AdminColors.elevated,
                    valueColor: const AlwaysStoppedAnimation(AdminColors.red),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
