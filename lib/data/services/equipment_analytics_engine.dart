import 'package:societyplay/data/models/equipment_circulation_models.dart';
import 'package:societyplay/data/models/pooling_equipment_models.dart';
import 'package:societyplay/data/services/equipment_circulation_engine.dart';

/// Supported reporting windows for Equipment Usage Analytics.
enum AnalyticsPeriod {
  thisMonth('This Month'),
  last30Days('Last 30 Days'),
  last90Days('Last 90 Days'),
  allTime('All Time');

  const AnalyticsPeriod(this.label);
  final String label;

  /// Returns the inclusive start timestamp in local time, or `null` for all-time.
  DateTime? startDate(DateTime now) {
    final local = now.toLocal();
    return switch (this) {
      AnalyticsPeriod.thisMonth => DateTime(local.year, local.month, 1),
      AnalyticsPeriod.last30Days => local.subtract(const Duration(days: 30)),
      AnalyticsPeriod.last90Days => local.subtract(const Duration(days: 90)),
      AnalyticsPeriod.allTime => null,
    };
  }
}

class AnalyticsOverview {
  const AnalyticsOverview({
    required this.totalEquipment,
    required this.trackedItemCount,
    required this.gearHubUnitCount,
    required this.totalBorrowings,
    required this.activeUsageCount,
    required this.overdueCount,
    required this.uniqueBorrowers,
    required this.returnRatePercent,
    required this.custodyHours,
    required this.activePlayHours,
    required this.averageBorrowingHours,
    required this.availablePercent,
    required this.borrowedPercent,
    required this.maintenanceOrOtherPercent,
    required this.damageCount,
    required this.retirementCount,
    this.overnightRetentionCount = 0,
    this.pendingTransferCount = 0,
    required this.borrowingsByWeekday,
    required this.borrowingsByHourBucket,
    required this.monthlyTrend,
  });

  final int totalEquipment;
  final int trackedItemCount;
  final int gearHubUnitCount;
  final int totalBorrowings;
  final int activeUsageCount;
  final int overdueCount;
  final int uniqueBorrowers;
  final double returnRatePercent;
  final double custodyHours;
  final double activePlayHours;
  final double averageBorrowingHours;
  final double availablePercent;
  final double borrowedPercent;
  final double maintenanceOrOtherPercent;
  final int damageCount;
  final int retirementCount;
  final int overnightRetentionCount;
  final int pendingTransferCount;

  /// Weekday index (1 = Monday .. 7 = Sunday) -> borrowing count.
  final Map<int, int> borrowingsByWeekday;

  /// 2-hour bucket start (0, 2, ..., 22) -> borrowing count.
  final Map<int, int> borrowingsByHourBucket;

  /// Chronological monthly trend buckets (`YYYY-MM` label -> count).
  final List<MonthlyUsagePoint> monthlyTrend;
}

class MonthlyUsagePoint {
  const MonthlyUsagePoint({
    required this.monthKey,
    required this.label,
    required this.borrowings,
  });

  final String monthKey;
  final String label;
  final int borrowings;
}

class CategoryUsageStat {
  const CategoryUsageStat({
    required this.categoryName,
    required this.totalUnits,
    required this.activeUnitsNow,
    required this.borrowings,
    required this.activePlayHours,
    required this.damageCount,
    required this.demandRatio,
  });

  final String categoryName;
  final int totalUnits;
  final int activeUnitsNow;
  final int borrowings;
  final double activePlayHours;
  final int damageCount;

  /// Borrowings per available unit in this category during the period.
  final double demandRatio;
}

class ItemUsageStat {
  const ItemUsageStat({
    required this.item,
    required this.totalHandovers,
    required this.issueCount,
    required this.transferCount,
    required this.daysInCirculation,
    required this.uniqueCustodians,
    required this.custodyHours,
    required this.activePlayHours,
    required this.utilizationPercent,
    required this.damageCount,
    required this.firstIssuedAt,
    required this.lastReturnedAt,
    required this.lastBorrowedAt,
    required this.idleDays,
    required this.needsReplacementAttention,
    required this.replacementReason,
  });

  final TrackedEquipmentItem item;
  final int totalHandovers;
  final int issueCount;
  final int transferCount;
  final int daysInCirculation;
  final int uniqueCustodians;
  final double custodyHours;
  final double activePlayHours;
  final double utilizationPercent;
  final int damageCount;
  final DateTime? firstIssuedAt;
  final DateTime? lastReturnedAt;
  final DateTime? lastBorrowedAt;
  final int idleDays;
  final bool needsReplacementAttention;
  final String replacementReason;
}

class ResidentUsageStat {
  const ResidentUsageStat({
    required this.userId,
    required this.displayName,
    required this.totalBorrowings,
    required this.activeCustodyCount,
    required this.pendingHandoverCount,
    required this.overdueCount,
    required this.returnedCount,
    required this.custodyHours,
    required this.favoriteCategory,
  });

  final String userId;
  final String displayName;
  final int totalBorrowings;
  final int activeCustodyCount;
  final int pendingHandoverCount;
  final int overdueCount;
  final int returnedCount;
  final double custodyHours;
  final String favoriteCategory;
}

class EquipmentAnalyticsReport {
  const EquipmentAnalyticsReport({
    required this.period,
    required this.generatedAt,
    required this.overview,
    required this.categories,
    required this.itemStats,
    required this.residents,
    required this.maintenanceItems,
    required this.replacementCandidates,
    required this.highDemandCategories,
  });

