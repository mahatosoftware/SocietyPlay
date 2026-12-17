import 'package:societyplay/core/constants/role_permissions.dart';
import 'package:societyplay/data/models/equipment_circulation_models.dart';

/// Result of validating an equipment circulation state transition.
class CirculationValidationResult {
  const CirculationValidationResult.valid()
      : isValid = true,
        errorMessage = null;

  const CirculationValidationResult.invalid(this.errorMessage) : isValid = false;

  final bool isValid;
  final String? errorMessage;
}

/// Summary metrics for the equipment inventory dashboard.
class CirculationDashboardMetrics {
  const CirculationDashboardMetrics({
    required this.totalPurchased,
    required this.activeCount,
    required this.availableCount,
    required this.issuedCount,
    required this.inUseCount,
    required this.keptOvernightCount,
    required this.pendingTransferCount,
    required this.overdueCount,
    required this.maintenanceCount,
    required this.missingCount,
    required this.retiredCount,
  });

  final int totalPurchased;
  final int activeCount;
  final int availableCount;
  final int issuedCount;
  final int inUseCount;
  final int keptOvernightCount;
  final int pendingTransferCount;
  final int overdueCount;
  final int maintenanceCount;
  final int missingCount;
  final int retiredCount;
}

/// Pure, deterministic business-rule engine for Equipment Circulation,
/// Custody Tracking, Retirement, and Inventory Reporting.
class EquipmentCirculationEngine {
  const EquipmentCirculationEngine._();

  static const String qrPrefix = 'SP-EQ';

  /// Generates a unique deterministic QR payload for a tracked item.
  static String buildQrPayload({
    required String societyId,
    required String itemId,
    required String itemNumber,
  }) {
    return '$qrPrefix:$societyId:$itemId:${itemNumber.trim()}';
  }

