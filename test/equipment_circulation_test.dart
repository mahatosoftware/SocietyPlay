import 'package:flutter_test/flutter_test.dart';
import 'package:societyplay/core/constants/role_permissions.dart';
import 'package:societyplay/data/models/equipment_circulation_models.dart';
import 'package:societyplay/data/services/equipment_circulation_engine.dart';

TrackedEquipmentItem _makeItem({
  String id = 'item-1',
  String itemNumber = 'Can #01',
  TrackedEquipmentStatus status = TrackedEquipmentStatus.available,
  EquipmentLocationType location = EquipmentLocationType.securityDesk,
  EquipmentCondition condition = EquipmentCondition.good,
  String? custodianId,
  String? custodianName,
  String? pendingToId,
  String? pendingById,
  DateTime? expectedReturnAt,
  String accessScope = 'everyone',
  String? allowedGroupId,
  String? allowedGroupName,
}) {
  return TrackedEquipmentItem(
    id: id,
    societyId: 'soc-1',
    categoryId: 'cat-tennis',
    categoryName: 'Tennis Ball Cans',
    name: 'Tennis Ball $itemNumber',
    itemNumber: itemNumber,
    qrCodeValue: EquipmentCirculationEngine.buildQrPayload(
      societyId: 'soc-1',
      itemId: id,
      itemNumber: itemNumber,
    ),
    status: status,
    condition: condition,
    currentCustodianId: custodianId,
    currentCustodianName: custodianName,
    currentLocationType: location,
    pendingTransferToUserId: pendingToId,
    pendingTransferByUserId: pendingById,
    expectedReturnAt: expectedReturnAt,
    accessScope: accessScope,
    allowedGroupId: allowedGroupId,
    allowedGroupName: allowedGroupName,
  );
}

