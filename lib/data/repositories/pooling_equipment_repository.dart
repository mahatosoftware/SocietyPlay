import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:societyplay/core/constants/app_constants.dart';
import 'package:societyplay/core/constants/role_permissions.dart';
import 'package:societyplay/core/errors/app_exception.dart';
import 'package:societyplay/core/utils/code_generator.dart';
import 'package:societyplay/data/models/pooling_equipment_models.dart';
import 'package:societyplay/data/services/equipment_availability_engine.dart';

class PoolingEquipmentRepository {
  PoolingEquipmentRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> _purchasesRef(String communityId) =>
      _firestore
          .collection(AppConstants.societiesCollection)
          .doc(communityId)
          .collection(AppConstants.purchasesSubcollection);

  CollectionReference<Map<String, dynamic>> _equipmentRef(String communityId) =>
      _firestore
          .collection(AppConstants.societiesCollection)
          .doc(communityId)
          .collection(AppConstants.equipmentSubcollection);

  // Group Purchases
  Stream<List<GroupPurchase>> watchPurchases(
    String communityId, {
    List<String> allowedGroupIds = const [''],
  }) {
    final ids = allowedGroupIds.isEmpty
        ? const ['']
        : allowedGroupIds.take(30).toList();
    return _purchasesRef(communityId)
        .where('groupId', whereIn: ids)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => GroupPurchase.fromFirestore(d, communityId))
          .toList();
      list.sort((a, b) =>
          (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
      return list;
    });
  }

  Stream<GroupPurchase?> watchPurchase(String communityId, String purchaseId) {
    return _purchasesRef(communityId).doc(purchaseId).snapshots().map(
          (doc) =>
              doc.exists ? GroupPurchase.fromFirestore(doc, communityId) : null,
        );
  }

  Future<String> createPurchase({
    required String communityId,
    String groupId = '',
    String category = 'sports_gear',
    required String title,
    required String description,
    required String createdBy,
    required double targetAmount,
    required String contributionMode,
    DateTime? deadline,
  }) async {
    try {
      var ref = _purchasesRef(communityId).doc(CodeGenerator.generateId(length: 8));
      for (var i = 0; i < 5; i++) {
        final existing = await ref.get();
        if (!existing.exists) break;
        ref = _purchasesRef(communityId).doc(CodeGenerator.generateId(length: 8));
      }
      await ref.set({
        'groupId': groupId,
        'category': category,
        'title': title.trim(),
        'description': description.trim(),
        'createdBy': createdBy,
        'targetAmount': targetAmount,
        'collectedAmount': 0.0,
        'contributionMode': contributionMode,
        if (deadline != null) 'deadline': Timestamp.fromDate(deadline),
        'status': 'open',
        'participants': [createdBy],
        'receiptUrls': <String>[],
        'createdAt': FieldValue.serverTimestamp(),
      });
      return ref.id;
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> joinPurchase({
    required String communityId,
    required String purchaseId,
    required String userId,
  }) async {
    try {
      await _purchasesRef(communityId).doc(purchaseId).update({
        'participants': FieldValue.arrayUnion([userId]),
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> addReceiptReference({
    required String communityId,
    required String purchaseId,
    required String receiptReference,
  }) async {
    try {
      await _purchasesRef(communityId).doc(purchaseId).update({
        'receiptUrls': FieldValue.arrayUnion([receiptReference.trim()]),
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Stream<List<Contribution>> watchContributions(
    String communityId,
    String purchaseId,
  ) {
    return _purchasesRef(communityId)
        .doc(purchaseId)
        .collection(AppConstants.contributionsSubcollection)
        .snapshots()
        .map((snap) => snap.docs.map(Contribution.fromFirestore).toList());
  }

  Future<void> setPledgedAmount({
    required String communityId,
    required String purchaseId,
    required String userId,
    required double pledgedAmount,
  }) async {
    try {
      await _purchasesRef(communityId)
          .doc(purchaseId)
          .collection('participants')
          .doc(userId)
          .update({
        'pledgedAmount': pledgedAmount,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> setExpectedShare({
    required String communityId,
    required String purchaseId,
    required String targetUserId,
    required double expectedAmount,
  }) async {
    try {
      final actorId = _auth.currentUser?.uid;
      if (actorId == null) throw AppException('Authentication required.');

      final purchaseRef = _purchasesRef(communityId).doc(purchaseId);
      final targetMemberRef = _firestore
          .collection(AppConstants.societiesCollection)
          .doc(communityId)
          .collection(AppConstants.membersSubcollection)
          .doc(targetUserId);

      await _firestore.runTransaction((tx) async {
        final targetMemberSnap = await tx.get(targetMemberRef);
        final contribRef = purchaseRef
            .collection(AppConstants.contributionsSubcollection)
            .doc(targetUserId);
        final prevSnap = await tx.get(contribRef);
        final prevPaid = prevSnap.exists
            ? ((prevSnap.data()?['paidAmount'] as num?)?.toDouble() ?? 0.0)
            : 0.0;

        var paymentStatus = 'pending';
        if (prevPaid >= expectedAmount && expectedAmount > 0) {
          paymentStatus = 'paid';
        } else if (prevPaid > 0) {
          paymentStatus = 'partiallyPaid';
        }

        tx.set(
          contribRef,
          {
            'userId': targetUserId,
            'displayName': targetMemberSnap.data()?['displayName'] ?? '',
            'expectedAmount': expectedAmount,
            'paidAmount': prevPaid,
            'paymentStatus': paymentStatus,
            'confirmedBy': actorId,
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> markPaymentPendingConfirmation({
    required String communityId,
    required String purchaseId,
    required String userId,
    required String displayName,
    required double expectedAmount,
    required double paidAmount,
    String paymentMethod = 'UPI',
    String transactionReference = '',
  }) async {
    try {
      final contribRef = _purchasesRef(communityId)
          .doc(purchaseId)
          .collection(AppConstants.contributionsSubcollection)
          .doc(userId);
      final now = FieldValue.serverTimestamp();
      await contribRef.set(
        {
          'userId': userId,
          'displayName': displayName,
          'expectedAmount': expectedAmount,
          'paidAmount': paidAmount,
          'paymentStatus': 'pendingConfirmation',
          'paymentMethod': paymentMethod.trim(),
          'transactionReference': transactionReference.trim().isNotEmpty
              ? transactionReference.trim()
              : null,
          'paidAt': now,
          'updatedAt': now,
        },
        SetOptions(merge: true),
      );
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> confirmContribution({
    required String communityId,
    required String purchaseId,
    required String targetUserId,
    required double expectedAmount,
    required double paidAmount,
    String paymentMethod = 'UPI/Cash',
    String transactionReference = '',
  }) async {
    try {
      final actorId = _auth.currentUser?.uid;
      if (actorId == null) throw AppException('Authentication required.');

      final purchaseRef = _purchasesRef(communityId).doc(purchaseId);
      final targetMemberRef = _firestore
          .collection(AppConstants.societiesCollection)
          .doc(communityId)
          .collection(AppConstants.membersSubcollection)
          .doc(targetUserId);

      await _firestore.runTransaction((tx) async {
        final [purchaseSnap, targetMemberSnap] = await Future.wait([
          tx.get(purchaseRef),
          tx.get(targetMemberRef),
        ]);
        if (!purchaseSnap.exists) {
          throw AppException('Group purchase not found.');
        }
        if (!targetMemberSnap.exists) {
          throw AppException('Target member not found.');
        }

        final contribRef = purchaseRef
            .collection(AppConstants.contributionsSubcollection)
            .doc(targetUserId);
        final prevSnap = await tx.get(contribRef);
        final prevData = prevSnap.data();
        final prevStatus = prevData?['paymentStatus'] as String?;
        final prevConfirmedPaid = (prevSnap.exists &&
                (prevStatus == 'paid' || prevStatus == 'partiallyPaid'))
            ? ((prevData?['paidAmount'] as num?)?.toDouble() ?? 0.0)
            : 0.0;

        var paymentStatus = 'pending';
        if (paidAmount >= expectedAmount && paidAmount > 0) {
          paymentStatus = 'paid';
        } else if (paidAmount > 0) {
          paymentStatus = 'partiallyPaid';
        }

        final now = FieldValue.serverTimestamp();
        tx.set(
          contribRef,
          {
            'userId': targetUserId,
            'displayName': targetMemberSnap.data()?['displayName'] ?? '',
            'expectedAmount': expectedAmount,
            'paidAmount': paidAmount,
            'paymentStatus': paymentStatus,
            'paymentMethod': paymentMethod.trim(),
            'transactionReference': transactionReference.trim().isNotEmpty
                ? transactionReference.trim()
                : null,
            'confirmedBy': actorId,
            'paidAt': paidAmount > 0 ? now : null,
            'updatedAt': now,
          },
          SetOptions(merge: true),
        );

        final delta = paidAmount - prevConfirmedPaid;
        tx.update(purchaseRef, {
          'collectedAmount': FieldValue.increment(delta),
          'participants': FieldValue.arrayUnion([targetUserId]),
        });
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> updatePurchase({
    required String communityId,
    required String purchaseId,
    required String groupId,
    String category = 'sports_gear',
    required String title,
    required String description,
    required double targetAmount,
    required String contributionMode,
    DateTime? deadline,
  }) async {
    try {
      await _purchasesRef(communityId).doc(purchaseId).update({
        'groupId': groupId,
        'category': category,
        'title': title.trim(),
        'description': description.trim(),
        'targetAmount': targetAmount,
        'contributionMode': contributionMode,
        'deadline': deadline != null ? Timestamp.fromDate(deadline) : null,
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> closePurchase({
    required String communityId,
    required String purchaseId,
    String status = 'closed',
  }) async {
    try {
      await _purchasesRef(communityId).doc(purchaseId).update({'status': status});
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> setPayee({
    required String communityId,
    required String purchaseId,
    String? payeeUid,
    required String payeeName,
    required String payeePaymentDetails,
  }) async {
    try {
      await _purchasesRef(communityId).doc(purchaseId).update({
        'payeeUid': ?payeeUid,
        'payeeName': payeeName.trim(),
        'payeePaymentDetails': payeePaymentDetails.trim(),
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  // Campaign Interest & Confirmation
  Stream<List<PoolParticipant>> watchParticipants(
    String communityId,
    String purchaseId,
  ) {
    return _purchasesRef(communityId)
        .doc(purchaseId)
        .collection('participants')
        .snapshots()
        .map((snap) => snap.docs.map(PoolParticipant.fromFirestore).toList());
  }

  Future<void> setParticipationStatus({
    required String communityId,
    required String purchaseId,
    required String userId,
    required String displayName,
    required String username,
    required String status, // 'interested' | 'maybe' | 'confirmed'
    int quantity = 1,
    String notes = '',
  }) async {
    try {
      final purchaseRef = _purchasesRef(communityId).doc(purchaseId);
      final partRef = purchaseRef.collection('participants').doc(userId);
      final batch = _firestore.batch();
      final now = FieldValue.serverTimestamp();
      batch.set(
        partRef,
        {
          'userId': userId,
          'displayName': displayName,
          'username': username,
          'quantity': quantity,
          'participationStatus': status,
          'notes': notes.trim(),
          'joinedAt': now,
          'updatedAt': now,
        },
        SetOptions(merge: true),
      );
      batch.update(purchaseRef, {
        'participants': FieldValue.arrayUnion([userId]),
      });
      await batch.commit();
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> confirmParticipation({
    required String communityId,
    required String purchaseId,
    required String userId,
  }) async {
    try {
      await _purchasesRef(communityId)
          .doc(purchaseId)
          .collection('participants')
          .doc(userId)
          .update({
        'participationStatus': 'confirmed',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> withdrawParticipation({
    required String communityId,
    required String purchaseId,
    required String userId,
  }) async {
    try {
      final purchaseRef = _purchasesRef(communityId).doc(purchaseId);
      final partRef = purchaseRef.collection('participants').doc(userId);
      final batch = _firestore.batch();
      batch.update(partRef, {
        'participationStatus': 'withdrawn',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      batch.update(purchaseRef, {
        'participants': FieldValue.arrayRemove([userId]),
      });
      await batch.commit();
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  // Vendor Quotations
  Stream<List<VendorQuotation>> watchQuotations(
    String communityId,
    String purchaseId,
  ) {
    return _purchasesRef(communityId)
        .doc(purchaseId)
        .collection('quotations')
        .snapshots()
        .map((snap) => snap.docs.map(VendorQuotation.fromFirestore).toList());
  }

  Future<void> addQuotation({
    required String communityId,
    required String purchaseId,
    required String providerName,
    required double pricePerUnit,
    required double totalEstimate,
    String notes = '',
    required String createdBy,
  }) async {
    try {
      final ref = _purchasesRef(communityId)
          .doc(purchaseId)
          .collection('quotations')
          .doc();
      await ref.set({
        'quotationId': ref.id,
        'providerName': providerName.trim(),
        'pricePerUnit': pricePerUnit,
        'totalEstimate': totalEstimate,
        'notes': notes.trim(),
        'isSelected': false,
        'createdBy': createdBy,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> selectQuotation({
    required String communityId,
    required String purchaseId,
    required VendorQuotation quotation,
    required List<VendorQuotation> allQuotations,
  }) async {
    try {
      final purchaseRef = _purchasesRef(communityId).doc(purchaseId);
      final batch = _firestore.batch();
      for (final q in allQuotations) {
        batch.update(
          purchaseRef.collection('quotations').doc(q.quotationId),
          {'isSelected': q.quotationId == quotation.quotationId},
        );
      }
      batch.update(purchaseRef, {
        'selectedQuotationId': quotation.quotationId,
        'selectedQuotationPrice': quotation.pricePerUnit,
        'status': 'confirmationPending',
      });
      await batch.commit();
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  static const List<String> _allocatingStatuses = [
    'reserved',
    'borrowed',
    'overdue',
    'active',
  ];

  DocumentReference<Map<String, dynamic>> _inventoryControlRef(
    String communityId,
    String equipmentId,
  ) =>
      _equipmentRef(communityId)
          .doc(equipmentId)
          .collection('control')
          .doc('inventory');

  // Equipment
  Stream<List<EquipmentItem>> watchEquipment(String communityId) {
    return _equipmentRef(communityId).snapshots().map(
          (snap) => snap.docs
              .map((d) => EquipmentItem.fromFirestore(d, communityId))
              .toList(),
        );
  }

  Stream<EquipmentItem?> watchEquipmentItem(
    String communityId,
    String equipmentId,
  ) {
    return _equipmentRef(communityId).doc(equipmentId).snapshots().map(
          (doc) => doc.exists
              ? EquipmentItem.fromFirestore(doc, communityId)
              : null,
        );
  }

  Stream<List<EquipmentTransaction>> watchEquipmentTransactions(
    String communityId,
    String equipmentId,
  ) {
    return _equipmentRef(communityId)
        .doc(equipmentId)
        .collection(AppConstants.transactionsSubcollection)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map(
                (d) => EquipmentTransaction.fromFirestore(
                  d,
                  equipmentIdOverride: equipmentId,
                ),
              )
              .toList(),
        );
  }

  /// Streams all equipment transactions across a community by combining each
  /// equipment item's `transactions` subcollection stream.
  Stream<List<EquipmentTransaction>> watchCommunityEquipmentTransactions(
    String communityId,
  ) {
    return Stream<List<EquipmentTransaction>>.multi((controller) {
      StreamSubscription<List<EquipmentItem>>? equipSub;
      final txSubs = <String, StreamSubscription<List<EquipmentTransaction>>>{};
      final byEquipment = <String, List<EquipmentTransaction>>{};

      void emit() {
        if (controller.isClosed) return;
        final combined = byEquipment.values.expand((e) => e).toList()
          ..sort((a, b) => b.startAt.compareTo(a.startAt));
        controller.add(combined);
      }

      equipSub = watchEquipment(communityId).listen(
        (items) {
          final currentIds = items.map((e) => e.equipmentId).toSet();
          final removedIds =
              txSubs.keys.where((id) => !currentIds.contains(id)).toList();
          for (final id in removedIds) {
            txSubs.remove(id)?.cancel();
            byEquipment.remove(id);
          }

          if (items.isEmpty) {
            emit();
            return;
          }

          for (final item in items) {
            if (txSubs.containsKey(item.equipmentId)) continue;
            txSubs[item.equipmentId] =
                watchEquipmentTransactions(communityId, item.equipmentId)
                    .listen(
              (txs) {
                byEquipment[item.equipmentId] = txs;
                emit();
              },
              onError: controller.addError,
            );
          }
        },
        onError: controller.addError,
      );

      controller.onCancel = () async {
        await equipSub?.cancel();
        for (final sub in txSubs.values) {
          await sub.cancel();
        }
      };
    });
  }

  Future<String> addEquipment({
    required String communityId,
    String groupId = '',
    required String name,
    required String category,
    required String description,
    required int quantity,
    String condition = 'good',
    String ownershipType = 'society',
    int collectionGraceMinutes = 30,
    required String createdBy,
  }) async {
    try {
      final ref = _equipmentRef(communityId).doc();
      final controlRef = _inventoryControlRef(communityId, ref.id);
      final now = FieldValue.serverTimestamp();
      final batch = _firestore.batch();
      batch.set(ref, {
        'groupId': groupId,
        'name': name.trim(),
        'category': category,
        'description': description.trim(),
        'totalQuantity': quantity,
        'quantity': quantity,
        'availableQuantity': quantity,
        'condition': condition,
        'ownershipType': ownershipType,
        'collectionGraceMinutes': collectionGraceMinutes,
        'createdBy': createdBy,
        'status': 'available',
        'updatedAt': now,
      });
      batch.set(controlRef, {
        'equipmentId': ref.id,
        'totalQuantity': quantity,
        'version': 0,
        'activeAllocationCount': 0,
        'lastTransactionId': null,
        'updatedAt': now,
      });
      await batch.commit();
      return ref.id;
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> setEquipmentMaintenance({
    required String communityId,
    required String equipmentId,
    required bool inMaintenance,
  }) async {
    try {
      await _requireStaffMember(communityId);
      await _equipmentRef(communityId).doc(equipmentId).update({
        'status': inMaintenance ? 'maintenance' : 'available',
        if (!inMaintenance) 'condition': 'good',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<EquipmentAvailabilityResult> checkAvailability({
    required String communityId,
    required String equipmentId,
    required DateTime requestedStartAt,
    required DateTime requestedEndAt,
    int requestedQuantity = 1,
  }) async {
    try {
      final equipSnap =
          await _equipmentRef(communityId).doc(equipmentId).get();
      if (!equipSnap.exists) {
        throw AppException('Equipment not found.');
      }
      final equipment = EquipmentItem.fromFirestore(equipSnap, communityId);
      final activeSnap = await _equipmentRef(communityId)
          .doc(equipmentId)
          .collection(AppConstants.transactionsSubcollection)
          .where('status', whereIn: _allocatingStatuses)
          .get();
      final txs = activeSnap.docs
          .map(
            (d) => EquipmentTransaction.fromFirestore(
              d,
              equipmentIdOverride: equipmentId,
            ),
          )
          .toList();

      return EquipmentAvailabilityEngine.calculate(
        equipment: equipment,
        transactions: txs,
        requestedStartAt: requestedStartAt,
        requestedEndAt: requestedEndAt,
        requestedQuantity: requestedQuantity,
      );
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  /// Reserves equipment for a future date and time window (`status: 'reserved'`).
  Future<String> reserveEquipment({
    required String communityId,
    required String equipmentId,
    required int quantity,
    required DateTime startAt,
    required Duration duration,
    String notes = '',
  }) async {
    final startUtc = startAt.toUtc();
    final nowUtc = DateTime.now().toUtc();
    if (startUtc.isBefore(nowUtc.subtract(const Duration(minutes: 1)))) {
      throw AppException('Reservation start time must be in the future.');
    }
    if (duration <= Duration.zero) {
      throw AppException('Duration must be greater than zero.');
    }
    if (quantity < 1) {
      throw AppException('Quantity must be at least 1.');
    }

    return _createAtomicBooking(
      communityId: communityId,
      equipmentId: equipmentId,
      transactionType: 'reserve',
      quantity: quantity,
      startAtUtc: startUtc,
      endAtUtc: startUtc.add(duration),
      notes: notes,
    );
  }

  /// Immediately borrows equipment (`status: 'borrowed'`) starting now.
  Future<String> borrowEquipment({
    required String communityId,
    required String equipmentId,
    required int quantity,
    required Duration duration,
    String notes = '',
  }) async {
    if (duration <= Duration.zero) {
      throw AppException('Duration must be greater than zero.');
    }
    if (quantity < 1) {
      throw AppException('Quantity must be at least 1.');
    }
    final nowUtc = DateTime.now().toUtc();
    return _createAtomicBooking(
      communityId: communityId,
      equipmentId: equipmentId,
      transactionType: 'borrow',
      quantity: quantity,
      startAtUtc: nowUtc,
      endAtUtc: nowUtc.add(duration),
      notes: notes,
    );
  }

  /// Backward-compatible wrapper that delegates to [reserveEquipment] or
  /// [borrowEquipment].
  Future<String> reserveOrBorrowEquipment({
    required String communityId,
    required String equipmentId,
    required String transactionType,
    int quantity = 1,
    required DateTime reservedFrom,
    required DateTime reservedUntil,
    String notes = '',
  }) {
    final duration = reservedUntil.difference(reservedFrom);
    if (transactionType == 'borrow') {
      return borrowEquipment(
        communityId: communityId,
        equipmentId: equipmentId,
        quantity: quantity,
        duration: duration,
        notes: notes,
      );
    }
    return reserveEquipment(
      communityId: communityId,
      equipmentId: equipmentId,
      quantity: quantity,
      startAt: reservedFrom,
      duration: duration,
      notes: notes,
    );
  }

  Future<String> _createAtomicBooking({
    required String communityId,
    required String equipmentId,
    required String transactionType,
    required int quantity,
    required DateTime startAtUtc,
    required DateTime endAtUtc,
    required String notes,
  }) async {
    try {
      final uid = _auth.currentUser?.uid;
      if (uid == null) throw AppException('Authentication required.');

      final memberSnap = await _firestore
          .collection(AppConstants.societiesCollection)
          .doc(communityId)
          .collection(AppConstants.membersSubcollection)
          .doc(uid)
          .get();
      if (!memberSnap.exists) throw AppException('Membership not found.');
      final memberData = memberSnap.data()!;
      if (memberData['membershipStatus'] != 'active') {
        throw AppException('Active community membership required.');
      }

      final equipRef = _equipmentRef(communityId).doc(equipmentId);
      final controlRef = _inventoryControlRef(communityId, equipmentId);
      final activeTxQuery = equipRef
          .collection(AppConstants.transactionsSubcollection)
          .where('status', whereIn: _allocatingStatuses);

      return await _firestore.runTransaction((tx) async {
        final equipSnap = await tx.get(equipRef);
        if (!equipSnap.exists) throw AppException('Equipment not found.');
        final equipment = EquipmentItem.fromFirestore(equipSnap, communityId);

        final controlSnap = await tx.get(controlRef);
        final currentVersion = controlSnap.exists
            ? ((controlSnap.data()?['version'] as num?)?.toInt() ?? 0)
            : 0;

        // Note: Client SDK transactions do not support query reads, so we read
        // active transactions immediately before/during the transaction and
        // serialize concurrent mutations via the `control/inventory` document.
        final activeTxSnap = await activeTxQuery.get();
        final activeTxs = activeTxSnap.docs
            .map(
              (d) => EquipmentTransaction.fromFirestore(
                d,
                equipmentIdOverride: equipmentId,
              ),
            )
            .toList();

        final nowUtc = DateTime.now().toUtc();
        final availability = EquipmentAvailabilityEngine.calculate(
          equipment: equipment,
          transactions: activeTxs,
          requestedStartAt: startAtUtc,
          requestedEndAt: endAtUtc,
          requestedQuantity: quantity,
          now: nowUtc,
        );

        if (!availability.isAvailable) {
          throw AppException(
            availability.unavailableReason ??
                'Insufficient equipment quantity available.',
          );
        }

        final newTxRef =
            equipRef.collection(AppConstants.transactionsSubcollection).doc();
        final startTs = Timestamp.fromDate(startAtUtc);
        final endTs = Timestamp.fromDate(endAtUtc);
        final nowTs = Timestamp.fromDate(nowUtc);
        final isBorrow = transactionType == 'borrow';
        final deadlineTs = isBorrow
            ? null
            : Timestamp.fromDate(
                startAtUtc.add(
                  Duration(minutes: equipment.collectionGraceMinutes),
                ),
              );

        tx.set(newTxRef, {
          'transactionId': newTxRef.id,
          'equipmentId': equipmentId,
          'userId': uid,
          'displayName': memberData['displayName'] ?? '',
          'transactionType': transactionType,
          'status': isBorrow ? 'borrowed' : 'reserved',
          'quantity': quantity,
          'startAt': startTs,
          'endAt': endTs,
          'expectedReturnAt': endTs,
          'reservedFrom': startTs,
          'reservedUntil': endTs,
          'borrowedAt': isBorrow ? nowTs : null,
          'collectedAt': isBorrow ? nowTs : null,
          'returnedAt': null,
          'collectionDeadlineAt': deadlineTs,
          'cancelledAt': null,
          'cancelledBy': null,
          'cancellationReason': null,
          'collectedBy': isBorrow ? uid : null,
          'returnedBy': null,
          'notes': notes.trim(),
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        final activeCount = activeTxs
                .where(
                  (t) => EquipmentAvailabilityEngine.isAllocatingTransaction(
                    t,
                    now: nowUtc,
                  ),
                )
                .fold<int>(0, (total, t) => total + t.quantity) +
            quantity;

        tx.set(controlRef, {
          'equipmentId': equipmentId,
          'totalQuantity': equipment.totalQuantity,
          'version': currentVersion + 1,
          'activeAllocationCount': activeCount,
          'lastTransactionId': newTxRef.id,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        // Keep legacy summary fields synchronized for immediate list display.
        final currentAvail = isBorrow
            ? (availability.availableQuantity - quantity)
                .clamp(0, equipment.totalQuantity)
            : EquipmentAvailabilityEngine.currentAvailableQuantity(
                equipment: equipment,
                transactions: activeTxs,
                now: nowUtc,
              );
        tx.update(equipRef, {
          'availableQuantity': currentAvail,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        return newTxRef.id;
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  /// Staff-only: transitions a `reserved` transaction to `borrowed` and records
  /// actual collection time.
  Future<void> collectReservation({
    required String communityId,
    required String equipmentId,
    required String transactionId,
  }) async {
    try {
      final actor = await _requireStaffMember(communityId);
      final equipRef = _equipmentRef(communityId).doc(equipmentId);
      final controlRef = _inventoryControlRef(communityId, equipmentId);
      final txRef = equipRef
          .collection(AppConstants.transactionsSubcollection)
          .doc(transactionId);

      await _firestore.runTransaction((tx) async {
        final [equipSnap, controlSnap, txSnap] = await Future.wait([
          tx.get(equipRef),
          tx.get(controlRef),
          tx.get(txRef),
        ]);
        if (!equipSnap.exists || !txSnap.exists) {
          throw AppException('Equipment or reservation not found.');
        }

        final equipment = EquipmentItem.fromFirestore(equipSnap, communityId);
        final transaction = EquipmentTransaction.fromFirestore(
          txSnap,
          equipmentIdOverride: equipmentId,
        );
        if (transaction.status != 'reserved') {
          throw AppException(
            'Only reserved transactions can be marked as collected.',
          );
        }

        final nowUtc = DateTime.now().toUtc();
        final deadline = transaction.collectionDeadlineAt?.toUtc();
        if (deadline != null && nowUtc.isAfter(deadline)) {
          throw AppException(
            'Reservation has expired past the collection grace period.',
          );
        }

        final nowTs = Timestamp.fromDate(nowUtc);
        tx.update(txRef, {
          'status': 'borrowed',
          'borrowedAt': nowTs,
          'collectedAt': nowTs,
          'collectedBy': actor.uid,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        final currentVersion = controlSnap.exists
            ? ((controlSnap.data()?['version'] as num?)?.toInt() ?? 0)
            : 0;
        final currentActive = controlSnap.exists
            ? ((controlSnap.data()?['activeAllocationCount'] as num?)?.toInt() ??
                0)
            : 0;
        tx.set(controlRef, {
          'equipmentId': equipmentId,
          'totalQuantity': equipment.totalQuantity,
          'version': currentVersion + 1,
          'activeAllocationCount': currentActive,
          'lastTransactionId': transactionId,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  /// Cancels an upcoming `reserved` transaction. Allowed for the reserving
  /// member or authorized community staff.
  Future<void> cancelReservation({
    required String communityId,
    required String equipmentId,
    required String transactionId,
    String reason = '',
  }) async {
    try {
      final actor = await _requireActiveMember(communityId);
      final equipRef = _equipmentRef(communityId).doc(equipmentId);
      final controlRef = _inventoryControlRef(communityId, equipmentId);
      final txRef = equipRef
          .collection(AppConstants.transactionsSubcollection)
          .doc(transactionId);

      await _firestore.runTransaction((tx) async {
        final [equipSnap, controlSnap, txSnap] = await Future.wait([
          tx.get(equipRef),
          tx.get(controlRef),
          tx.get(txRef),
        ]);
        if (!equipSnap.exists || !txSnap.exists) {
          throw AppException('Equipment or reservation not found.');
        }

        final equipment = EquipmentItem.fromFirestore(equipSnap, communityId);
        final transaction = EquipmentTransaction.fromFirestore(
          txSnap,
          equipmentIdOverride: equipmentId,
        );
        if (transaction.userId != actor.uid && !actor.isStaff) {
          throw AppException('Only the owner or staff can cancel this reservation.');
        }
        if (transaction.status != 'reserved') {
          throw AppException('Only active reservations can be cancelled.');
        }

        final nowTs = Timestamp.fromDate(DateTime.now().toUtc());
        tx.update(txRef, {
          'status': 'cancelled',
          'cancelledAt': nowTs,
          'cancelledBy': actor.uid,
          'cancellationReason': reason.trim(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        final currentVersion = controlSnap.exists
            ? ((controlSnap.data()?['version'] as num?)?.toInt() ?? 0)
            : 0;
        final currentActive = controlSnap.exists
            ? ((controlSnap.data()?['activeAllocationCount'] as num?)?.toInt() ??
                0)
            : 0;
        tx.set(controlRef, {
          'equipmentId': equipmentId,
          'totalQuantity': equipment.totalQuantity,
          'version': currentVersion + 1,
          'activeAllocationCount':
              (currentActive - transaction.quantity).clamp(0, 100000),
          'lastTransactionId': transactionId,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  /// Marks any `reserved` transactions whose `collectionDeadlineAt` has passed
  /// as `expired`. Returns the number of expired reservations updated.
  Future<int> expireStaleReservations({
    required String communityId,
    required String equipmentId,
  }) async {
    try {
      final nowUtc = DateTime.now().toUtc();
      final equipRef = _equipmentRef(communityId).doc(equipmentId);
      final reservedSnap = await equipRef
          .collection(AppConstants.transactionsSubcollection)
          .where('status', isEqualTo: 'reserved')
          .get();

      var expiredCount = 0;
      final batch = _firestore.batch();
      for (final doc in reservedSnap.docs) {
        final tx = EquipmentTransaction.fromFirestore(
          doc,
          equipmentIdOverride: equipmentId,
        );
        final deadline = tx.collectionDeadlineAt?.toUtc();
        if (deadline != null && nowUtc.isAfter(deadline)) {
          batch.update(doc.reference, {
            'status': 'expired',
            'updatedAt': FieldValue.serverTimestamp(),
          });
          expiredCount++;
        }
      }
      if (expiredCount > 0) {
        await batch.commit();
      }
      return expiredCount;
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  /// Common return workflow for both `borrow` and collected `reserve`
  /// transactions.
  Future<void> returnEquipment({
    required String communityId,
    required String equipmentId,
    required String transactionId,
    bool reportDamage = false,
    String notes = '',
  }) async {
    try {
      final actor = await _requireActiveMember(communityId);
      final equipRef = _equipmentRef(communityId).doc(equipmentId);
      final controlRef = _inventoryControlRef(communityId, equipmentId);
      final txRef = equipRef
          .collection(AppConstants.transactionsSubcollection)
          .doc(transactionId);

      final activeSnap = await equipRef
          .collection(AppConstants.transactionsSubcollection)
          .where('status', whereIn: _allocatingStatuses)
          .get();
      final activeTxs = activeSnap.docs
          .map(
            (d) => EquipmentTransaction.fromFirestore(
              d,
              equipmentIdOverride: equipmentId,
            ),
          )
          .toList();

      await _firestore.runTransaction((tx) async {
        final [equipSnap, controlSnap, txSnap] = await Future.wait([
          tx.get(equipRef),
          tx.get(controlRef),
          tx.get(txRef),
        ]);
        if (!equipSnap.exists || !txSnap.exists) {
          throw AppException('Equipment or transaction not found.');
        }

        final transaction = EquipmentTransaction.fromFirestore(
          txSnap,
          equipmentIdOverride: equipmentId,
        );
        if (transaction.userId != actor.uid && !actor.isStaff) {
          throw AppException(
            'Only the borrower or authorized staff can return this equipment.',
          );
        }
        if (transaction.status != 'borrowed' &&
            transaction.status != 'overdue' &&
            transaction.status != 'active') {
          throw AppException(
            'Only borrowed or overdue equipment can be returned.',
          );
        }

        final nowUtc = DateTime.now().toUtc();
        tx.update(txRef, {
          'status': 'returned',
          'returnedAt': Timestamp.fromDate(nowUtc),
          'returnedBy': actor.uid,
          'updatedAt': FieldValue.serverTimestamp(),
          if (notes.trim().isNotEmpty) 'notes': notes.trim(),
        });

        final equipment = EquipmentItem.fromFirestore(equipSnap, communityId);
        final remainingActive = activeTxs
            .where((t) => t.transactionId != transactionId)
            .toList();
        final nextAvailable = EquipmentAvailabilityEngine.currentAvailableQuantity(
          equipment: equipment,
          transactions: remainingActive,
          now: nowUtc,
        );

        final currentVersion = controlSnap.exists
            ? ((controlSnap.data()?['version'] as num?)?.toInt() ?? 0)
            : 0;
        final activeCount = remainingActive
            .where(
              (t) => EquipmentAvailabilityEngine.isAllocatingTransaction(
                t,
                now: nowUtc,
              ),
            )
            .fold<int>(0, (total, t) => total + t.quantity);

        tx.set(controlRef, {
          'equipmentId': equipmentId,
          'totalQuantity': equipment.totalQuantity,
          'version': currentVersion + 1,
          'activeAllocationCount': activeCount,
          'lastTransactionId': transactionId,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        tx.update(equipRef, {
          'availableQuantity': nextAvailable,
          'condition': reportDamage ? 'damaged' : equipment.condition,
          'status': reportDamage ? 'maintenance' : 'available',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  /// Classifies a legacy Firestore transaction record into the new schema
  /// without silently converting unknown or ambiguous statuses. Returns `null`
  /// if the record should not be auto-migrated.
  static Map<String, dynamic>? buildLegacyTransactionMigration({
    required Map<String, dynamic> data,
    required String equipmentId,
    DateTime? now,
  }) {
    final status = data['status'] as String?;
    final type = data['transactionType'] as String?;
    final nowUtc = (now ?? DateTime.now()).toUtc();
    final startTs = (data['startAt'] ?? data['reservedFrom']) as Timestamp?;
    final endTs = (data['endAt'] ?? data['reservedUntil']) as Timestamp?;

    if (startTs == null || endTs == null) {
      return null;
    }

    String? targetStatus;
    if (status == 'completed' || status == 'returned') {
      targetStatus = 'returned';
    } else if (status == 'cancelled' || status == 'expired') {
      targetStatus = status;
    } else if (status == 'active') {
      if (type == 'borrow') {
        targetStatus = 'borrowed';
      } else if (type == 'reserve') {
        if (data['collectedAt'] != null) {
          targetStatus = 'borrowed';
        } else if (endTs.toDate().toUtc().isBefore(nowUtc)) {
          targetStatus = 'expired';
        } else {
          targetStatus = 'reserved';
        }
      } else {
        return null;
      }
    } else if (status == 'reserved' ||
        status == 'borrowed' ||
        status == 'overdue') {
      targetStatus = status;
    } else {
      // Unknown or ambiguous status (e.g., 'pending', 'approved', etc.)
      return null;
    }

    final updates = <String, dynamic>{
      'equipmentId': data['equipmentId'] ?? equipmentId,
      'startAt': startTs,
      'endAt': endTs,
      'expectedReturnAt': data['expectedReturnAt'] ?? endTs,
      'status': targetStatus,
      'migratedFromLegacy': true,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (targetStatus == 'borrowed') {
      updates['borrowedAt'] = data['borrowedAt'] ?? startTs;
      updates['collectedAt'] = data['collectedAt'] ?? startTs;
    } else if (targetStatus == 'reserved') {
      updates['collectionDeadlineAt'] = data['collectionDeadlineAt'] ??
          Timestamp.fromDate(
            startTs.toDate().toUtc().add(const Duration(minutes: 30)),
          );
    }

    return updates;
  }

  /// Migrates legacy equipment and transaction records in [communityId]
  /// preserving existing data and skipping ambiguous statuses.
  Future<({int migrated, int skipped})> migrateLegacyEquipmentData({
    required String communityId,
  }) async {
    try {
      await _requireStaffMember(communityId);
      final equipSnap = await _equipmentRef(communityId).get();
      var migrated = 0;
      var skipped = 0;

      for (final equipDoc in equipSnap.docs) {
        final equipData = equipDoc.data();
        final totalQty = (equipData['totalQuantity'] as num?)?.toInt() ??
            (equipData['quantity'] as num?)?.toInt() ??
            1;
        if (equipData['totalQuantity'] == null) {
          await equipDoc.reference.update({
            'totalQuantity': totalQty,
            'collectionGraceMinutes':
                equipData['collectionGraceMinutes'] ?? 30,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        final controlRef = _inventoryControlRef(communityId, equipDoc.id);
        final controlSnap = await controlRef.get();
        if (!controlSnap.exists) {
          await controlRef.set({
            'equipmentId': equipDoc.id,
            'totalQuantity': totalQty,
            'version': 0,
            'activeAllocationCount': 0,
            'lastTransactionId': null,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        final txSnap = await equipDoc.reference
            .collection(AppConstants.transactionsSubcollection)
            .get();
        for (final txDoc in txSnap.docs) {
          final txData = txDoc.data();
          if (txData['migratedFromLegacy'] == true &&
              txData['startAt'] != null &&
              txData['endAt'] != null) {
            continue;
          }
          final updates = buildLegacyTransactionMigration(
            data: txData,
            equipmentId: equipDoc.id,
          );
          if (updates == null) {
            skipped++;
            continue;
          }
          await txDoc.reference.update(updates);
          migrated++;
        }
      }

      return (migrated: migrated, skipped: skipped);
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<({String uid, bool isStaff})> _requireActiveMember(
    String communityId,
  ) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw AppException('Authentication required.');
    final snap = await _firestore
        .collection(AppConstants.societiesCollection)
        .doc(communityId)
        .collection(AppConstants.membersSubcollection)
        .doc(uid)
        .get();
    if (!snap.exists || snap.data()?['membershipStatus'] != 'active') {
      throw AppException('Active community membership required.');
    }
    final role = CommunityRole.fromString(snap.data()?['role'] as String?);
    return (uid: uid, isStaff: RolePermissions.canManageEquipment(role));
  }

  Future<({String uid, bool isStaff})> _requireStaffMember(
    String communityId,
  ) async {
    final actor = await _requireActiveMember(communityId);
    if (!actor.isStaff) {
      throw AppException('Authorized staff permissions required.');
    }
    return actor;
  }
}