  /// Parses a scanned QR string. Supports both `SP-EQ:<societyId>:<itemId>:<itemNumber>`
  /// and `societyplay://equip/<societyId>/<itemId>` or raw itemId/itemNumber fallback.
  static ({String? societyId, String? itemId, String? itemNumber})
      parseQrPayload(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return (societyId: null, itemId: null, itemNumber: null);
    }
    if (trimmed.startsWith('$qrPrefix:')) {
      final parts = trimmed.split(':');
      if (parts.length >= 3) {
        return (
          societyId: parts[1],
          itemId: parts[2],
          itemNumber: parts.length >= 4 ? parts.sublist(3).join(':') : null,
        );
      }
    }
    final uri = Uri.tryParse(trimmed);
    if (uri != null &&
        uri.scheme == 'societyplay' &&
        uri.host == 'equip' &&
        uri.pathSegments.length >= 2) {
      return (
        societyId: uri.pathSegments[0],
        itemId: uri.pathSegments[1],
        itemNumber: null,
      );
    }
    return (societyId: null, itemId: null, itemNumber: trimmed);
  }

  /// Checks whether [itemNumber] is unique within [categoryId] among existing
  /// items (both active and retired, since retired item numbers must not be
  /// reused automatically).
  static CirculationValidationResult validateUniqueItemNumber({
    required String itemNumber,
    required String categoryId,
    required List<TrackedEquipmentItem> existingItems,
    String? excludingItemId,
  }) {
    final normalized = itemNumber.trim().toLowerCase();
    if (normalized.isEmpty) {
      return const CirculationValidationResult.invalid(
        'Item number is required.',
      );
    }
    for (final item in existingItems) {
      if (excludingItemId != null && item.id == excludingItemId) continue;
      if (item.categoryId == categoryId &&
          item.itemNumber.trim().toLowerCase() == normalized) {
        if (item.isRetired) {
          return CirculationValidationResult.invalid(
            'Item number "${item.itemNumber}" belongs to a retired item and cannot be reused.',
          );
        }
        return CirculationValidationResult.invalid(
          'Item number "${item.itemNumber}" already exists in this category.',
        );
      }
    }
    return const CirculationValidationResult.valid();
  }

  /// Validates issuing an item from Security Desk to a resident.
  static CirculationValidationResult validateIssue({
    required TrackedEquipmentItem item,
    required CommunityRole actorRole,
    required String targetResidentId,
    bool isTargetInAllowedGroup = true,
  }) {
    if (!RolePermissions.canOperateSecurityDesk(actorRole)) {
      return const CirculationValidationResult.invalid(
        'Only authorized security staff or society admins can issue equipment.',
      );
    }
    if (targetResidentId.trim().isEmpty) {
      return const CirculationValidationResult.invalid(
        'Please select a receiving resident.',
      );
    }
    if (item.isGroupRestricted && !isTargetInAllowedGroup) {
      return CirculationValidationResult.invalid(
        'This equipment is restricted to ${item.allowedGroupName ?? "group"} members only.',
      );
    }
    if (item.isRetired) {
      return const CirculationValidationResult.invalid(
        'Retired equipment cannot be issued.',
      );
    }
    if (item.status != TrackedEquipmentStatus.available ||
        item.currentLocationType != EquipmentLocationType.securityDesk) {
      return CirculationValidationResult.invalid(
        'This equipment item is not available at the security desk (current status: ${item.status.label}).',
      );
    }
    if (item.currentCustodianId != null &&
        item.currentCustodianId!.isNotEmpty) {
      return const CirculationValidationResult.invalid(
        'This equipment item is currently in another resident\'s custody.',
      );
    }
    return const CirculationValidationResult.valid();
  }

  /// Validates requesting a resident-to-resident custody transfer.
  static CirculationValidationResult validateTransferRequest({
    required TrackedEquipmentItem item,
    required String actorUid,
    required String targetUserId,
    bool isTargetInAllowedGroup = true,
  }) {
    if (item.isRetired) {
      return const CirculationValidationResult.invalid(
        'Retired equipment cannot be transferred.',
      );
    }
    if (item.isGroupRestricted && !isTargetInAllowedGroup) {
      return CirculationValidationResult.invalid(
        'This equipment can only be transferred to ${item.allowedGroupName ?? "group"} members.',
      );
    }
    if (item.currentCustodianId != actorUid) {
      return const CirculationValidationResult.invalid(
        'Only the current custodian can transfer custody of this item.',
      );
    }
    if (item.status == TrackedEquipmentStatus.pendingTransfer ||
        (item.pendingTransferToUserId != null &&
            item.pendingTransferToUserId!.isNotEmpty)) {
      return const CirculationValidationResult.invalid(
        'A custody transfer is already pending for this item.',
      );
    }
    if (item.status != TrackedEquipmentStatus.issued &&
        item.status != TrackedEquipmentStatus.inUse &&
        item.status != TrackedEquipmentStatus.keptOvernight) {
      return CirculationValidationResult.invalid(
        'Equipment in status ${item.status.label} cannot be transferred.',
      );
    }
    if (targetUserId.trim().isEmpty || targetUserId == actorUid) {
      return const CirculationValidationResult.invalid(
        'Please select a different eligible society resident.',
      );
    }
    return const CirculationValidationResult.valid();
  }

  /// Validates accepting a pending custody transfer.
  static CirculationValidationResult validateAcceptTransfer({
    required TrackedEquipmentItem item,
    required String actorUid,
  }) {
    if (item.status != TrackedEquipmentStatus.pendingTransfer) {
      return const CirculationValidationResult.invalid(
        'No pending custody transfer exists for this item.',
      );
    }
    if (item.pendingTransferToUserId != actorUid) {
      return const CirculationValidationResult.invalid(
        'Only the designated receiving resident can accept this transfer.',
      );
    }
    return const CirculationValidationResult.valid();
  }

  /// Validates rejecting a pending custody transfer.
  static CirculationValidationResult validateRejectTransfer({
    required TrackedEquipmentItem item,
    required String actorUid,
  }) {
    if (item.status != TrackedEquipmentStatus.pendingTransfer) {
      return const CirculationValidationResult.invalid(
        'No pending custody transfer exists for this item.',
      );
    }
    if (item.pendingTransferToUserId != actorUid) {
      return const CirculationValidationResult.invalid(
        'Only the designated receiving resident can reject this transfer.',
      );
    }
    return const CirculationValidationResult.valid();
  }

  /// Validates cancelling a pending custody transfer (initiator or admin).
  static CirculationValidationResult validateCancelTransfer({
    required TrackedEquipmentItem item,
    required String actorUid,
    required CommunityRole actorRole,
  }) {
    if (item.status != TrackedEquipmentStatus.pendingTransfer) {
      return const CirculationValidationResult.invalid(
        'No pending custody transfer exists for this item.',
      );
    }
    final isInitiator = item.pendingTransferByUserId == actorUid ||
        item.currentCustodianId == actorUid;
    if (!isInitiator && !RolePermissions.canResolveDisputedTransfer(actorRole)) {
      return const CirculationValidationResult.invalid(
        'Only the initiating custodian or an administrator can cancel this transfer.',
      );
    }
    return const CirculationValidationResult.valid();
  }

  /// Validates keeping equipment overnight.
  static CirculationValidationResult validateKeepOvernight({
    required TrackedEquipmentItem item,
    required String actorUid,
    required DateTime expectedReturnAt,
    required DateTime now,
  }) {
    if (item.isRetired) {
      return const CirculationValidationResult.invalid(
        'Retired equipment cannot be kept overnight.',
      );
    }
    if (item.currentCustodianId != actorUid) {
      return const CirculationValidationResult.invalid(
        'Only the current custodian can mark equipment as kept overnight.',
      );
    }
    if (item.status == TrackedEquipmentStatus.pendingTransfer) {
      return const CirculationValidationResult.invalid(
        'Resolve or cancel the pending transfer before keeping overnight.',
      );
    }
    if (item.status != TrackedEquipmentStatus.issued &&
        item.status != TrackedEquipmentStatus.inUse &&
        item.status != TrackedEquipmentStatus.keptOvernight) {
      return CirculationValidationResult.invalid(
        'Equipment in status ${item.status.label} cannot be kept overnight.',
      );
    }
    if (!expectedReturnAt.isAfter(now)) {
      return const CirculationValidationResult.invalid(
        'Expected return date/time must be in the future.',
      );
    }
    return const CirculationValidationResult.valid();
  }

  /// Validates a resident initiating a return request.
  static CirculationValidationResult validateReturnRequest({
    required TrackedEquipmentItem item,
    required String actorUid,
  }) {
    if (item.currentCustodianId != actorUid) {
      return const CirculationValidationResult.invalid(
        'Only the current custodian can request a return.',
      );
    }
    if (item.status == TrackedEquipmentStatus.pendingTransfer) {
      return const CirculationValidationResult.invalid(
        'Cancel the pending transfer before returning to security.',
      );
    }
    if (item.status != TrackedEquipmentStatus.issued &&
        item.status != TrackedEquipmentStatus.inUse &&
        item.status != TrackedEquipmentStatus.keptOvernight) {
      return CirculationValidationResult.invalid(
        'Equipment in status ${item.status.label} cannot be returned.',
      );
    }
    return const CirculationValidationResult.valid();
  }

  /// Validates security confirming physical return of equipment.
  static CirculationValidationResult validateConfirmReturn({
    required TrackedEquipmentItem item,
    required CommunityRole actorRole,
  }) {
    if (!RolePermissions.canOperateSecurityDesk(actorRole)) {
      return const CirculationValidationResult.invalid(
        'Only authorized security staff or society admins can confirm physical return.',
      );
    }
    if (item.isRetired) {
      return const CirculationValidationResult.invalid(
        'Retired equipment cannot be returned to active inventory.',
      );
    }
    if (item.status == TrackedEquipmentStatus.available &&
        item.currentLocationType == EquipmentLocationType.securityDesk) {
      return const CirculationValidationResult.invalid(
        'This item is already at the security desk.',
      );
    }
    return const CirculationValidationResult.valid();
  }

  /// Validates permanently retiring / discarding an equipment item.
  static CirculationValidationResult validateRetire({
    required TrackedEquipmentItem item,
    required CommunityRole actorRole,
  }) {
    if (!RolePermissions.canApproveEquipmentRetirement(actorRole)) {
      return const CirculationValidationResult.invalid(
        'Only authorized administrators or equipment managers can retire equipment.',
      );
    }
    if (item.isRetired) {
      return const CirculationValidationResult.invalid(
        'This equipment item is already retired.',
      );
    }
    if (item.status == TrackedEquipmentStatus.pendingTransfer) {
      return const CirculationValidationResult.invalid(
        'A pending custody transfer must be resolved before retirement.',
      );
    }
    if (item.status == TrackedEquipmentStatus.missing) {
      return const CirculationValidationResult.invalid(
        'Missing items must be handled through the Missing workflow rather than physical retirement.',
      );
    }
    if (item.isWithResident ||
        (item.currentCustodianId != null &&
            item.currentCustodianId!.isNotEmpty)) {
      return const CirculationValidationResult.invalid(
        'Equipment currently in a resident\'s possession must be returned to security or physically inspected before retirement.',
      );
    }
    return const CirculationValidationResult.valid();
  }

  /// Validates reinstating a retired equipment item (admin/owner only).
  static CirculationValidationResult validateReinstate({
    required TrackedEquipmentItem item,
    required CommunityRole actorRole,
    required String reason,
  }) {
    if (!RolePermissions.canReinstateRetiredEquipment(actorRole)) {
      return const CirculationValidationResult.invalid(
        'Only a society owner or administrator can reinstate retired equipment.',
      );
    }
    if (!item.isRetired) {
      return const CirculationValidationResult.invalid(
        'Only retired equipment can be reinstated.',
      );
    }
    if (reason.trim().isEmpty) {
      return const CirculationValidationResult.invalid(
        'A reason is required to reinstate retired equipment.',
      );
    }
    return const CirculationValidationResult.valid();
  }

  /// Returns whether [item] is currently overdue.
  /// Overdue items retain their actual custodian and are NEVER auto-returned.
  static bool isItemOverdue(TrackedEquipmentItem item, {DateTime? now}) {
    if (item.expectedReturnAt == null) return false;
    if (item.status != TrackedEquipmentStatus.issued &&
        item.status != TrackedEquipmentStatus.inUse &&
        item.status != TrackedEquipmentStatus.keptOvernight &&
        item.status != TrackedEquipmentStatus.pendingTransfer) {
      return false;
    }
    final current = (now ?? DateTime.now()).toUtc();
    return current.isAfter(item.expectedReturnAt!.toUtc());
  }

  /// Computes dashboard metrics across [items].
  static CirculationDashboardMetrics computeMetrics(
    List<TrackedEquipmentItem> items, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    var available = 0;
    var issued = 0;
    var inUse = 0;
    var keptOvernight = 0;
    var pendingTransfer = 0;
    var overdue = 0;
    var maintenance = 0;
    var missing = 0;
    var retired = 0;

    for (final item in items) {
      if (isItemOverdue(item, now: current)) {
        overdue++;
      }
      switch (item.status) {
        case TrackedEquipmentStatus.available:
          available++;
        case TrackedEquipmentStatus.issued:
          issued++;
        case TrackedEquipmentStatus.inUse:
          inUse++;
        case TrackedEquipmentStatus.keptOvernight:
          keptOvernight++;
        case TrackedEquipmentStatus.pendingTransfer:
          pendingTransfer++;
        case TrackedEquipmentStatus.maintenance:
          maintenance++;
        case TrackedEquipmentStatus.missing:
          missing++;
        case TrackedEquipmentStatus.retired:
          retired++;
      }
    }

    return CirculationDashboardMetrics(
      totalPurchased: items.length,
      activeCount: items.length - retired,
      availableCount: available,
      issuedCount: issued,
      inUseCount: inUse,
      keptOvernightCount: keptOvernight,
      pendingTransferCount: pendingTransfer,
      overdueCount: overdue,
      maintenanceCount: maintenance,
      missingCount: missing,
      retiredCount: retired,
    );
  }

  /// Generates a CSV string for inventory and retirement reporting.
  static String generateInventoryCsv(List<TrackedEquipmentItem> items) {
    final buffer = StringBuffer();
    buffer.writeln(
      'Item Number,Name,Category,Status,Condition,Location,Custodian,Circulation Count,Expected Return,Retired At,Retirement Reason',
    );
    for (final item in items) {
      final fields = [
        item.itemNumber,
        item.name,
        item.categoryName,
        item.status.value,
        item.condition.value,
        item.currentLocationType.value,
        item.currentCustodianName ?? 'Security Desk',
        item.circulationCount.toString(),
        item.expectedReturnAt?.toIso8601String() ?? '',
        item.retiredAt?.toIso8601String() ?? '',
        item.retirementReason ?? '',
      ].map(_csvEscape).join(',');
      buffer.writeln(fields);
    }
    return buffer.toString();
  }

  static String _csvEscape(String value) {
    final escaped = value.replaceAll('"', '""');
    if (escaped.contains(',') || escaped.contains('"') || escaped.contains('\n')) {
      return '"$escaped"';
    }
    return escaped;
  }
}
