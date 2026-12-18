import 'package:flutter_test/flutter_test.dart';
import 'package:societyplay/data/models/equipment_circulation_models.dart';
import 'package:societyplay/data/models/pooling_equipment_models.dart';
import 'package:societyplay/data/services/equipment_analytics_engine.dart';

void main() {
  group('EquipmentAnalyticsEngine', () {
    final now = DateTime(2026, 12, 18, 12, 0);

    final bat = TrackedEquipmentItem(
      id: 'item_bat_1',
      societyId: 'soc_1',
      categoryId: 'cat_cricket',
      categoryName: 'Cricket',
      name: 'Willow Bat',
      itemNumber: 'Bat #01',
      qrCodeValue: 'QR1',
      status: TrackedEquipmentStatus.available,
      condition: EquipmentCondition.good,
      currentLocationType: EquipmentLocationType.securityDesk,
      createdAt: DateTime(2026, 10, 1, 9, 0),
    );

    final idleRacquet = TrackedEquipmentItem(
      id: 'item_bad_1',
      societyId: 'soc_1',
      categoryId: 'cat_badminton',
      categoryName: 'Badminton',
      name: 'Yonex Racquet',
      itemNumber: 'Racquet #01',
      qrCodeValue: 'QR2',
      status: TrackedEquipmentStatus.available,
      condition: EquipmentCondition.good,
      currentLocationType: EquipmentLocationType.securityDesk,
      createdAt: DateTime(2026, 9, 1, 9, 0),
    );

    final damagedBall = TrackedEquipmentItem(
      id: 'item_ten_1',
      societyId: 'soc_1',
      categoryId: 'cat_tennis',
      categoryName: 'Tennis',
      name: 'Tennis Ball Can',
      itemNumber: 'TB #04',
      qrCodeValue: 'QR3',
      status: TrackedEquipmentStatus.maintenance,
      condition: EquipmentCondition.damaged,
      currentLocationType: EquipmentLocationType.maintenanceArea,
      createdAt: DateTime(2026, 11, 1, 9, 0),
    );

    test('distinguishes overnight custody duration from active playing session hours', () {
      // Issued on Dec 16 at 18:00, returned Dec 17 at 10:00 -> 16h custody
      // Playing session on Dec 16 from 18:30 to 20:30 -> 2h active play
      final txs = [
        CirculationTransaction(
          id: 'tx_1',
          societyId: 'soc_1',
          itemId: bat.id,
          transactionType: CirculationTransactionType.issue,
          toUserId: 'u_1',
          toUserName: 'Aarav',
          createdAt: DateTime(2026, 12, 16, 18, 0),
        ),
        CirculationTransaction(
          id: 'tx_2',
          societyId: 'soc_1',
          itemId: bat.id,
          transactionType: CirculationTransactionType.overnightRetention,
          toUserId: 'u_1',
          createdAt: DateTime(2026, 12, 16, 21, 0),
        ),
        CirculationTransaction(
          id: 'tx_3',
          societyId: 'soc_1',
          itemId: bat.id,
          transactionType: CirculationTransactionType.returnConfirmed,
          fromUserId: 'u_1',
          createdAt: DateTime(2026, 12, 17, 10, 0),
        ),
      ];

      final sessions = [
        EquipmentSession(
          id: 'sess_1',
          societyId: 'soc_1',
          sport: 'Cricket',
          courtOrLocation: 'Turf 1',
          organizerId: 'u_1',
          equipmentItemIds: [bat.id],
          startTime: DateTime(2026, 12, 16, 18, 30),
          endTime: DateTime(2026, 12, 16, 20, 30),
          status: EquipmentSessionStatus.ended,
        ),
      ];

      final stat = EquipmentAnalyticsEngine.computeSingleItemStat(
        item: bat,
        itemTransactions: txs,
        sessions: sessions,
        now: now,
      );

      expect(stat.totalHandovers, 1);
      expect(stat.uniqueCustodians, 1);
      expect(stat.custodyHours, closeTo(16.0, 0.01));
      expect(stat.activePlayHours, closeTo(2.0, 0.01));
      expect(stat.firstIssuedAt, DateTime(2026, 12, 16, 18, 0));
      expect(stat.lastReturnedAt, DateTime(2026, 12, 17, 10, 0));
    });

    test('computes combined GearTrack + GearHub KPIs, idle items, and replacement forecast', () {
      final circTxs = [
        CirculationTransaction(
          id: 'tx_b1',
          societyId: 'soc_1',
          itemId: bat.id,
          transactionType: CirculationTransactionType.issue,
          toUserId: 'u_1',
          toUserName: 'Aarav',
          createdAt: DateTime(2026, 12, 10, 17, 0),
        ),
        CirculationTransaction(
          id: 'tx_b2',
          societyId: 'soc_1',
          itemId: bat.id,
          transactionType: CirculationTransactionType.returnConfirmed,
          fromUserId: 'u_1',
          createdAt: DateTime(2026, 12, 10, 19, 0),
        ),
        CirculationTransaction(
          id: 'tx_d1',
          societyId: 'soc_1',
          itemId: damagedBall.id,
          transactionType: CirculationTransactionType.damageReported,
          createdAt: DateTime(2026, 12, 12, 11, 0),
        ),
        CirculationTransaction(
          id: 'tx_d2',
          societyId: 'soc_1',
          itemId: damagedBall.id,
          transactionType: CirculationTransactionType.damageReported,
          createdAt: DateTime(2026, 12, 14, 11, 0),
        ),
      ];

      final gearHubItems = [
        const EquipmentItem(
          equipmentId: 'gh_1',
          communityId: 'soc_1',
          name: 'Carrom Board',
          category: 'Board games',
          totalQuantity: 2,
          availableQuantity: 1,
          condition: 'good',
          ownershipType: 'society',
          createdBy: 'admin_1',
          status: 'available',
        ),
      ];

      final gearHubTxs = [
        EquipmentTransaction(
          transactionId: 'ghtx_1',
          equipmentId: 'gh_1',
          userId: 'u_2',
          displayName: 'Meera',
          transactionType: 'borrow',
          quantity: 1,
          startAt: DateTime(2026, 12, 18, 9, 0),
          endAt: DateTime(2026, 12, 18, 11, 0),
          borrowedAt: DateTime(2026, 12, 18, 9, 0),
          status: 'borrowed',
        ),
      ];

      final report = EquipmentAnalyticsEngine.buildReport(
        trackedItems: [bat, idleRacquet, damagedBall],
        circulationTxs: circTxs,
        sessions: const [],
        gearHubItems: gearHubItems,
        gearHubTxs: gearHubTxs,
        memberNames: {'u_1': 'Aarav', 'u_2': 'Meera'},
        period: AnalyticsPeriod.thisMonth,
        now: now,
      );

      // Total equipment = 3 tracked + 2 pooled units = 5
      expect(report.overview.totalEquipment, 5);
      expect(report.overview.totalBorrowings, 2); // 1 GearTrack + 1 GearHub
      expect(report.overview.uniqueBorrowers, 2);
      expect(report.overview.activeUsageCount, 1); // 1 borrowed GearHub unit
      expect(report.overview.overdueCount, 1); // ghtx_1 endAt was 11:00, now is 12:00
      expect(report.overview.damageCount, 2);

      // Idle detection: idleRacquet created Sep 1 with 0 borrows -> 108 days idle
      final idle90 = report.idleItems(90);
      expect(idle90.map((s) => s.item.id), contains(idleRacquet.id));
      expect(idle90.map((s) => s.item.id), isNot(contains(bat.id)));

      // Replacement forecast flags damagedBall
      expect(
        report.replacementCandidates.map((s) => s.item.id),
        contains(damagedBall.id),
      );

      // Residents sorted by borrowings
      expect(report.residents.length, 2);
    });

    test('buildGearHubReport and buildGearTrackReport compute distinct module metrics', () {
      final gearTrackReport = EquipmentAnalyticsEngine.buildGearTrackReport(
        trackedItems: [bat, idleRacquet, damagedBall],
        circulationTxs: [
          CirculationTransaction(
            id: 'gt_1',
            societyId: 'soc_1',
            itemId: bat.id,
            transactionType: CirculationTransactionType.issue,
            toUserId: 'u_1',
            createdAt: DateTime(2026, 12, 16, 18, 0),
          ),
          CirculationTransaction(
            id: 'gt_2',
            societyId: 'soc_1',
            itemId: bat.id,
            transactionType: CirculationTransactionType.overnightRetention,
            toUserId: 'u_1',
            createdAt: DateTime(2026, 12, 16, 21, 0),
          ),
        ],
        sessions: const [],
        period: AnalyticsPeriod.thisMonth,
        now: now,
      );

      expect(gearTrackReport.overview.trackedItemCount, 3);
      expect(gearTrackReport.overview.gearHubUnitCount, 0);
      expect(gearTrackReport.overview.overnightRetentionCount, 1);

      final gearHubReport = EquipmentAnalyticsEngine.buildGearHubReport(
        gearHubItems: const [
          EquipmentItem(
            equipmentId: 'gh_1',
            communityId: 'soc_1',
            name: 'Carrom Board',
            category: 'Board games',
            totalQuantity: 2,
            availableQuantity: 1,
            condition: 'good',
            ownershipType: 'society',
            createdBy: 'admin_1',
            status: 'available',
          ),
        ],
        gearHubTxs: [
          EquipmentTransaction(
            transactionId: 'r_1',
            equipmentId: 'gh_1',
            userId: 'u_1',
            displayName: 'Aarav',
            transactionType: 'reserve',
            quantity: 1,
            startAt: DateTime(2026, 12, 15, 10, 0),
            endAt: DateTime(2026, 12, 15, 12, 0),
            collectionDeadlineAt: DateTime(2026, 12, 15, 10, 30),
            createdAt: DateTime(2026, 12, 15, 9, 0),
            status: 'reserved',
          ),
          EquipmentTransaction(
            transactionId: 'r_2',
            equipmentId: 'gh_1',
            userId: 'u_2',
            displayName: 'Meera',
            transactionType: 'reserve',
            quantity: 1,
            startAt: DateTime(2026, 12, 16, 10, 0),
            endAt: DateTime(2026, 12, 16, 12, 0),
            collectedAt: DateTime(2026, 12, 16, 10, 5),
            returnedAt: DateTime(2026, 12, 16, 11, 30),
            createdAt: DateTime(2026, 12, 16, 9, 0),
            status: 'returned',
          ),
        ],
        period: AnalyticsPeriod.thisMonth,
        now: now,
      );

      expect(gearHubReport.overview.totalUnits, 2);
      expect(gearHubReport.overview.totalReservations, 2);
      expect(gearHubReport.overview.expiredOrNoShowCount, 1);
      expect(gearHubReport.overview.reservationFulfillmentPercent, closeTo(50.0, 0.1));
      expect(gearHubReport.overview.totalBorrowings, 1);
    });
  });
}