  final AnalyticsPeriod period;
  final DateTime generatedAt;
  final AnalyticsOverview overview;
  final List<CategoryUsageStat> categories;
  final List<ItemUsageStat> itemStats;
  final List<ResidentUsageStat> residents;
  final List<ItemUsageStat> maintenanceItems;
  final List<ItemUsageStat> replacementCandidates;
  final List<CategoryUsageStat> highDemandCategories;

  List<ItemUsageStat> idleItems(int minIdleDays) => itemStats
      .where((s) => !s.item.isRetired && s.idleDays >= minIdleDays)
      .toList()
    ..sort((a, b) => b.idleDays.compareTo(a.idleDays));
}

class GearHubOverview {
  const GearHubOverview({
    required this.totalEquipmentTypes,
    required this.totalUnits,
    required this.availableUnits,
    required this.borrowedUnits,
    required this.maintenanceUnits,
    required this.availablePercent,
    required this.borrowedPercent,
    required this.maintenancePercent,
    required this.totalBorrowings,
    required this.totalReservations,
    required this.expiredOrNoShowCount,
    required this.cancelledCount,
    required this.activeBorrowings,
    required this.overdueCount,
    required this.uniqueBorrowers,
    required this.returnRatePercent,
    required this.reservationFulfillmentPercent,
    required this.totalBorrowHours,
    required this.averageBorrowHours,
    required this.borrowingsByWeekday,
    required this.borrowingsByHourBucket,
    required this.monthlyTrend,
  });

  final int totalEquipmentTypes;
  final int totalUnits;
  final int availableUnits;
  final int borrowedUnits;
  final int maintenanceUnits;
  final double availablePercent;
  final double borrowedPercent;
  final double maintenancePercent;
  final int totalBorrowings;
  final int totalReservations;
  final int expiredOrNoShowCount;
  final int cancelledCount;
  final int activeBorrowings;
  final int overdueCount;
  final int uniqueBorrowers;
  final double returnRatePercent;
  final double reservationFulfillmentPercent;
  final double totalBorrowHours;
  final double averageBorrowHours;
  final Map<int, int> borrowingsByWeekday;
  final Map<int, int> borrowingsByHourBucket;
  final List<MonthlyUsagePoint> monthlyTrend;
}

class GearHubItemStat {
  const GearHubItemStat({
    required this.item,
    required this.borrowCount,
    required this.reservationCount,
    required this.expiredCount,
    required this.activeBorrowedUnits,
    required this.totalBorrowHours,
    required this.demandRatio,
  });

  final EquipmentItem item;
  final int borrowCount;
  final int reservationCount;
  final int expiredCount;
  final int activeBorrowedUnits;
  final double totalBorrowHours;
  final double demandRatio;
}

class GearHubAnalyticsReport {
  const GearHubAnalyticsReport({
    required this.period,
    required this.generatedAt,
    required this.overview,
    required this.categories,
    required this.itemStats,
    required this.residents,
  });

  final AnalyticsPeriod period;
  final DateTime generatedAt;
  final GearHubOverview overview;
  final List<CategoryUsageStat> categories;
  final List<GearHubItemStat> itemStats;
  final List<ResidentUsageStat> residents;
}

/// Pure-Dart analytics engine computing society-wide and per-item equipment
/// utilization, custody vs. active play duration, idle detection, and
/// replacement forecasts from immutable transaction and session logs.
class EquipmentAnalyticsEngine {
  EquipmentAnalyticsEngine._();

