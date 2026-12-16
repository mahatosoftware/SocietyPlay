import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:societyplay/data/models/pooling_equipment_models.dart';
import 'package:societyplay/data/repositories/pooling_equipment_repository.dart';
import 'package:societyplay/data/services/equipment_availability_engine.dart';

void main() {
  final baseNow = DateTime.utc(2026, 12, 20, 9, 0);

  EquipmentItem buildEquipment({
    int totalQuantity = 3,
    String status = 'available',
    int graceMinutes = 30,
  }) =>
      EquipmentItem(
        equipmentId: 'equip_1',
        communityId: 'comm_1',
        name: 'Cricket Kit',
        category: 'Cricket',
        totalQuantity: totalQuantity,
        availableQuantity: totalQuantity,
        condition: 'good',
        ownershipType: 'society',
        createdBy: 'owner_1',
        status: status,
        collectionGraceMinutes: graceMinutes,
      );

  EquipmentTransaction buildTx({
    required String id,
    String type = 'reserve',
    String status = 'reserved',
    int quantity = 1,
    required DateTime startAt,
    required DateTime endAt,
    DateTime? collectionDeadlineAt,
    DateTime? collectedAt,
    DateTime? returnedAt,
  }) =>
      EquipmentTransaction(
        transactionId: id,
        equipmentId: 'equip_1',
        userId: 'user_1',
        displayName: 'Player 1',
        transactionType: type,
        quantity: quantity,
        startAt: startAt,
        endAt: endAt,
        expectedReturnAt: endAt,
        collectionDeadlineAt: collectionDeadlineAt,
        collectedAt: collectedAt,
        returnedAt: returnedAt,
        status: status,
      );

  group('EquipmentAvailabilityEngine', () {
    test('supports multiple units and rejects over-allocation', () {
      final equip = buildEquipment(totalQuantity: 3);
      final txs = [
        buildTx(
          id: 'tx1',
          quantity: 2,
          startAt: DateTime.utc(2026, 12, 21, 10, 0),
          endAt: DateTime.utc(2026, 12, 21, 12, 0),
        ),
      ];

      final ok = EquipmentAvailabilityEngine.calculate(
        equipment: equip,
        transactions: txs,
        requestedStartAt: DateTime.utc(2026, 12, 21, 10, 30),
        requestedEndAt: DateTime.utc(2026, 12, 21, 11, 30),
        requestedQuantity: 1,
        now: baseNow,
      );
      expect(ok.availableQuantity, 1);
      expect(ok.isAvailable, isTrue);

      final over = EquipmentAvailabilityEngine.calculate(
        equipment: equip,
        transactions: txs,
        requestedStartAt: DateTime.utc(2026, 12, 21, 10, 30),
        requestedEndAt: DateTime.utc(2026, 12, 21, 11, 30),
        requestedQuantity: 2,
        now: baseNow,
      );
      expect(over.availableQuantity, 1);
      expect(over.isAvailable, isFalse);
    });

    test('sweep-line handles partially overlapping reservations accurately', () {
      // Total 2 units.
      // Tx1: 10:00-11:00 (1 unit)
      // Tx2: 11:00-12:00 (1 unit)
      // Request: 10:00-12:00 -> max concurrent is 1 (NOT 2), so 1 unit is available!
      final equip = buildEquipment(totalQuantity: 2);
      final txs = [
        buildTx(
          id: 'tx1',
          quantity: 1,
          startAt: DateTime.utc(2026, 12, 21, 10, 0),
          endAt: DateTime.utc(2026, 12, 21, 11, 0),
        ),
        buildTx(
          id: 'tx2',
          quantity: 1,
          startAt: DateTime.utc(2026, 12, 21, 11, 0),
          endAt: DateTime.utc(2026, 12, 21, 12, 0),
        ),
      ];

      final res = EquipmentAvailabilityEngine.calculate(
        equipment: equip,
        transactions: txs,
        requestedStartAt: DateTime.utc(2026, 12, 21, 10, 0),
        requestedEndAt: DateTime.utc(2026, 12, 21, 12, 0),
        requestedQuantity: 1,
        now: baseNow,
      );

      expect(res.maxConcurrentAllocation, 1);
      expect(res.availableQuantity, 1);
      expect(res.isAvailable, isTrue);
    });

    test('different time slots on same day do not conflict', () {
      final equip = buildEquipment(totalQuantity: 1);
      final txs = [
        buildTx(
          id: 'tx1',
          quantity: 1,
          startAt: DateTime.utc(2026, 12, 21, 8, 0),
          endAt: DateTime.utc(2026, 12, 21, 10, 0),
        ),
      ];

      final backToBack = EquipmentAvailabilityEngine.calculate(
        equipment: equip,
        transactions: txs,
        requestedStartAt: DateTime.utc(2026, 12, 21, 10, 0),
        requestedEndAt: DateTime.utc(2026, 12, 21, 12, 0),
        requestedQuantity: 1,
        now: baseNow,
      );
      expect(backToBack.availableQuantity, 1);
      expect(backToBack.isAvailable, isTrue);
    });

    test('excludes cancelled, expired, and returned transactions', () {
      final equip = buildEquipment(totalQuantity: 1);
      final txs = [
        buildTx(
          id: 'cancelled',
          status: 'cancelled',
          startAt: DateTime.utc(2026, 12, 21, 10, 0),
          endAt: DateTime.utc(2026, 12, 21, 12, 0),
        ),
        buildTx(
          id: 'expired_status',
          status: 'expired',
          startAt: DateTime.utc(2026, 12, 21, 10, 0),
          endAt: DateTime.utc(2026, 12, 21, 12, 0),
        ),
        buildTx(
          id: 'expired_deadline',
          status: 'reserved',
          startAt: DateTime.utc(2026, 12, 20, 8, 0),
          endAt: DateTime.utc(2026, 12, 21, 12, 0),
          collectionDeadlineAt: DateTime.utc(2026, 12, 20, 8, 30),
        ),
        buildTx(
          id: 'returned',
          type: 'borrow',
          status: 'returned',
          startAt: DateTime.utc(2026, 12, 21, 10, 0),
          endAt: DateTime.utc(2026, 12, 21, 12, 0),
          returnedAt: DateTime.utc(2026, 12, 20, 8, 45),
        ),
      ];

      final res = EquipmentAvailabilityEngine.calculate(
        equipment: equip,
        transactions: txs,
        requestedStartAt: DateTime.utc(2026, 12, 21, 10, 0),
        requestedEndAt: DateTime.utc(2026, 12, 21, 12, 0),
        requestedQuantity: 1,
        now: baseNow,
      );
      expect(res.availableQuantity, 1);
      expect(res.isAvailable, isTrue);
    });

    test('borrow now and overdue equipment block immediate availability until returned', () {
      final equip = buildEquipment(totalQuantity: 1);
      final overdueBorrow = buildTx(
        id: 'tx_overdue',
        type: 'borrow',
        status: 'borrowed',
        startAt: DateTime.utc(2026, 12, 20, 6, 0),
        endAt: DateTime.utc(2026, 12, 20, 8, 0),
        collectedAt: DateTime.utc(2026, 12, 20, 6, 0),
      );

      expect(overdueBorrow.isOverdueAt(baseNow), isTrue);

      final blockedNow = EquipmentAvailabilityEngine.currentAvailableQuantity(
        equipment: equip,
        transactions: [overdueBorrow],
        now: baseNow,
      );
      expect(blockedNow, 0);

      // After early/late return, inventory is immediately released
      final returnedBorrow = buildTx(
        id: 'tx_overdue',
        type: 'borrow',
        status: 'returned',
        startAt: DateTime.utc(2026, 12, 20, 6, 0),
        endAt: DateTime.utc(2026, 12, 20, 8, 0),
        collectedAt: DateTime.utc(2026, 12, 20, 6, 0),
        returnedAt: baseNow,
      );
      final availAfterReturn = EquipmentAvailabilityEngine.currentAvailableQuantity(
        equipment: equip,
        transactions: [returnedBorrow],
        now: baseNow.add(const Duration(minutes: 1)),
      );
      expect(availAfterReturn, 1);
    });

    test('equipment under maintenance returns 0 availability', () {
      final equip = buildEquipment(totalQuantity: 5, status: 'maintenance');
      final res = EquipmentAvailabilityEngine.calculate(
        equipment: equip,
        transactions: const [],
        requestedStartAt: baseNow,
        requestedEndAt: baseNow.add(const Duration(hours: 2)),
        requestedQuantity: 1,
        now: baseNow,
      );
      expect(res.availableQuantity, 0);
      expect(res.isAvailable, isFalse);
      expect(res.unavailableReason, contains('maintenance'));
    });

    test('serialized booking simulation prevents concurrent overbooking', () {
      final equip = buildEquipment(totalQuantity: 2);
      final committed = <EquipmentTransaction>[];
      final slotStart = DateTime.utc(2026, 12, 21, 14, 0);
      final slotEnd = DateTime.utc(2026, 12, 21, 16, 0);

      // Simulate 3 concurrent requests of 1 unit each for a 2-unit item
      var accepted = 0;
      for (var i = 0; i < 3; i++) {
        final check = EquipmentAvailabilityEngine.calculate(
          equipment: equip,
          transactions: committed,
          requestedStartAt: slotStart,
          requestedEndAt: slotEnd,
          requestedQuantity: 1,
          now: baseNow,
        );
        if (check.isAvailable) {
          committed.add(
            buildTx(
              id: 'concurrent_$i',
              quantity: 1,
              startAt: slotStart,
              endAt: slotEnd,
            ),
          );
          accepted++;
        }
      }

      expect(accepted, 2);
      expect(
        EquipmentAvailabilityEngine.calculate(
          equipment: equip,
          transactions: committed,
          requestedStartAt: slotStart,
          requestedEndAt: slotEnd,
          requestedQuantity: 1,
          now: baseNow,
        ).availableQuantity,
        0,
      );
    });
  });

  group('Legacy transaction migration', () {
    test('distinguishes active borrow, active reserve, completed, and skips ambiguous', () {
      final now = DateTime.utc(2026, 12, 20, 9, 0);
      final futureStart = Timestamp.fromDate(DateTime.utc(2026, 12, 21, 10, 0));
      final futureEnd = Timestamp.fromDate(DateTime.utc(2026, 12, 21, 12, 0));
      final pastStart = Timestamp.fromDate(DateTime.utc(2026, 12, 19, 10, 0));
      final pastEnd = Timestamp.fromDate(DateTime.utc(2026, 12, 19, 12, 0));

      final activeBorrow = PoolingEquipmentRepository.buildLegacyTransactionMigration(
        data: {
          'transactionType': 'borrow',
          'status': 'active',
          'reservedFrom': pastStart,
          'reservedUntil': futureEnd,
        },
        equipmentId: 'equip_1',
        now: now,
      );
      expect(activeBorrow?['status'], 'borrowed');
      expect(activeBorrow?['collectedAt'], pastStart);

      final futureReserve = PoolingEquipmentRepository.buildLegacyTransactionMigration(
        data: {
          'transactionType': 'reserve',
          'status': 'active',
          'reservedFrom': futureStart,
          'reservedUntil': futureEnd,
        },
        equipmentId: 'equip_1',
        now: now,
      );
      expect(futureReserve?['status'], 'reserved');
      expect(futureReserve?['collectionDeadlineAt'], isNotNull);

      final expiredReserve = PoolingEquipmentRepository.buildLegacyTransactionMigration(
        data: {
          'transactionType': 'reserve',
          'status': 'active',
          'reservedFrom': pastStart,
          'reservedUntil': pastEnd,
        },
        equipmentId: 'equip_1',
        now: now,
      );
      expect(expiredReserve?['status'], 'expired');

      final completed = PoolingEquipmentRepository.buildLegacyTransactionMigration(
        data: {
          'transactionType': 'borrow',
          'status': 'completed',
          'reservedFrom': pastStart,
          'reservedUntil': pastEnd,
        },
        equipmentId: 'equip_1',
        now: now,
      );
      expect(completed?['status'], 'returned');

      final ambiguous = PoolingEquipmentRepository.buildLegacyTransactionMigration(
        data: {
          'transactionType': 'reserve',
          'status': 'pending',
          'reservedFrom': futureStart,
          'reservedUntil': futureEnd,
        },
        equipmentId: 'equip_1',
        now: now,
      );
      expect(ambiguous, isNull);
    });
  });
}
