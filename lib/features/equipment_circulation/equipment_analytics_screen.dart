import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:societyplay/core/constants/role_permissions.dart';
import 'package:societyplay/core/theme/app_theme.dart';
import 'package:societyplay/core/widgets/app_widgets.dart';
import 'package:societyplay/data/repositories/providers.dart';
import 'package:societyplay/data/services/equipment_analytics_engine.dart';
import 'package:societyplay/features/equipment_circulation/circulation_ui_helpers.dart';

/// Admin analytics dedicated to **GearTrack** (QR-tracked individual items,
/// custody transfers, playing sessions, overnight retentions, damage, and
/// replacement forecasts).
class GearTrackAnalyticsScreen extends ConsumerStatefulWidget {
  const GearTrackAnalyticsScreen({super.key});

  @override
  ConsumerState<GearTrackAnalyticsScreen> createState() =>
      _GearTrackAnalyticsScreenState();
}

class _GearTrackAnalyticsScreenState
    extends ConsumerState<GearTrackAnalyticsScreen> {
  AnalyticsPeriod _period = AnalyticsPeriod.thisMonth;
  String _itemQuery = '';
  String _itemSort = 'most_borrowed';
  int _idleThresholdDays = 30;

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(currentCommunityRoleProvider);
    if (!RolePermissions.canManageEquipment(role)) {
      return Scaffold(
        appBar: AppBar(title: const Text('GearTrack Analytics')),
        body: const EmptyStateWidget(
          icon: Icons.lock_outline,
          title: 'Admin Access Required',
          subtitle:
              'Only society admins, owners, or sports coordinators can view GearTrack Analytics.',
        ),
      );
    }

    final reportAsync = ref.watch(gearTrackAnalyticsProvider(_period));

    return DefaultTabController(
      length: 6,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('GearTrack Analytics'),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Overview'),
              Tab(text: 'Categories'),
              Tab(text: 'Items'),
              Tab(text: 'Custodians'),
              Tab(text: 'Maintenance'),
              Tab(text: 'Forecast'),
            ],
          ),
        ),
        body: AsyncValueWidget<EquipmentAnalyticsReport>(
          value: reportAsync,
          onRetry: () {
            ref.invalidate(trackedEquipmentItemsProvider);
            ref.invalidate(circulationTransactionsProvider);
            ref.invalidate(equipmentSessionsProvider);
          },
          data: (report) => Column(
            children: [
              _PeriodSelectorBar(
                selected: _period,
                onChanged: (p) => setState(() => _period = p),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _GearTrackOverviewTab(report: report),
                    _CategoriesTab(
                      categories: report.categories,
                      includePlayAndDamage: true,
                    ),
                    _TrackedItemsTab(
                      report: report,
                      query: _itemQuery,
                      sortMode: _itemSort,
                      onQueryChanged: (q) => setState(() => _itemQuery = q),
                      onSortChanged: (s) => setState(() => _itemSort = s),
                    ),
                    _ResidentsTab(
                      residents: report.residents,
                      isGearTrack: true,
                    ),
                    _MaintenanceTab(report: report),
                    _ForecastTab(
                      report: report,
                      idleThresholdDays: _idleThresholdDays,
                      onIdleThresholdChanged: (d) =>
                          setState(() => _idleThresholdDays = d),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Admin analytics dedicated to **GearHub** (pooled quantity inventory,
/// reservations, collection/no-show rates, and borrowing demand).
class GearHubAnalyticsScreen extends ConsumerStatefulWidget {
  const GearHubAnalyticsScreen({super.key});

  @override
  ConsumerState<GearHubAnalyticsScreen> createState() =>
      _GearHubAnalyticsScreenState();
}

class _GearHubAnalyticsScreenState
    extends ConsumerState<GearHubAnalyticsScreen> {
  AnalyticsPeriod _period = AnalyticsPeriod.thisMonth;
  String _itemQuery = '';

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(currentCommunityRoleProvider);
    if (!RolePermissions.canManageEquipment(role)) {
      return Scaffold(
        appBar: AppBar(title: const Text('GearHub Analytics')),
        body: const EmptyStateWidget(
          icon: Icons.lock_outline,
          title: 'Admin Access Required',
          subtitle:
              'Only society admins, owners, or sports coordinators can view GearHub Analytics.',
        ),
      );
    }

    final reportAsync = ref.watch(gearHubAnalyticsProvider(_period));

    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('GearHub Analytics'),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Overview'),
              Tab(text: 'Categories'),
              Tab(text: 'Pooled Items'),
              Tab(text: 'Reservations'),
              Tab(text: 'Residents'),
            ],
          ),
        ),
        body: AsyncValueWidget<GearHubAnalyticsReport>(
          value: reportAsync,
          onRetry: () {
            ref.invalidate(equipmentListProvider);
            ref.invalidate(communityEquipmentTransactionsProvider);
          },
          data: (report) => Column(
            children: [
              _PeriodSelectorBar(
                selected: _period,
                onChanged: (p) => setState(() => _period = p),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _GearHubOverviewTab(report: report),
                    _CategoriesTab(
                      categories: report.categories,
                      includePlayAndDamage: false,
                    ),
                    _GearHubItemsTab(
                      items: report.itemStats,
                      query: _itemQuery,
                      onQueryChanged: (q) => setState(() => _itemQuery = q),
                    ),
                    _GearHubReservationsTab(report: report),
                    _ResidentsTab(
                      residents: report.residents,
                      isGearTrack: false,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PeriodSelectorBar extends StatelessWidget {
  const _PeriodSelectorBar({
    required this.selected,
    required this.onChanged,
  });

  final AnalyticsPeriod selected;
  final ValueChanged<AnalyticsPeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Row(
        children: AnalyticsPeriod.values.map((period) {
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(period.label),
              selected: period == selected,
              onSelected: (_) => onChanged(period),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _GearTrackOverviewTab extends StatelessWidget {
  const _GearTrackOverviewTab({required this.report});

  final EquipmentAnalyticsReport report;

  @override
  Widget build(BuildContext context) {
    final o = report.overview;
    final palette = context.palette;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.55,
          children: [
            _StatCard(
              label: 'Tracked Items',
              value: '${o.trackedItemCount}',
              subtitle: 'QR-coded active inventory',
              color: palette.blueText,
              bg: palette.bluePastel,
            ),
            _StatCard(
              label: 'Total Handovers',
              value: '${o.totalBorrowings}',
              subtitle: '${o.uniqueBorrowers} unique custodians',
              color: palette.tealText,
              bg: palette.tealPastel,
            ),
            _StatCard(
              label: 'In Circulation',
              value: '${o.activeUsageCount}',
              subtitle: '${o.pendingTransferCount} pending transfers',
              color: palette.purpleText,
              bg: palette.purplePastel,
            ),
            _StatCard(
              label: 'Overdue Custody',
              value: '${o.overdueCount}',
              subtitle: 'Return rate: ${o.returnRatePercent.toStringAsFixed(0)}%',
              color: o.overdueCount > 0 ? palette.dangerText : palette.greenText,
              bg: o.overdueCount > 0 ? palette.dangerPastel : palette.greenPastel,
            ),
          ],
        ),
        const SizedBox(height: 12),
        SoftCard(
          child: Row(
            children: [
              Expanded(
                child: _MiniMetric(
                  label: 'Active Play',
                  value: '${o.activePlayHours.toStringAsFixed(1)}h',
                ),
              ),
              Expanded(
                child: _MiniMetric(
                  label: 'Custody Time',
                  value: '${o.custodyHours.toStringAsFixed(1)}h',
                ),
              ),
              Expanded(
                child: _MiniMetric(
                  label: 'Overnight',
                  value: '${o.overnightRetentionCount}',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionHeader(
          title: 'Tracked Availability',
          icon: Icons.pie_chart_outline_rounded,
          color: palette.tealText,
          backgroundColor: palette.tealPastel,
        ),
        const SizedBox(height: 8),
        _AvailabilityCard(
          availablePercent: o.availablePercent,
          inUsePercent: o.borrowedPercent,
          otherPercent: o.maintenanceOrOtherPercent,
          isEmpty: o.trackedItemCount == 0,
          inUseLabel: 'Issued / In Use / Transfer',
        ),
        const SizedBox(height: 16),
        SectionHeader(
          title: 'Peak Issuance Days',
          icon: Icons.calendar_today_rounded,
          color: palette.blueText,
          backgroundColor: palette.bluePastel,
        ),
        const SizedBox(height: 8),
        _BarDistributionCard(
          entries: [
            for (var d = 1; d <= 7; d++)
              MapEntry(
                const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d - 1],
                o.borrowingsByWeekday[d] ?? 0,
              ),
          ],
          barColor: palette.blue,
        ),
        const SizedBox(height: 16),
        SectionHeader(
          title: 'Peak Issuance Hours',
          icon: Icons.schedule_rounded,
          color: palette.purpleText,
          backgroundColor: palette.purplePastel,
        ),
        const SizedBox(height: 8),
        _BarDistributionCard(
          entries: [
            for (var h = 6; h <= 22; h += 2)
              MapEntry(
                '${h.toString().padLeft(2, '0')}:00',
                o.borrowingsByHourBucket[h] ?? 0,
              ),
          ],
          barColor: palette.purple,
        ),
        if (o.monthlyTrend.isNotEmpty) ...[
          const SizedBox(height: 16),
          SectionHeader(
            title: 'Monthly Circulation Trend',
            icon: Icons.trending_up_rounded,
            color: palette.tealText,
            backgroundColor: palette.tealPastel,
          ),
          const SizedBox(height: 8),
          _BarDistributionCard(
            entries: o.monthlyTrend
                .map((m) => MapEntry(m.label, m.borrowings))
                .toList(),
            barColor: palette.teal,
          ),
        ],
      ],
    );
  }
}

class _GearHubOverviewTab extends StatelessWidget {
  const _GearHubOverviewTab({required this.report});

  final GearHubAnalyticsReport report;

  @override
  Widget build(BuildContext context) {
    final o = report.overview;
    final palette = context.palette;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.55,
          children: [
            _StatCard(
              label: 'Total Units',
              value: '${o.totalUnits}',
              subtitle: '${o.totalEquipmentTypes} equipment types',
              color: palette.blueText,
              bg: palette.bluePastel,
            ),
            _StatCard(
              label: 'Total Borrowings',
              value: '${o.totalBorrowings}',
              subtitle: '${o.uniqueBorrowers} unique borrowers',
              color: palette.tealText,
              bg: palette.tealPastel,
            ),
            _StatCard(
              label: 'Reservations',
              value: '${o.totalReservations}',
              subtitle:
                  '${o.reservationFulfillmentPercent.toStringAsFixed(0)}% collected',
              color: palette.purpleText,
              bg: palette.purplePastel,
            ),
            _StatCard(
              label: 'Overdue Returns',
              value: '${o.overdueCount}',
              subtitle: 'Return rate: ${o.returnRatePercent.toStringAsFixed(0)}%',
              color: o.overdueCount > 0 ? palette.dangerText : palette.greenText,
              bg: o.overdueCount > 0 ? palette.dangerPastel : palette.greenPastel,
            ),
          ],
        ),
        const SizedBox(height: 12),
        SoftCard(
          child: Row(
            children: [
              Expanded(
                child: _MiniMetric(
                  label: 'Borrow Hours',
                  value: '${o.totalBorrowHours.toStringAsFixed(1)}h',
                ),
              ),
              Expanded(
                child: _MiniMetric(
                  label: 'Avg Duration',
                  value: '${o.averageBorrowHours.toStringAsFixed(1)}h',
                ),
              ),
              Expanded(
                child: _MiniMetric(
                  label: 'No-Shows',
                  value: '${o.expiredOrNoShowCount}',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionHeader(
          title: 'Pool Availability',
          icon: Icons.pie_chart_outline_rounded,
          color: palette.tealText,
          backgroundColor: palette.tealPastel,
        ),
        const SizedBox(height: 8),
        _AvailabilityCard(
          availablePercent: o.availablePercent,
          inUsePercent: o.borrowedPercent,
          otherPercent: o.maintenancePercent,
          isEmpty: o.totalUnits == 0,
          inUseLabel: 'Currently Borrowed',
        ),
        const SizedBox(height: 16),
        SectionHeader(
          title: 'Peak Borrowing Days',
          icon: Icons.calendar_today_rounded,
          color: palette.blueText,
          backgroundColor: palette.bluePastel,
        ),
        const SizedBox(height: 8),
        _BarDistributionCard(
          entries: [
            for (var d = 1; d <= 7; d++)
              MapEntry(
                const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d - 1],
                o.borrowingsByWeekday[d] ?? 0,
              ),
          ],
          barColor: palette.blue,
        ),
        const SizedBox(height: 16),
        SectionHeader(
          title: 'Peak Borrowing Hours',
          icon: Icons.schedule_rounded,
          color: palette.purpleText,
          backgroundColor: palette.purplePastel,
        ),
        const SizedBox(height: 8),
        _BarDistributionCard(
          entries: [
            for (var h = 6; h <= 22; h += 2)
              MapEntry(
                '${h.toString().padLeft(2, '0')}:00',
                o.borrowingsByHourBucket[h] ?? 0,
              ),
          ],
          barColor: palette.purple,
        ),
        if (o.monthlyTrend.isNotEmpty) ...[
          const SizedBox(height: 16),
          SectionHeader(
            title: 'Monthly Borrowing Trend',
            icon: Icons.trending_up_rounded,
            color: palette.tealText,
            backgroundColor: palette.tealPastel,
          ),
          const SizedBox(height: 8),
          _BarDistributionCard(
            entries: o.monthlyTrend
                .map((m) => MapEntry(m.label, m.borrowings))
                .toList(),
            barColor: palette.teal,
          ),
        ],
      ],
    );
  }
}

class _AvailabilityCard extends StatelessWidget {
  const _AvailabilityCard({
    required this.availablePercent,
    required this.inUsePercent,
    required this.otherPercent,
    required this.isEmpty,
    required this.inUseLabel,
  });

  final double availablePercent;
  final double inUsePercent;
  final double otherPercent;
  final bool isEmpty;
  final String inUseLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 14,
              child: Row(
                children: [
                  if (availablePercent > 0)
                    Expanded(
                      flex: availablePercent.round().clamp(1, 100),
                      child: Container(color: palette.green),
                    ),
                  if (inUsePercent > 0)
                    Expanded(
                      flex: inUsePercent.round().clamp(1, 100),
                      child: Container(color: palette.blue),
                    ),
                  if (otherPercent > 0)
                    Expanded(
                      flex: otherPercent.round().clamp(1, 100),
                      child: Container(color: palette.orange),
                    ),
                  if (isEmpty)
                    Expanded(
                      child: Container(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _LegendRow(
            color: palette.green,
            label: 'Available',
            percent: availablePercent,
          ),
          const SizedBox(height: 4),
          _LegendRow(
            color: palette.blue,
            label: inUseLabel,
            percent: inUsePercent,
          ),
          const SizedBox(height: 4),
          _LegendRow(
            color: palette.orange,
            label: 'Maintenance / Other',
            percent: otherPercent,
          ),
        ],
      ),
    );
  }
}

class _CategoriesTab extends StatelessWidget {
  const _CategoriesTab({
    required this.categories,
    required this.includePlayAndDamage,
  });

  final List<CategoryUsageStat> categories;
  final bool includePlayAndDamage;

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) {
      return const EmptyStateWidget(
        icon: Icons.category_outlined,
        title: 'No Category Data Yet',
        subtitle: 'Add equipment and record borrowings to view category trends.',
      );
    }

    final maxBorrow = categories
        .map((c) => c.borrowings)
        .fold<int>(1, (a, b) => a > b ? a : b);
    final palette = context.palette;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Borrowings by Category',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              const SizedBox(height: 12),
              ...categories.map((c) {
                final ratio = maxBorrow == 0 ? 0.0 : c.borrowings / maxBorrow;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              c.categoryName,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                          Text('${c.borrowings} borrows'),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 8,
                          color: palette.blue,
                          backgroundColor: palette.bluePastel,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ...categories.map((c) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SoftCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          c.categoryName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: palette.tealPastel,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${c.activeUnitsNow}/${c.totalUnits} active',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: palette.tealText,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    includePlayAndDamage
                        ? 'Borrowings: ${c.borrowings} • Play hours: ${c.activePlayHours.toStringAsFixed(1)}h • Damage reports: ${c.damageCount} • Demand/unit: ${c.demandRatio.toStringAsFixed(1)}x'
                        : 'Borrowings: ${c.borrowings} • Total units: ${c.totalUnits} • Demand/unit: ${c.demandRatio.toStringAsFixed(1)}x',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _TrackedItemsTab extends StatelessWidget {
  const _TrackedItemsTab({
    required this.report,
    required this.query,
    required this.sortMode,
    required this.onQueryChanged,
    required this.onSortChanged,
  });

  final EquipmentAnalyticsReport report;
  final String query;
  final String sortMode;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<String> onSortChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final q = query.trim().toLowerCase();
    final filtered = report.itemStats.where((s) {
      if (q.isEmpty) return true;
      return s.item.name.toLowerCase().contains(q) ||
          s.item.itemNumber.toLowerCase().contains(q) ||
          s.item.categoryName.toLowerCase().contains(q);
    }).toList();

    switch (sortMode) {
      case 'least_used':
        filtered.sort((a, b) => a.totalHandovers.compareTo(b.totalHandovers));
      case 'utilization':
        filtered.sort(
          (a, b) => b.utilizationPercent.compareTo(a.utilizationPercent),
        );
      default:
        filtered.sort((a, b) => b.totalHandovers.compareTo(a.totalHandovers));
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Filter tracked items...',
                    isDense: true,
                  ),
                  onChanged: onQueryChanged,
                ),
              ),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: sortMode,
                items: const [
                  DropdownMenuItem(
                    value: 'most_borrowed',
                    child: Text('Most Used'),
                  ),
                  DropdownMenuItem(
                    value: 'least_used',
                    child: Text('Least Used'),
                  ),
                  DropdownMenuItem(
                    value: 'utilization',
                    child: Text('Utilization %'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) onSortChanged(v);
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const EmptyStateWidget(
                  icon: Icons.qr_code_2_outlined,
                  title: 'No Matching Items',
                  subtitle: 'Register QR-tracked equipment to view item stats.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (ctx, i) {
                    final s = filtered[i];
                    return SoftCard(
                      padding: const EdgeInsets.all(14),
                      onTap: () => ctx.push('/circulation/item/${s.item.id}'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${s.item.itemNumber} • ${s.item.name}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              TrackedEquipmentStatusBadge(item: s.item),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${s.item.categoryName} • Handovers: ${s.totalHandovers} • Custodians: ${s.uniqueCustodians} • Utilization: ${s.utilizationPercent.toStringAsFixed(0)}%',
                            style: Theme.of(ctx).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Play time: ${s.activePlayHours.toStringAsFixed(1)}h • Custody time: ${s.custodyHours.toStringAsFixed(1)}h • Idle: ${s.idleDays}d',
                            style: TextStyle(
                              fontSize: 12,
                              color: palette.blueText,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _GearHubItemsTab extends StatelessWidget {
  const _GearHubItemsTab({
    required this.items,
    required this.query,
    required this.onQueryChanged,
  });

  final List<GearHubItemStat> items;
  final String query;
  final ValueChanged<String> onQueryChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final q = query.trim().toLowerCase();
    final filtered = items.where((s) {
      if (q.isEmpty) return true;
      return s.item.name.toLowerCase().contains(q) ||
          s.item.category.toLowerCase().contains(q);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Filter pooled equipment...',
              isDense: true,
            ),
            onChanged: onQueryChanged,
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const EmptyStateWidget(
                  icon: Icons.inventory_2_outlined,
                  title: 'No Pooled Items',
                  subtitle: 'Add equipment to GearHub to view item analytics.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (ctx, i) {
                    final s = filtered[i];
                    return SoftCard(
                      padding: const EdgeInsets.all(14),
                      onTap: () => ctx.push('/equipment/${s.item.equipmentId}'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  s.item.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text(
                                '${s.activeBorrowedUnits}/${s.item.totalQuantity} out',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: palette.blueText,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${s.item.category} • Borrows: ${s.borrowCount} • Reservations: ${s.reservationCount} • Expired: ${s.expiredCount}',
                            style: Theme.of(ctx).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Total borrow time: ${s.totalBorrowHours.toStringAsFixed(1)}h • Demand/unit: ${s.demandRatio.toStringAsFixed(1)}x',
                            style: TextStyle(
                              fontSize: 12,
                              color: palette.tealText,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _GearHubReservationsTab extends StatelessWidget {
  const _GearHubReservationsTab({required this.report});

  final GearHubAnalyticsReport report;

  @override
  Widget build(BuildContext context) {
    final o = report.overview;
    final palette = context.palette;
    final highDemand = report.categories.where((c) => c.totalUnits > 0).toList()
      ..sort((a, b) => b.demandRatio.compareTo(a.demandRatio));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.55,
          children: [
            _StatCard(
              label: 'Reservations',
              value: '${o.totalReservations}',
              subtitle: 'Booked slots in period',
              color: palette.blueText,
              bg: palette.bluePastel,
            ),
            _StatCard(
              label: 'Collection Rate',
              value: '${o.reservationFulfillmentPercent.toStringAsFixed(0)}%',
              subtitle: 'Reserved → Collected',
              color: palette.greenText,
              bg: palette.greenPastel,
            ),
            _StatCard(
              label: 'No-Shows / Expired',
              value: '${o.expiredOrNoShowCount}',
              subtitle: 'Missed collection window',
              color: palette.orangeText,
              bg: palette.orangePastel,
            ),
            _StatCard(
              label: 'Cancelled',
              value: '${o.cancelledCount}',
              subtitle: 'Released back to pool',
              color: palette.purpleText,
              bg: palette.purplePastel,
            ),
          ],
        ),
        const SizedBox(height: 16),
        SectionHeader(
          title: 'Category Demand vs Capacity',
          icon: Icons.trending_up_rounded,
          color: palette.tealText,
          backgroundColor: palette.tealPastel,
        ),
        const SizedBox(height: 8),
        if (highDemand.isEmpty)
          const SoftCard(child: Text('No category demand data yet.'))
        else
          ...highDemand.map(
            (c) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SoftCard(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '${c.categoryName} (${c.totalUnits} units)',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      '${c.borrowings} borrows (${c.demandRatio.toStringAsFixed(1)}x/unit)',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: palette.blueText,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ResidentsTab extends StatelessWidget {
  const _ResidentsTab({
    required this.residents,
    required this.isGearTrack,
  });

  final List<ResidentUsageStat> residents;
  final bool isGearTrack;

  @override
  Widget build(BuildContext context) {
    if (residents.isEmpty) {
      return const EmptyStateWidget(
        icon: Icons.people_outline,
        title: 'No Resident Activity',
        subtitle: 'Resident participation metrics appear after borrowings begin.',
      );
    }

    final palette = context.palette;

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: residents.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (ctx, i) {
        final r = residents[i];
        return SoftCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: palette.bluePastel,
                foregroundColor: palette.blueText,
                child: Text(
                  r.displayName.isNotEmpty
                      ? r.displayName[0].toUpperCase()
                      : 'R',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.displayName,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isGearTrack
                          ? 'Handovers: ${r.totalBorrowings} • Top sport: ${r.favoriteCategory} • Custody: ${r.custodyHours.toStringAsFixed(1)}h'
                          : 'Borrows: ${r.totalBorrowings} • Top sport: ${r.favoriteCategory} • Hours: ${r.custodyHours.toStringAsFixed(1)}h',
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
                    if (r.activeCustodyCount > 0 ||
                        r.pendingHandoverCount > 0 ||
                        r.overdueCount > 0)
                      Text(
                        isGearTrack
                            ? 'Holding: ${r.activeCustodyCount} • Pending transfers: ${r.pendingHandoverCount} • Overdue: ${r.overdueCount}'
                            : 'Active borrows: ${r.activeCustodyCount} • Overdue: ${r.overdueCount}',
                        style: TextStyle(
                          fontSize: 12,
                          color: r.overdueCount > 0
                              ? palette.dangerText
                              : palette.tealText,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MaintenanceTab extends StatelessWidget {
  const _MaintenanceTab({required this.report});

  final EquipmentAnalyticsReport report;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final items = report.maintenanceItems;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: 'Damage Reports',
                value: '${report.overview.damageCount}',
                subtitle: 'In selected period',
                color: palette.orangeText,
                bg: palette.orangePastel,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatCard(
                label: 'Retired Items',
                value: '${report.overview.retirementCount}',
                subtitle: 'Discarded / retired',
                color: palette.dangerText,
                bg: palette.dangerPastel,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (items.isEmpty)
          const EmptyStateWidget(
            icon: Icons.build_circle_outlined,
            title: 'No Maintenance Issues',
            subtitle: 'No damaged, maintenance, or retired items in this period.',
          )
        else
          ...items.map(
            (s) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SoftCard(
                padding: const EdgeInsets.all(14),
                onTap: () => context.push('/circulation/item/${s.item.id}'),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${s.item.itemNumber} • ${s.item.name}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${s.item.categoryName} • Condition: ${s.item.condition.label} • Damage reports: ${s.damageCount}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    TrackedEquipmentStatusBadge(item: s.item),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ForecastTab extends StatelessWidget {
  const _ForecastTab({
    required this.report,
    required this.idleThresholdDays,
    required this.onIdleThresholdChanged,
  });

  final EquipmentAnalyticsReport report;
  final int idleThresholdDays;
  final ValueChanged<int> onIdleThresholdChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final idle = report.idleItems(idleThresholdDays);
    final replacements = report.replacementCandidates;
    final highDemand = report.highDemandCategories;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SectionHeader(
          title: 'Replacement Recommendations',
          icon: Icons.autorenew_rounded,
          color: palette.dangerText,
          backgroundColor: palette.dangerPastel,
        ),
        const SizedBox(height: 8),
        if (replacements.isEmpty)
          const SoftCard(
            child: Text('No items currently flagged for replacement.'),
          )
        else
          ...replacements.map(
            (s) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SoftCard(
                padding: const EdgeInsets.all(12),
                onTap: () => context.push('/circulation/item/${s.item.id}'),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${s.item.itemNumber} • ${s.item.name}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            s.replacementReason,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: palette.dangerText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 16),
        SectionHeader(
          title: 'Demand vs Inventory',
          icon: Icons.inventory_2_outlined,
          color: palette.tealText,
          backgroundColor: palette.tealPastel,
        ),
        const SizedBox(height: 8),
        if (highDemand.isEmpty)
          const SoftCard(child: Text('Not enough borrowing data yet.'))
        else
          ...highDemand.take(5).map(
            (c) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SoftCard(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '${c.categoryName} (${c.totalUnits} units)',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      '${c.borrowings} borrows (${c.demandRatio.toStringAsFixed(1)}x/unit)',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: palette.blueText,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 16),
        SectionHeader(
          title: 'Idle Inventory Detection',
          icon: Icons.hourglass_empty_rounded,
          color: palette.orangeText,
          backgroundColor: palette.orangePastel,
        ),
        const SizedBox(height: 8),
        Row(
          children: [30, 60, 90].map((days) {
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text('$days+ days'),
                selected: idleThresholdDays == days,
                onSelected: (_) => onIdleThresholdChanged(days),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 8),
        if (idle.isEmpty)
          SoftCard(
            child: Text(
              'No available items idle for $idleThresholdDays+ days.',
            ),
          )
        else
          ...idle.map(
            (s) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SoftCard(
                padding: const EdgeInsets.all(12),
                onTap: () => context.push('/circulation/item/${s.item.id}'),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '${s.item.itemNumber} • ${s.item.name}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      '${s.idleDays}d idle',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: palette.orangeText,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.color,
    required this.bg,
  });

  final String label;
  final String value;
  final String subtitle;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              subtitle,
              style: TextStyle(fontSize: 10.5, color: color),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({
    required this.color,
    required this.label,
    required this.percent,
  });

  final Color color;
  final String label;
  final double percent;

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
        Expanded(child: Text(label)),
        Text(
          '${percent.toStringAsFixed(0)}%',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _BarDistributionCard extends StatelessWidget {
  const _BarDistributionCard({
    required this.entries,
    required this.barColor,
  });

  final List<MapEntry<String, int>> entries;
  final Color barColor;

  @override
  Widget build(BuildContext context) {
    final maxVal =
        entries.map((e) => e.value).fold<int>(1, (a, b) => a > b ? a : b);

    return SoftCard(
      child: Column(
        children: entries.map((e) {
          final frac = maxVal == 0 ? 0.0 : e.value / maxVal;
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 56,
                  child: Text(
                    e.key,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: frac,
                      minHeight: 8,
                      color: barColor,
                      backgroundColor: barColor.withValues(alpha: 0.14),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 28,
                  child: Text(
                    '${e.value}',
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}