  static const _monthNames = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static EquipmentAnalyticsReport buildReport({
    required List<TrackedEquipmentItem> trackedItems,
    required List<CirculationTransaction> circulationTxs,
    required List<EquipmentSession> sessions,
    required List<EquipmentItem> gearHubItems,
    required List<EquipmentTransaction> gearHubTxs,
    Map<String, String> memberNames = const {},
    AnalyticsPeriod period = AnalyticsPeriod.thisMonth,
    DateTime? now,
  }) {
    final refNow = (now ?? DateTime.now()).toLocal();
    final periodStart = period.startDate(refNow);

    bool inPeriod(DateTime? dt) {
      if (periodStart == null) return true;
      if (dt == null) return false;
      return !dt.toLocal().isBefore(periodStart);
    }

    final gearHubById = {for (final g in gearHubItems) g.equipmentId: g};

    final periodSessions =
        sessions.where((s) => inPeriod(s.startTime ?? s.createdAt)).toList();
    final periodGearHubTxs = gearHubTxs
        .where((t) => inPeriod(t.borrowedAt ?? t.createdAt ?? t.startAt))
        .toList();

    // 1. Inventory availability counts
    final activeTracked = trackedItems.where((i) => !i.isRetired).toList();
    final trackedAvail = activeTracked
        .where((i) => i.status == TrackedEquipmentStatus.available)
        .length;
    final trackedInUse = activeTracked
        .where(
          (i) =>
              i.status == TrackedEquipmentStatus.issued ||
              i.status == TrackedEquipmentStatus.inUse ||
              i.status == TrackedEquipmentStatus.keptOvernight ||
              i.status == TrackedEquipmentStatus.pendingTransfer,
        )
        .length;
    final trackedMaintOther = activeTracked.length - trackedAvail - trackedInUse;
    final trackedOverdue = activeTracked
        .where((i) => EquipmentCirculationEngine.isItemOverdue(i, now: refNow))
        .length;

    var gearHubTotalUnits = 0;
    var gearHubInUseUnits = 0;
    var gearHubMaintUnits = 0;
    var gearHubOverdue = 0;

    for (final g in gearHubItems) {
      gearHubTotalUnits += g.totalQuantity;
      if (g.isUnderMaintenance) {
        gearHubMaintUnits += g.totalQuantity;
      }
    }
    for (final t in gearHubTxs) {
      if (t.isBorrowed) {
        gearHubInUseUnits += t.quantity;
        if (t.isOverdueAt(refNow)) {
          gearHubOverdue += 1;
        }
      }
    }
    final gearHubAvailUnits = (gearHubTotalUnits - gearHubInUseUnits - gearHubMaintUnits)
        .clamp(0, gearHubTotalUnits);

    final totalUnits = activeTracked.length + gearHubTotalUnits;
    final totalAvailUnits = trackedAvail + gearHubAvailUnits;
    final totalInUseUnits = trackedInUse + gearHubInUseUnits;
    final totalMaintOther = trackedMaintOther + gearHubMaintUnits;

    double pct(int part, int whole) =>
        whole <= 0 ? 0.0 : (part * 100.0 / whole);

    // 2. Per-item session play hours (from EquipmentSession, never inflated by overnight custody)
    final playHoursByItemId = <String, double>{};
    for (final s in periodSessions) {
      final start = s.startTime ?? s.createdAt;
      if (start == null) continue;
      final end = s.endTime ?? refNow;
      final mins = end.difference(start).inMinutes;
      if (mins <= 0) continue;
      final hours = mins / 60.0;
      for (final itemId in s.equipmentItemIds) {
        playHoursByItemId[itemId] = (playHoursByItemId[itemId] ?? 0) + hours;
      }
    }

    // 3. Per-item custody durations & borrowing stats from CirculationTransaction
    final txsByItem = <String, List<CirculationTransaction>>{};
    for (final tx in circulationTxs) {
      txsByItem.putIfAbsent(tx.itemId, () => []).add(tx);
    }

    final itemStats = <ItemUsageStat>[];
    final weekdayCounts = <int, int>{for (var d = 1; d <= 7; d++) d: 0};
    final hourBucketCounts = <int, int>{for (var h = 0; h < 24; h += 2) h: 0};
    final monthCounts = <String, int>{};

    void recordTimeBuckets(DateTime? dt) {
      if (dt == null) return;
      final local = dt.toLocal();
      weekdayCounts[local.weekday] = (weekdayCounts[local.weekday] ?? 0) + 1;
      final bucket = (local.hour ~/ 2) * 2;
      hourBucketCounts[bucket] = (hourBucketCounts[bucket] ?? 0) + 1;
      final mKey = '${local.year}-${local.month.toString().padLeft(2, '0')}';
      monthCounts[mKey] = (monthCounts[mKey] ?? 0) + 1;
    }

    var totalCircBorrowings = 0;
    var totalCircReturns = 0;
    var totalCircCustodyHours = 0.0;
    var totalDamageCount = 0;
    var overnightRetentionCount = 0;
    final uniqueBorrowers = <String>{};

    // Resident accumulators
    final resBorrowings = <String, int>{};
    final resReturned = <String, int>{};
    final resCustodyHours = <String, double>{};
    final resCategoryCounts = <String, Map<String, int>>{};
    final resDisplayNames = <String, String>{};

    void addResidentBorrow(
      String uid,
      String? fallbackName,
      String category,
      double hours, {
      bool returned = false,
    }) {
      if (uid.isEmpty) return;
      uniqueBorrowers.add(uid);
      resBorrowings[uid] = (resBorrowings[uid] ?? 0) + 1;
      if (returned) {
        resReturned[uid] = (resReturned[uid] ?? 0) + 1;
      }
      if (hours > 0) {
        resCustodyHours[uid] = (resCustodyHours[uid] ?? 0) + hours;
      }
      final catMap = resCategoryCounts.putIfAbsent(uid, () => {});
      catMap[category] = (catMap[category] ?? 0) + 1;
      if ((fallbackName ?? '').trim().isNotEmpty) {
        resDisplayNames.putIfAbsent(uid, () => fallbackName!.trim());
      }
    }

    final categoryBorrowings = <String, int>{};
    final categoryPlayHours = <String, double>{};
    final categoryDamage = <String, int>{};

    for (final item in trackedItems) {
      final allItemTxs = [...(txsByItem[item.id] ?? const <CirculationTransaction>[])]
        ..sort((a, b) => (a.createdAt ?? DateTime(1970))
            .compareTo(b.createdAt ?? DateTime(1970)));

      final periodItemTxs = allItemTxs.where((t) => inPeriod(t.createdAt)).toList();

      var issueCount = 0;
      var transferCount = 0;
      var damageCount = 0;
      final custodians = <String>{};
      DateTime? firstIssuedAt;
      DateTime? lastReturnedAt;
      DateTime? lastBorrowedAt;

      // Track custody windows across all transactions, then clip to period
      DateTime? openIssueAt;
      String? openCustodianId;
      String? openCustodianName;
      var itemCustodyHoursPeriod = 0.0;

      for (final tx in allItemTxs) {
        final created = tx.createdAt;
        if (tx.transactionType == CirculationTransactionType.issue) {
          if (firstIssuedAt == null && created != null) firstIssuedAt = created;
          if (created != null) lastBorrowedAt = created;
          if (tx.toUserId != null && tx.toUserId!.isNotEmpty) {
            custodians.add(tx.toUserId!);
          }
          openIssueAt = created;
          openCustodianId = tx.toUserId;
          openCustodianName = tx.toUserName;
        } else if (tx.transactionType ==
            CirculationTransactionType.custodyTransferAccepted) {
          if (tx.toUserId != null && tx.toUserId!.isNotEmpty) {
            custodians.add(tx.toUserId!);
          }
          if (openIssueAt != null && created != null && openCustodianId != null) {
            final hrs = _clippedHours(openIssueAt, created, periodStart, refNow);
            if (inPeriod(openIssueAt)) {
              resCustodyHours[openCustodianId] =
                  (resCustodyHours[openCustodianId] ?? 0) + hrs;
            }
          }
          openIssueAt = created;
          openCustodianId = tx.toUserId;
          openCustodianName = tx.toUserName;
        } else if (tx.transactionType ==
            CirculationTransactionType.returnConfirmed) {
          if (created != null) lastReturnedAt = created;
          if (openIssueAt != null && created != null) {
            final hrs = _clippedHours(openIssueAt, created, periodStart, refNow);
            itemCustodyHoursPeriod += hrs;
            if (openCustodianId != null && openCustodianId.isNotEmpty) {
              resCustodyHours[openCustodianId] =
                  (resCustodyHours[openCustodianId] ?? 0) + hrs;
              if (inPeriod(created)) {
                resReturned[openCustodianId] =
                    (resReturned[openCustodianId] ?? 0) + 1;
              }
            }
          }
          openIssueAt = null;
          openCustodianId = null;
          openCustodianName = null;
        }
      }

      // Still out right now
      if (openIssueAt != null && !item.isRetired) {
        final hrs = _clippedHours(openIssueAt, refNow, periodStart, refNow);
        itemCustodyHoursPeriod += hrs;
        if (openCustodianId != null && openCustodianId.isNotEmpty) {
          resCustodyHours[openCustodianId] =
              (resCustodyHours[openCustodianId] ?? 0) + hrs;
        }
      }

      for (final tx in periodItemTxs) {
        switch (tx.transactionType) {
          case CirculationTransactionType.issue:
            issueCount++;
            totalCircBorrowings++;
            recordTimeBuckets(tx.createdAt);
            categoryBorrowings[item.categoryName] =
                (categoryBorrowings[item.categoryName] ?? 0) + 1;
            if (tx.toUserId != null) {
              addResidentBorrow(
                tx.toUserId!,
                tx.toUserName ?? openCustodianName,
                item.categoryName,
                0,
              );
            }
          case CirculationTransactionType.custodyTransferAccepted:
            transferCount++;
            if (tx.toUserId != null) {
              addResidentBorrow(
                tx.toUserId!,
                tx.toUserName,
                item.categoryName,
                0,
              );
            }
          case CirculationTransactionType.returnConfirmed:
            totalCircReturns++;
          case CirculationTransactionType.damageReported:
            damageCount++;
            totalDamageCount++;
            categoryDamage[item.categoryName] =
                (categoryDamage[item.categoryName] ?? 0) + 1;
          case CirculationTransactionType.overnightRetention:
          case CirculationTransactionType.overnightExtension:
            overnightRetentionCount++;
          default:
            break;
        }
      }

      totalCircCustodyHours += itemCustodyHoursPeriod;

      final playHours = playHoursByItemId[item.id] ?? 0.0;
      categoryPlayHours[item.categoryName] =
          (categoryPlayHours[item.categoryName] ?? 0) + playHours;

      final createdAt = item.createdAt ?? firstIssuedAt ?? refNow;
      final daysInCirc =
          refNow.difference(createdAt.toLocal()).inDays.clamp(1, 36500);

      final availStart = periodStart != null && periodStart.isAfter(createdAt)
          ? periodStart
          : createdAt;
      final totalAvailableHours =
          refNow.difference(availStart.toLocal()).inHours.clamp(1, 1000000);

      final effectiveUseHours =
          playHours > 0 ? playHours : itemCustodyHoursPeriod;
      final utilPct =
          ((effectiveUseHours / totalAvailableHours) * 100).clamp(0.0, 100.0);

      final lastActivity = lastBorrowedAt ?? item.createdAt ?? refNow;
      final idleDays = item.status == TrackedEquipmentStatus.available
          ? refNow.difference(lastActivity.toLocal()).inDays.clamp(0, 36500)
          : 0;

      final needsReplacement = !item.isRetired &&
          (damageCount >= 2 ||
              item.condition == EquipmentCondition.damaged ||
              item.condition == EquipmentCondition.wornOut);

      var replacementReason = '';
      if (damageCount >= 2) {
        replacementReason = '$damageCount damage reports';
      } else if (item.condition == EquipmentCondition.damaged ||
          item.condition == EquipmentCondition.wornOut) {
        replacementReason = 'Condition: ${item.condition.label}';
      }

      itemStats.add(
        ItemUsageStat(
          item: item,
          totalHandovers: issueCount + transferCount,
          issueCount: issueCount,
          transferCount: transferCount,
          daysInCirculation: daysInCirc,
          uniqueCustodians: custodians.length,
          custodyHours: itemCustodyHoursPeriod,
          activePlayHours: playHours,
          utilizationPercent: utilPct,
          damageCount: damageCount,
          firstIssuedAt: firstIssuedAt,
          lastReturnedAt: lastReturnedAt,
          lastBorrowedAt: lastBorrowedAt,
          idleDays: idleDays,
          needsReplacementAttention: needsReplacement,
          replacementReason: replacementReason,
        ),
      );
    }

    // 4. Include GearHub (pooled) transactions
    var gearHubBorrowings = 0;
    var gearHubReturns = 0;
    var gearHubCustodyHours = 0.0;

    for (final tx in periodGearHubTxs) {
      if (tx.isCancelled || tx.isExpired) continue;
      final equip = gearHubById[tx.equipmentId];
      final category = equip?.category ?? 'General Gear';
      final txStart = tx.borrowedAt ?? tx.collectedAt ?? tx.startAt;

      gearHubBorrowings++;
      recordTimeBuckets(txStart);
      categoryBorrowings[category] = (categoryBorrowings[category] ?? 0) + 1;

      final txEnd = tx.returnedAt ?? (tx.isBorrowed ? refNow : tx.endAt);
      final hrs = _clippedHours(txStart, txEnd, periodStart, refNow);
      gearHubCustodyHours += hrs;

      if (tx.isReturned) {
        gearHubReturns++;
      }

      addResidentBorrow(
        tx.userId,
        tx.displayName,
        category,
        hrs,
        returned: tx.isReturned,
      );
    }

    final totalBorrowings = totalCircBorrowings + gearHubBorrowings;
    final totalReturns = totalCircReturns + gearHubReturns;
    final totalCustodyHours = totalCircCustodyHours + gearHubCustodyHours;
    final totalPlayHours =
        playHoursByItemId.values.fold<double>(0, (sum, v) => sum + v);
    final avgDuration =
        totalBorrowings > 0 ? totalCustodyHours / totalBorrowings : 0.0;
    final returnRate = totalBorrowings > 0
        ? ((totalReturns / totalBorrowings) * 100).clamp(0.0, 100.0)
        : 100.0;

    // 5. Category stats (merging Tracked + GearHub units)
    final catUnits = <String, int>{};
    final catActiveNow = <String, int>{};
    for (final i in activeTracked) {
      catUnits[i.categoryName] = (catUnits[i.categoryName] ?? 0) + 1;
      if (i.status == TrackedEquipmentStatus.issued ||
          i.status == TrackedEquipmentStatus.inUse ||
          i.status == TrackedEquipmentStatus.pendingTransfer) {
        catActiveNow[i.categoryName] = (catActiveNow[i.categoryName] ?? 0) + 1;
      }
    }
    for (final g in gearHubItems) {
      catUnits[g.category] = (catUnits[g.category] ?? 0) + g.totalQuantity;
    }
    for (final t in gearHubTxs) {
      if (t.isBorrowed) {
        final cat = gearHubById[t.equipmentId]?.category ?? 'General Gear';
        catActiveNow[cat] = (catActiveNow[cat] ?? 0) + t.quantity;
      }
    }

    final allCategoryNames = <String>{
      ...catUnits.keys,
      ...categoryBorrowings.keys,
      ...categoryDamage.keys,
    };

    final categories = allCategoryNames.map((cat) {
      final units = catUnits[cat] ?? 0;
      final borrows = categoryBorrowings[cat] ?? 0;
      return CategoryUsageStat(
        categoryName: cat,
        totalUnits: units,
        activeUnitsNow: catActiveNow[cat] ?? 0,
        borrowings: borrows,
        activePlayHours: categoryPlayHours[cat] ?? 0.0,
        damageCount: categoryDamage[cat] ?? 0,
        demandRatio: units > 0 ? borrows / units : borrows.toDouble(),
      );
    }).toList()
      ..sort((a, b) => b.borrowings.compareTo(a.borrowings));

    // 6. Resident participation stats
    final activeCustodyByUid = <String, int>{};
    final pendingByUid = <String, int>{};
    final overdueByUid = <String, int>{};

    for (final i in activeTracked) {
      if (i.currentCustodianId != null && i.currentCustodianId!.isNotEmpty) {
        final uid = i.currentCustodianId!;
        activeCustodyByUid[uid] = (activeCustodyByUid[uid] ?? 0) + 1;
        if (EquipmentCirculationEngine.isItemOverdue(i, now: refNow)) {
          overdueByUid[uid] = (overdueByUid[uid] ?? 0) + 1;
        }
      }
      if (i.pendingTransferToUserId != null &&
          i.pendingTransferToUserId!.isNotEmpty) {
        final uid = i.pendingTransferToUserId!;
        pendingByUid[uid] = (pendingByUid[uid] ?? 0) + 1;
      }
    }
    for (final t in gearHubTxs) {
      if (t.isBorrowed) {
        activeCustodyByUid[t.userId] =
            (activeCustodyByUid[t.userId] ?? 0) + t.quantity;
        if (t.isOverdueAt(refNow)) {
          overdueByUid[t.userId] = (overdueByUid[t.userId] ?? 0) + 1;
        }
      }
    }

    final allResidentIds = <String>{
      ...resBorrowings.keys,
      ...activeCustodyByUid.keys,
      ...pendingByUid.keys,
    };

    final residents = allResidentIds.map((uid) {
      final cats = resCategoryCounts[uid] ?? const {};
      var favCat = '—';
      var favCount = -1;
      for (final entry in cats.entries) {
        if (entry.value > favCount) {
          favCount = entry.value;
          favCat = entry.key;
        }
      }
      final name = (memberNames[uid]?.trim().isNotEmpty == true)
          ? memberNames[uid]!.trim()
          : (resDisplayNames[uid] ?? 'Resident');

      return ResidentUsageStat(
        userId: uid,
        displayName: name,
        totalBorrowings: resBorrowings[uid] ?? 0,
        activeCustodyCount: activeCustodyByUid[uid] ?? 0,
        pendingHandoverCount: pendingByUid[uid] ?? 0,
        overdueCount: overdueByUid[uid] ?? 0,
        returnedCount: resReturned[uid] ?? 0,
        custodyHours: resCustodyHours[uid] ?? 0.0,
        favoriteCategory: favCat,
      );
    }).toList()
      ..sort((a, b) => b.totalBorrowings.compareTo(a.totalBorrowings));

    // 7. Monthly trends (sorted chronologically)
    final sortedMonthKeys = monthCounts.keys.toList()..sort();
    final monthlyTrend = sortedMonthKeys.map((k) {
      final parts = k.split('-');
      final mIdx = (int.tryParse(parts.last) ?? 1).clamp(1, 12) - 1;
      return MonthlyUsagePoint(
        monthKey: k,
        label: '${_monthNames[mIdx]} ${parts.first.substring(2)}',
        borrowings: monthCounts[k] ?? 0,
      );
    }).toList();

    final retirementCount = trackedItems
        .where((i) => i.isRetired && inPeriod(i.updatedAt ?? i.createdAt))
        .length;

    final pendingTransferCount = activeTracked
        .where((i) => i.status == TrackedEquipmentStatus.pendingTransfer)
        .length;

    final overview = AnalyticsOverview(
      totalEquipment: totalUnits,
      trackedItemCount: activeTracked.length,
      gearHubUnitCount: gearHubTotalUnits,
      totalBorrowings: totalBorrowings,
      activeUsageCount: totalInUseUnits,
      overdueCount: trackedOverdue + gearHubOverdue,
      uniqueBorrowers: uniqueBorrowers.length,
      returnRatePercent: returnRate,
      custodyHours: totalCustodyHours,
      activePlayHours: totalPlayHours,
      averageBorrowingHours: avgDuration,
      availablePercent: pct(totalAvailUnits, totalUnits),
      borrowedPercent: pct(totalInUseUnits, totalUnits),
      maintenanceOrOtherPercent: pct(totalMaintOther, totalUnits),
      damageCount: totalDamageCount,
      retirementCount: retirementCount,
      overnightRetentionCount: overnightRetentionCount,
      pendingTransferCount: pendingTransferCount,
      borrowingsByWeekday: weekdayCounts,
      borrowingsByHourBucket: hourBucketCounts,
      monthlyTrend: monthlyTrend,
    );

    final maintenanceItems = itemStats
        .where(
          (s) =>
              s.damageCount > 0 ||
              s.item.status == TrackedEquipmentStatus.maintenance ||
              s.item.isRetired,
        )
        .toList()
      ..sort((a, b) => b.damageCount.compareTo(a.damageCount));

    final replacementCandidates = itemStats
        .where((s) => s.needsReplacementAttention)
        .toList()
      ..sort((a, b) => b.damageCount.compareTo(a.damageCount));

    final highDemandCategories = categories
        .where((c) => c.totalUnits > 0 && c.borrowings > 0)
        .toList()
      ..sort((a, b) => b.demandRatio.compareTo(a.demandRatio));

    return EquipmentAnalyticsReport(
      period: period,
      generatedAt: refNow,
      overview: overview,
      categories: categories,
      itemStats: itemStats,
      residents: residents,
      maintenanceItems: maintenanceItems,
      replacementCandidates: replacementCandidates,
      highDemandCategories: highDemandCategories,
    );
  }

