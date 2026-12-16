import 'dart:math';

import 'package:societyplay/data/models/pooling_equipment_models.dart';

/// Result of computing equipment availability for a requested time window.
class EquipmentAvailabilityResult {
  const EquipmentAvailabilityResult({
    required this.totalQuantity,
    required this.maxConcurrentAllocation,
    required this.availableQuantity,
    required this.requestedQuantity,
    required this.isAvailable,
    this.unavailableReason,
  });

  final int totalQuantity;
  final int maxConcurrentAllocation;
  final int availableQuantity;
  final int requestedQuantity;
  final bool isAvailable;
  final String? unavailableReason;
}

class _SweepEvent {
  const _SweepEvent(this.timeMs, this.delta);

  final int timeMs;
  final int delta;
}

/// Pure, deterministic availability engine using a sweep-line algorithm over
/// time boundaries to compute maximum concurrent equipment allocation.
class EquipmentAvailabilityEngine {
  const EquipmentAvailabilityEngine._();

  static const Set<String> _nonAllocatingStatuses = {
    'returned',
    'completed',
    'cancelled',
    'expired',
  };

  static const Set<String> _nonBookableEquipmentStatuses = {
    'maintenance',
    'retired',
    'lost',
    'unavailable',
  };

  /// Computes live availability for [equipment] over `[requestedStartAt, requestedEndAt)`.
  static EquipmentAvailabilityResult calculate({
    required EquipmentItem equipment,
    required List<EquipmentTransaction> transactions,
    required DateTime requestedStartAt,
    required DateTime requestedEndAt,
    int requestedQuantity = 1,
    DateTime? now,
  }) {
    final startUtc = requestedStartAt.toUtc();
    final endUtc = requestedEndAt.toUtc();
    final nowUtc = (now ?? DateTime.now()).toUtc();
    final total = equipment.totalQuantity;

    if (!endUtc.isAfter(startUtc)) {
      return EquipmentAvailabilityResult(
        totalQuantity: total,
        maxConcurrentAllocation: 0,
        availableQuantity: 0,
        requestedQuantity: requestedQuantity,
        isAvailable: false,
        unavailableReason: 'End time must be after start time.',
      );
    }

    if (requestedQuantity < 1) {
      return EquipmentAvailabilityResult(
        totalQuantity: total,
        maxConcurrentAllocation: 0,
        availableQuantity: 0,
        requestedQuantity: requestedQuantity,
        isAvailable: false,
        unavailableReason: 'Quantity must be at least 1.',
      );
    }

    if (_nonBookableEquipmentStatuses.contains(equipment.status) || total <= 0) {
      return EquipmentAvailabilityResult(
        totalQuantity: total,
        maxConcurrentAllocation: total,
        availableQuantity: 0,
        requestedQuantity: requestedQuantity,
        isAvailable: false,
        unavailableReason: equipment.status == 'maintenance'
            ? 'Equipment is currently under maintenance.'
            : 'Equipment is currently unavailable.',
      );
    }

    final reqStartMs = startUtc.millisecondsSinceEpoch;
    final reqEndMs = endUtc.millisecondsSinceEpoch;
    final nowMs = nowUtc.millisecondsSinceEpoch;

    final events = <_SweepEvent>[];

    for (final tx in transactions) {
      if (!isAllocatingTransaction(tx, now: nowUtc)) continue;

      final txStartMs = tx.startAt.toUtc().millisecondsSinceEpoch;
      var txEndMs = tx.endAt.toUtc().millisecondsSinceEpoch;

      // Unreturned overdue physical borrowings continue to occupy units until
      // they are actually returned.
      if ((tx.status == 'borrowed' || tx.status == 'overdue') &&
          txEndMs <= nowMs) {
        txEndMs = max(txEndMs, reqEndMs);
      }

      // Interval overlap: existing.startAt < requestedEndAt && existing.endAt > requestedStartAt
      if (txStartMs < reqEndMs && txEndMs > reqStartMs) {
        final clampedStart = max(txStartMs, reqStartMs);
        final clampedEnd = min(txEndMs, reqEndMs);
        if (clampedStart < clampedEnd) {
          events.add(_SweepEvent(clampedStart, tx.quantity));
          events.add(_SweepEvent(clampedEnd, -tx.quantity));
        }
      }
    }

    // Sort by timestamp ascending; process releases (-delta) before
    // acquisitions (+delta) at identical timestamps so back-to-back bookings
    // do not double-count.
    events.sort((a, b) {
      final timeCmp = a.timeMs.compareTo(b.timeMs);
      if (timeCmp != 0) return timeCmp;
      return a.delta.compareTo(b.delta);
    });

    var currentAllocated = 0;
    var maxConcurrent = 0;
    for (final event in events) {
      currentAllocated += event.delta;
      if (currentAllocated > maxConcurrent) {
        maxConcurrent = currentAllocated;
      }
    }

    final available = max(0, total - maxConcurrent);
    final isAvailable = available >= requestedQuantity;

    return EquipmentAvailabilityResult(
      totalQuantity: total,
      maxConcurrentAllocation: maxConcurrent,
      availableQuantity: available,
      requestedQuantity: requestedQuantity,
      isAvailable: isAvailable,
      unavailableReason: isAvailable
          ? null
          : 'Only $available of $total unit(s) available for the selected time window.',
    );
  }

  /// Returns whether [tx] actively holds inventory at [now].
  static bool isAllocatingTransaction(
    EquipmentTransaction tx, {
    DateTime? now,
  }) {
    if (_nonAllocatingStatuses.contains(tx.status)) return false;

    final nowUtc = (now ?? DateTime.now()).toUtc();
    if (tx.status == 'reserved') {
      final deadline = tx.collectionDeadlineAt?.toUtc();
      if (deadline != null && nowUtc.isAfter(deadline)) {
        return false;
      }
    }
    return true;
  }

  /// Convenience helper for "currently available" (next 1 minute).
  static int currentAvailableQuantity({
    required EquipmentItem equipment,
    required List<EquipmentTransaction> transactions,
    DateTime? now,
  }) {
    final nowUtc = (now ?? DateTime.now()).toUtc();
    return calculate(
      equipment: equipment,
      transactions: transactions,
      requestedStartAt: nowUtc,
      requestedEndAt: nowUtc.add(const Duration(minutes: 1)),
      requestedQuantity: 1,
      now: nowUtc,
    ).availableQuantity;
  }
}
