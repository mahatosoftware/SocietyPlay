import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:societyplay/core/constants/app_constants.dart';
import 'package:societyplay/core/errors/app_exception.dart';
import 'package:societyplay/data/models/pooling_equipment_models.dart';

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

  static const String _campaignAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  String _generateCampaignId({int length = 8}) {
    final rng = Random.secure();
    return List.generate(
      length,
      (_) => _campaignAlphabet[rng.nextInt(_campaignAlphabet.length)],
    ).join();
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
      var ref = _purchasesRef(communityId).doc(_generateCampaignId());
      for (var i = 0; i < 5; i++) {
        final existing = await ref.get();
        if (!existing.exists) break;
        ref = _purchasesRef(communityId).doc(_generateCampaignId());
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

  Future<String> addEquipment({
    required String communityId,
    String groupId = '',
    required String name,
    required String category,
    required String description,
    required int quantity,
    String condition = 'good',
    String ownershipType = 'society',
    required String createdBy,
  }) async {
    try {
      final ref = _equipmentRef(communityId).doc();
      await ref.set({
        'groupId': groupId,
        'name': name.trim(),
        'category': category,
        'description': description.trim(),
        'quantity': quantity,
        'availableQuantity': quantity,
        'condition': condition,
        'ownershipType': ownershipType,
        'createdBy': createdBy,
        'status': 'available',
      });
      return ref.id;
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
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
        .map((snap) =>
            snap.docs.map(EquipmentTransaction.fromFirestore).toList());
  }

  Future<String> reserveOrBorrowEquipment({
    required String communityId,
    required String equipmentId,
    required String transactionType,
    int quantity = 1,
    required DateTime reservedFrom,
    required DateTime reservedUntil,
    String notes = '',
  }) async {
    try {
      final uid = _auth.currentUser?.uid;
      if (uid == null) throw AppException('Authentication required.');

      final equipRef = _equipmentRef(communityId).doc(equipmentId);
      final memberSnap = await _firestore
          .collection(AppConstants.societiesCollection)
          .doc(communityId)
          .collection(AppConstants.membersSubcollection)
          .doc(uid)
          .get();
      if (!memberSnap.exists) throw AppException('Membership not found.');

      final activeTxSnap = await equipRef
          .collection(AppConstants.transactionsSubcollection)
          .where('status', isEqualTo: 'active')
          .get();

      return await _firestore.runTransaction((tx) async {
        final equipSnap = await tx.get(equipRef);
        if (!equipSnap.exists) throw AppException('Equipment not found.');
        final equip = equipSnap.data()!;

        var overlappingQty = 0;
        final reqFromMs = reservedFrom.millisecondsSinceEpoch;
        final reqUntilMs = reservedUntil.millisecondsSinceEpoch;
        for (final doc in activeTxSnap.docs) {
          final t = doc.data();
          final from = (t['reservedFrom'] as Timestamp?)?.millisecondsSinceEpoch ?? 0;
          final until = (t['reservedUntil'] as Timestamp?)?.millisecondsSinceEpoch ??
              0x7fffffffffffffff;
          if (reqFromMs < until && reqUntilMs > from) {
            overlappingQty += (t['quantity'] as num?)?.toInt() ?? 1;
          }
        }

        final totalQty = (equip['quantity'] as num?)?.toInt() ?? 0;
        if (overlappingQty + quantity > totalQty) {
          throw AppException(
            'Equipment is already reserved or borrowed for the selected time window.',
          );
        }

        final newTxRef =
            equipRef.collection(AppConstants.transactionsSubcollection).doc();
        tx.set(newTxRef, {
          'transactionId': newTxRef.id,
          'userId': uid,
          'displayName': memberSnap.data()?['displayName'] ?? '',
          'transactionType': transactionType,
          'quantity': quantity,
          'reservedFrom': Timestamp.fromDate(reservedFrom),
          'reservedUntil': Timestamp.fromDate(reservedUntil),
          'returnedAt': null,
          'notes': notes.trim(),
          'status': 'active',
          'createdAt': FieldValue.serverTimestamp(),
        });

        final newAvailable =
            (totalQty - (overlappingQty + quantity)).clamp(0, totalQty);
        tx.update(equipRef, {
          'availableQuantity': newAvailable,
          'status': newAvailable == 0
              ? (transactionType == 'borrow' ? 'borrowed' : 'reserved')
              : 'available',
        });

        return newTxRef.id;
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> returnEquipment({
    required String communityId,
    required String equipmentId,
    required String transactionId,
    bool reportDamage = false,
    String notes = '',
  }) async {
    try {
      final equipRef = _equipmentRef(communityId).doc(equipmentId);
      final txRef = equipRef
          .collection(AppConstants.transactionsSubcollection)
          .doc(transactionId);

      await _firestore.runTransaction((tx) async {
        final [equipSnap, txSnap] =
            await Future.wait([tx.get(equipRef), tx.get(txRef)]);
        if (!equipSnap.exists || !txSnap.exists) {
          throw AppException('Equipment or transaction not found.');
        }
        final txData = txSnap.data()!;
        if (txData['status'] != 'active') {
          throw AppException('Transaction is already completed.');
        }

        tx.update(txRef, {
          'status': 'completed',
          'returnedAt': FieldValue.serverTimestamp(),
          if (notes.trim().isNotEmpty) 'notes': notes.trim(),
        });

        final equip = equipSnap.data()!;
        final totalQty = (equip['quantity'] as num?)?.toInt() ?? 1;
        final currentAvail =
            (equip['availableQuantity'] as num?)?.toInt() ?? 0;
        final txQty = (txData['quantity'] as num?)?.toInt() ?? 1;
        final restored = (currentAvail + txQty).clamp(0, totalQty);

        tx.update(equipRef, {
          'availableQuantity': restored,
          'condition': reportDamage ? 'damaged' : (equip['condition'] ?? 'good'),
          'status': reportDamage ? 'maintenance' : 'available',
        });
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }
}