  /// Builds analytics dedicated to GearTrack (QR-tracked circulation,
  /// custody transfers, playing sessions, damage, and retirement forecasts).
  static EquipmentAnalyticsReport buildGearTrackReport({
    required List<TrackedEquipmentItem> trackedItems,
    required List<CirculationTransaction> circulationTxs,
    required List<EquipmentSession> sessions,
    Map<String, String> memberNames = const {},
    AnalyticsPeriod period = AnalyticsPeriod.thisMonth,
    DateTime? now,
  }) {
    return buildReport(
      trackedItems: trackedItems,
      circulationTxs: circulationTxs,
      sessions: sessions,
      gearHubItems: const [],
      gearHubTxs: const [],
      memberNames: memberNames,
      period: period,
      now: now,
    );
  }

  /// Builds analytics dedicated to GearHub (pooled quantity inventory,
  /// reservations, collection/no-show rates, and borrowing demand).
  static GearHubAnalyticsReport buildGearHubReport({
    required List<EquipmentItem> gearHubItems,
    required List<EquipmentTransaction> gearHubTxs,
    Map<String, String> memberNames = const {},
    AnalyticsPeriod period = AnalyticsPeriod.thisMonth,
    DateTime? now,
  }) {
    final refNow = (now ?? DateTime.now()).toLocal();
    final periodStart = period.startDate(refNow);

    bool inPeriod(DateTime? dt) {
      if (periodStart == null) return true;
      if (dt == null) return false;
      return !dt.toLocal().isBefore(periodStart);
    }

    final itemById = {for (final e in gearHubItems) e.equipmentId: e};
    var totalUnits = 0;
    var maintUnits = 0;
    for (final e in gearHubItems) {
      totalUnits += e.totalQuantity;
      if (e.isUnderMaintenance) maintUnits += e.totalQuantity;
    }

    var borrowedUnitsNow = 0;
    var overdueCount = 0;
    final activeUnitsByItem = <String, int>{};
    final activeUnitsByCat = <String, int>{};
    final activeCountByUid = <String, int>{};
    final overdueCountByUid = <String, int>{};

    for (final tx in gearHubTxs) {
      if (tx.isBorrowed) {
        borrowedUnitsNow += tx.quantity;
        activeUnitsByItem[tx.equipmentId] =
            (activeUnitsByItem[tx.equipmentId] ?? 0) + tx.quantity;
        final cat = itemById[tx.equipmentId]?.category ?? 'General Gear';
        activeUnitsByCat[cat] = (activeUnitsByCat[cat] ?? 0) + tx.quantity;
        activeCountByUid[tx.userId] =
            (activeCountByUid[tx.userId] ?? 0) + tx.quantity;
        if (tx.isOverdueAt(refNow)) {
          overdueCount++;
          overdueCountByUid[tx.userId] =
              (overdueCountByUid[tx.userId] ?? 0) + 1;
        }
      }
    }

    final availableUnits =
        (totalUnits - borrowedUnitsNow - maintUnits).clamp(0, totalUnits);
    double pct(int part, int whole) =>
        whole <= 0 ? 0.0 : (part * 100.0 / whole);

    final weekdayCounts = <int, int>{for (var d = 1; d <= 7; d++) d: 0};
    final hourBucketCounts = <int, int>{for (var h = 0; h < 24; h += 2) h: 0};
    final monthCounts = <String, int>{};

    var totalBorrowings = 0;
    var totalReservations = 0;
    var fulfilledReservations = 0;
    var expiredOrNoShowCount = 0;
    var cancelledCount = 0;
    var returnedCount = 0;
    var totalBorrowHours = 0.0;

    final itemBorrows = <String, int>{};
    final itemReservations = <String, int>{};
    final itemExpired = <String, int>{};
    final itemHours = <String, double>{};

    final catUnits = <String, int>{};
    for (final e in gearHubItems) {
      catUnits[e.category] = (catUnits[e.category] ?? 0) + e.totalQuantity;
    }
    final catBorrows = <String, int>{};

    final uniqueBorrowers = <String>{};
    final resBorrows = <String, int>{};
    final resReturned = <String, int>{};
    final resHours = <String, double>{};
    final resCats = <String, Map<String, int>>{};
    final resNames = <String, String>{};

    for (final tx in gearHubTxs) {
      final refDate = tx.borrowedAt ?? tx.createdAt ?? tx.startAt;
      if (!inPeriod(refDate)) continue;

      final cat = itemById[tx.equipmentId]?.category ?? 'General Gear';
      final isReserve = tx.transactionType == 'reserve';

      if (isReserve) {
        totalReservations++;
        itemReservations[tx.equipmentId] =
            (itemReservations[tx.equipmentId] ?? 0) + 1;
      }

      if (tx.isCancelled) {
        cancelledCount++;
        continue;
      }
      if (tx.isExpiredAt(refNow)) {
        expiredOrNoShowCount++;
        itemExpired[tx.equipmentId] = (itemExpired[tx.equipmentId] ?? 0) + 1;
        continue;
      }

      if (isReserve && (tx.collectedAt != null || tx.isBorrowed || tx.isReturned)) {
        fulfilledReservations++;
      }

      if (tx.isBorrowed || tx.isReturned || !isReserve) {
        totalBorrowings++;
        itemBorrows[tx.equipmentId] = (itemBorrows[tx.equipmentId] ?? 0) + 1;
        catBorrows[cat] = (catBorrows[cat] ?? 0) + 1;

        final local = refDate.toLocal();
        weekdayCounts[local.weekday] = (weekdayCounts[local.weekday] ?? 0) + 1;
        final bucket = (local.hour ~/ 2) * 2;
        hourBucketCounts[bucket] = (hourBucketCounts[bucket] ?? 0) + 1;
        final mKey = '${local.year}-${local.month.toString().padLeft(2, '0')}';
        monthCounts[mKey] = (monthCounts[mKey] ?? 0) + 1;

        final txStart = tx.borrowedAt ?? tx.collectedAt ?? tx.startAt;
        final txEnd = tx.returnedAt ?? (tx.isBorrowed ? refNow : tx.endAt);
        final hrs = _clippedHours(txStart, txEnd, periodStart, refNow);
        totalBorrowHours += hrs;
        itemHours[tx.equipmentId] = (itemHours[tx.equipmentId] ?? 0) + hrs;

        if (tx.isReturned) returnedCount++;

        if (tx.userId.isNotEmpty) {
          uniqueBorrowers.add(tx.userId);
          resBorrows[tx.userId] = (resBorrows[tx.userId] ?? 0) + 1;
          if (tx.isReturned) {
            resReturned[tx.userId] = (resReturned[tx.userId] ?? 0) + 1;
          }
          resHours[tx.userId] = (resHours[tx.userId] ?? 0) + hrs;
          final cMap = resCats.putIfAbsent(tx.userId, () => {});
          cMap[cat] = (cMap[cat] ?? 0) + 1;
          if (tx.displayName.trim().isNotEmpty) {
            resNames.putIfAbsent(tx.userId, () => tx.displayName.trim());
          }
        }
      }
    }

    final sortedMonths = monthCounts.keys.toList()..sort();
    final monthlyTrend = sortedMonths.map((k) {
      final parts = k.split('-');
      final mIdx = (int.tryParse(parts.last) ?? 1).clamp(1, 12) - 1;
      return MonthlyUsagePoint(
        monthKey: k,
        label: '${_monthNames[mIdx]} ${parts.first.substring(2)}',
        borrowings: monthCounts[k] ?? 0,
      );
    }).toList();

    final allCats = <String>{...catUnits.keys, ...catBorrows.keys};
    final categories = allCats.map((cat) {
      final units = catUnits[cat] ?? 0;
      final borrows = catBorrows[cat] ?? 0;
      return CategoryUsageStat(
        categoryName: cat,
        totalUnits: units,
        activeUnitsNow: activeUnitsByCat[cat] ?? 0,
        borrowings: borrows,
        activePlayHours: 0,
        damageCount: 0,
        demandRatio: units > 0 ? borrows / units : borrows.toDouble(),
      );
    }).toList()
      ..sort((a, b) => b.borrowings.compareTo(a.borrowings));

    final itemStats = gearHubItems.map((e) {
      final borrows = itemBorrows[e.equipmentId] ?? 0;
      final reserves = itemReservations[e.equipmentId] ?? 0;
      return GearHubItemStat(
        item: e,
        borrowCount: borrows,
        reservationCount: reserves,
        expiredCount: itemExpired[e.equipmentId] ?? 0,
        activeBorrowedUnits: activeUnitsByItem[e.equipmentId] ?? 0,
        totalBorrowHours: itemHours[e.equipmentId] ?? 0,
        demandRatio: e.totalQuantity > 0
            ? (borrows + reserves) / e.totalQuantity
            : (borrows + reserves).toDouble(),
      );
    }).toList()
      ..sort((a, b) => b.borrowCount.compareTo(a.borrowCount));

    final allResIds = <String>{...resBorrows.keys, ...activeCountByUid.keys};
    final residents = allResIds.map((uid) {
      final cMap = resCats[uid] ?? const {};
      var fav = '—';
      var maxC = -1;
      for (final entry in cMap.entries) {
        if (entry.value > maxC) {
          maxC = entry.value;
          fav = entry.key;
        }
      }
      final name = (memberNames[uid]?.trim().isNotEmpty == true)
          ? memberNames[uid]!.trim()
          : (resNames[uid] ?? 'Resident');
      return ResidentUsageStat(
        userId: uid,
        displayName: name,
        totalBorrowings: resBorrows[uid] ?? 0,
        activeCustodyCount: activeCountByUid[uid] ?? 0,
        pendingHandoverCount: 0,
        overdueCount: overdueCountByUid[uid] ?? 0,
        returnedCount: resReturned[uid] ?? 0,
        custodyHours: resHours[uid] ?? 0.0,
        favoriteCategory: fav,
      );
    }).toList()
      ..sort((a, b) => b.totalBorrowings.compareTo(a.totalBorrowings));

    final overview = GearHubOverview(
      totalEquipmentTypes: gearHubItems.length,
      totalUnits: totalUnits,
      availableUnits: availableUnits,
      borrowedUnits: borrowedUnitsNow,
      maintenanceUnits: maintUnits,
      availablePercent: pct(availableUnits, totalUnits),
      borrowedPercent: pct(borrowedUnitsNow, totalUnits),
      maintenancePercent: pct(maintUnits, totalUnits),
      totalBorrowings: totalBorrowings,
      totalReservations: totalReservations,
      expiredOrNoShowCount: expiredOrNoShowCount,
      cancelledCount: cancelledCount,
      activeBorrowings: borrowedUnitsNow,
      overdueCount: overdueCount,
      uniqueBorrowers: uniqueBorrowers.length,
      returnRatePercent: totalBorrowings > 0
          ? ((returnedCount / totalBorrowings) * 100).clamp(0.0, 100.0)
          : 100.0,
      reservationFulfillmentPercent: totalReservations > 0
          ? ((fulfilledReservations / totalReservations) * 100).clamp(0.0, 100.0)
          : 100.0,
      totalBorrowHours: totalBorrowHours,
      averageBorrowHours:
          totalBorrowings > 0 ? totalBorrowHours / totalBorrowings : 0.0,
      borrowingsByWeekday: weekdayCounts,
      borrowingsByHourBucket: hourBucketCounts,
      monthlyTrend: monthlyTrend,
    );

    return GearHubAnalyticsReport(
      period: period,
      generatedAt: refNow,
      overview: overview,
      categories: categories,
      itemStats: itemStats,
      residents: residents,
    );
  }

  /// Computes usage stats for a single GearTrack item (used on detail screen).
  static ItemUsageStat computeSingleItemStat({
    required TrackedEquipmentItem item,
    required List<CirculationTransaction> itemTransactions,
    required List<EquipmentSession> sessions,
    DateTime? now,
  }) {
    final report = buildReport(
      trackedItems: [item],
      circulationTxs: itemTransactions,
      sessions: sessions
          .where((s) => s.equipmentItemIds.contains(item.id))
          .toList(),
      gearHubItems: const [],
      gearHubTxs: const [],
      period: AnalyticsPeriod.allTime,
      now: now,
    );
    return report.itemStats.first;
  }

  static double _clippedHours(
    DateTime start,
    DateTime end,
    DateTime? periodStart,
    DateTime now,
  ) {
    final s = start.toLocal();
    final e = end.toLocal().isAfter(now) ? now : end.toLocal();
    final clippedStart =
        periodStart != null && s.isBefore(periodStart) ? periodStart : s;
    final mins = e.difference(clippedStart).inMinutes;
    if (mins <= 0) return 0.0;
    return mins / 60.0;
  }
}