void main() {
  group('EquipmentCirculationEngine - QR & Item Number Uniqueness', () {
    test('QR payload round-trips societyId, itemId, and itemNumber', () {
      final qr = EquipmentCirculationEngine.buildQrPayload(
        societyId: 'soc-1',
        itemId: 'item-03',
        itemNumber: 'Can #03',
      );
      final parsed = EquipmentCirculationEngine.parseQrPayload(qr);
      expect(parsed.societyId, 'soc-1');
      expect(parsed.itemId, 'item-03');
      expect(parsed.itemNumber, 'Can #03');
    });

    test('prevents duplicate active or retired item numbers in same category',
        () {
      final existing = [
        _makeItem(id: '1', itemNumber: 'Can #01'),
        _makeItem(
          id: '3',
          itemNumber: 'Can #03',
          status: TrackedEquipmentStatus.retired,
        ),
      ];

      final dupActive = EquipmentCirculationEngine.validateUniqueItemNumber(
        itemNumber: 'can #01',
        categoryId: 'cat-tennis',
        existingItems: existing,
      );
      expect(dupActive.isValid, isFalse);

      final dupRetired = EquipmentCirculationEngine.validateUniqueItemNumber(
        itemNumber: 'Can #03',
        categoryId: 'cat-tennis',
        existingItems: existing,
      );
      expect(dupRetired.isValid, isFalse);
      expect(dupRetired.errorMessage, contains('retired'));

      final validNew = EquipmentCirculationEngine.validateUniqueItemNumber(
        itemNumber: 'Can #09',
        categoryId: 'cat-tennis',
        existingItems: existing,
      );
      expect(validNew.isValid, isTrue);
    });
  });

  group('Scenario 1 & 9: Security Issue, Concurrency & Return', () {
    test('only security staff or admin can issue available item', () {
      final item = _makeItem();
      expect(
        EquipmentCirculationEngine.validateIssue(
          item: item,
          actorRole: CommunityRole.member,
          targetResidentId: 'res-a',
        ).isValid,
        isFalse,
      );
      expect(
        EquipmentCirculationEngine.validateIssue(
          item: item,
          actorRole: CommunityRole.security,
          targetResidentId: 'res-a',
        ).isValid,
        isTrue,
      );
    });

    test('concurrent issue fails for second caller once item is issued', () {
      final available = _makeItem();
      final first = EquipmentCirculationEngine.validateIssue(
        item: available,
        actorRole: CommunityRole.security,
        targetResidentId: 'res-a',
      );
      expect(first.isValid, isTrue);

      final alreadyIssued = _makeItem(
        status: TrackedEquipmentStatus.issued,
        location: EquipmentLocationType.residentPossession,
        custodianId: 'res-a',
      );
      final second = EquipmentCirculationEngine.validateIssue(
        item: alreadyIssued,
        actorRole: CommunityRole.security,
        targetResidentId: 'res-b',
      );
      expect(second.isValid, isFalse);
      expect(second.errorMessage, contains('not available'));
    });

    test('resident cannot confirm return; only security/admin can', () {
      final issued = _makeItem(
        status: TrackedEquipmentStatus.issued,
        location: EquipmentLocationType.residentPossession,
        custodianId: 'res-a',
      );
      expect(
        EquipmentCirculationEngine.validateReturnRequest(
          item: issued,
          actorUid: 'res-a',
        ).isValid,
        isTrue,
      );
      expect(
        EquipmentCirculationEngine.validateConfirmReturn(
          item: issued,
          actorRole: CommunityRole.member,
        ).isValid,
        isFalse,
      );
      expect(
        EquipmentCirculationEngine.validateConfirmReturn(
          item: issued,
          actorRole: CommunityRole.security,
        ).isValid,
        isTrue,
      );
    });
  });

  group('Scenario 2 & 4: Custody Transfer & Pending Transfer Rules', () {
    test('custodian can request transfer; non-custodian cannot', () {
      final item = _makeItem(
        status: TrackedEquipmentStatus.inUse,
        location: EquipmentLocationType.sportsCourt,
        custodianId: 'res-a',
      );
      expect(
        EquipmentCirculationEngine.validateTransferRequest(
          item: item,
          actorUid: 'res-b',
          targetUserId: 'res-c',
        ).isValid,
        isFalse,
      );
      expect(
        EquipmentCirculationEngine.validateTransferRequest(
          item: item,
          actorUid: 'res-a',
          targetUserId: 'res-b',
        ).isValid,
        isTrue,
      );
    });

    test('pending transfer blocks competing transfers and only recipient can accept/reject',
        () {
      final pending = _makeItem(
        status: TrackedEquipmentStatus.pendingTransfer,
        location: EquipmentLocationType.residentPossession,
        custodianId: 'res-a',
        pendingToId: 'res-b',
        pendingById: 'res-a',
      );

      // Competing transfer blocked
      final competing = EquipmentCirculationEngine.validateTransferRequest(
        item: pending,
        actorUid: 'res-a',
        targetUserId: 'res-c',
      );
      expect(competing.isValid, isFalse);
      expect(competing.errorMessage, contains('already pending'));

      // Wrong user cannot accept
      expect(
        EquipmentCirculationEngine.validateAcceptTransfer(
          item: pending,
          actorUid: 'res-c',
        ).isValid,
        isFalse,
      );

      // Recipient can accept or reject
      expect(
        EquipmentCirculationEngine.validateAcceptTransfer(
          item: pending,
          actorUid: 'res-b',
        ).isValid,
        isTrue,
      );
      expect(
        EquipmentCirculationEngine.validateRejectTransfer(
          item: pending,
          actorUid: 'res-b',
        ).isValid,
        isTrue,
      );

      // Initiator or admin can cancel
      expect(
        EquipmentCirculationEngine.validateCancelTransfer(
          item: pending,
          actorUid: 'res-a',
          actorRole: CommunityRole.member,
        ).isValid,
        isTrue,
      );
      expect(
        EquipmentCirculationEngine.validateCancelTransfer(
          item: pending,
          actorUid: 'admin-1',
          actorRole: CommunityRole.admin,
        ).isValid,
        isTrue,
      );
    });
  });

  group('Scenario 3: Overnight Retention & Overdue Detection', () {
    test('custodian can keep overnight with future return date; overdue detected without auto-return',
        () {
      final now = DateTime.utc(2026, 12, 17, 18, 0);
      final tomorrow = DateTime.utc(2026, 12, 18, 9, 0);
      final item = _makeItem(
        status: TrackedEquipmentStatus.inUse,
        location: EquipmentLocationType.residentPossession,
        custodianId: 'res-d',
      );

      expect(
        EquipmentCirculationEngine.validateKeepOvernight(
          item: item,
          actorUid: 'res-d',
          expectedReturnAt: now.subtract(const Duration(hours: 1)),
          now: now,
        ).isValid,
        isFalse,
      );
      expect(
        EquipmentCirculationEngine.validateKeepOvernight(
          item: item,
          actorUid: 'res-d',
          expectedReturnAt: tomorrow,
          now: now,
        ).isValid,
        isTrue,
      );

      final overnight = _makeItem(
        status: TrackedEquipmentStatus.keptOvernight,
        location: EquipmentLocationType.residentPossession,
        custodianId: 'res-d',
        expectedReturnAt: tomorrow,
      );
      expect(
        EquipmentCirculationEngine.isItemOverdue(overnight, now: now),
        isFalse,
      );
      expect(
        EquipmentCirculationEngine.isItemOverdue(
          overnight,
          now: tomorrow.add(const Duration(minutes: 5)),
        ),
        isTrue,
      );
    });
  });

  group('Scenario 6, 7 & 8: Retirement & Reinstatement Rules', () {
    test('prevents retiring item currently with a resident', () {
      final withResident = _makeItem(
        status: TrackedEquipmentStatus.issued,
        location: EquipmentLocationType.residentPossession,
        custodianId: 'res-a',
      );
      final res = EquipmentCirculationEngine.validateRetire(
        item: withResident,
        actorRole: CommunityRole.admin,
      );
      expect(res.isValid, isFalse);
      expect(res.errorMessage, contains('returned to security'));
    });

    test('prevents retiring item with pending transfer or missing status', () {
      final pending = _makeItem(
        status: TrackedEquipmentStatus.pendingTransfer,
        location: EquipmentLocationType.residentPossession,
        custodianId: 'res-a',
        pendingToId: 'res-b',
      );
      expect(
        EquipmentCirculationEngine.validateRetire(
          item: pending,
          actorRole: CommunityRole.admin,
        ).isValid,
        isFalse,
      );

      final missing = _makeItem(
        status: TrackedEquipmentStatus.missing,
        location: EquipmentLocationType.other,
      );
      expect(
        EquipmentCirculationEngine.validateRetire(
          item: missing,
          actorRole: CommunityRole.admin,
        ).isValid,
        isFalse,
      );
    });

    test('admin can retire item at security or maintenance and reinstate with reason',
        () {
      final atMaintenance = _makeItem(
        status: TrackedEquipmentStatus.maintenance,
        location: EquipmentLocationType.maintenanceArea,
        condition: EquipmentCondition.wornOut,
      );
      expect(
        EquipmentCirculationEngine.validateRetire(
          item: atMaintenance,
          actorRole: CommunityRole.member,
        ).isValid,
        isFalse,
      );
      expect(
        EquipmentCirculationEngine.validateRetire(
          item: atMaintenance,
          actorRole: CommunityRole.admin,
        ).isValid,
        isTrue,
      );

      final retired = _makeItem(
        status: TrackedEquipmentStatus.retired,
        location: EquipmentLocationType.other,
      );
      expect(
        EquipmentCirculationEngine.validateReinstate(
          item: retired,
          actorRole: CommunityRole.admin,
          reason: '',
        ).isValid,
        isFalse,
      );
      expect(
        EquipmentCirculationEngine.validateReinstate(
          item: retired,
          actorRole: CommunityRole.admin,
          reason: 'Accidental retirement',
        ).isValid,
        isTrue,
      );
    });
  });

  group('Dashboard Metrics & CSV Reporting', () {
    test('computes accurate active, retired, and overdue counts', () {
      final now = DateTime.utc(2026, 12, 18, 12, 0);
      final items = [
        _makeItem(id: '1', status: TrackedEquipmentStatus.available),
        _makeItem(
          id: '2',
          status: TrackedEquipmentStatus.keptOvernight,
          location: EquipmentLocationType.residentPossession,
          custodianId: 'res-a',
          expectedReturnAt: now.subtract(const Duration(hours: 2)),
        ),
        _makeItem(
          id: '3',
          status: TrackedEquipmentStatus.maintenance,
          location: EquipmentLocationType.maintenanceArea,
        ),
        _makeItem(
          id: '4',
          status: TrackedEquipmentStatus.retired,
          location: EquipmentLocationType.other,
        ),
      ];

      final metrics = EquipmentCirculationEngine.computeMetrics(items, now: now);
      expect(metrics.totalPurchased, 4);
      expect(metrics.activeCount, 3);
      expect(metrics.availableCount, 1);
      expect(metrics.keptOvernightCount, 1);
      expect(metrics.overdueCount, 1);
      expect(metrics.maintenanceCount, 1);
      expect(metrics.retiredCount, 1);

      final csv = EquipmentCirculationEngine.generateInventoryCsv(items);
      expect(csv, contains('Item Number,Name,Category'));
      expect(csv, contains('Can #01'));
    });
  });

  group('Group-Restricted Equipment Access Scope', () {
    test('rejects issue and transfer to non-group members when restricted', () {
      final restricted = _makeItem(
        accessScope: 'groupMembers',
        allowedGroupId: 'grp-tennis',
        allowedGroupName: 'Morning Tennis Club',
      );

      final nonGroupIssue = EquipmentCirculationEngine.validateIssue(
        item: restricted,
        actorRole: CommunityRole.security,
        targetResidentId: 'res-outsider',
        isTargetInAllowedGroup: false,
      );
      expect(nonGroupIssue.isValid, isFalse);
      expect(nonGroupIssue.errorMessage, contains('Morning Tennis Club'));

      final groupIssue = EquipmentCirculationEngine.validateIssue(
        item: restricted,
        actorRole: CommunityRole.security,
        targetResidentId: 'res-member',
        isTargetInAllowedGroup: true,
      );
      expect(groupIssue.isValid, isTrue);

      final issuedRestricted = _makeItem(
        status: TrackedEquipmentStatus.issued,
        location: EquipmentLocationType.residentPossession,
        custodianId: 'res-member',
        accessScope: 'groupMembers',
        allowedGroupId: 'grp-tennis',
        allowedGroupName: 'Morning Tennis Club',
      );

      expect(
        EquipmentCirculationEngine.validateTransferRequest(
          item: issuedRestricted,
          actorUid: 'res-member',
          targetUserId: 'res-outsider',
          isTargetInAllowedGroup: false,
        ).isValid,
        isFalse,
      );
      expect(
        EquipmentCirculationEngine.validateTransferRequest(
          item: issuedRestricted,
          actorUid: 'res-member',
          targetUserId: 'res-member-2',
          isTargetInAllowedGroup: true,
        ).isValid,
        isTrue,
      );
    });
  });
}
