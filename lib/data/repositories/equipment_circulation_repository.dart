import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:societyplay/core/constants/app_constants.dart';
import 'package:societyplay/core/constants/role_permissions.dart';
import 'package:societyplay/core/errors/app_exception.dart';
import 'package:societyplay/core/utils/code_generator.dart';
import 'package:societyplay/data/models/equipment_circulation_models.dart';
import 'package:societyplay/data/repositories/notification_repository.dart';
import 'package:societyplay/data/services/equipment_circulation_engine.dart';

/// Repository for Equipment Circulation, Custody Tracking, Playing Sessions,
/// Retirement, Shift Handover, and Inventory Reporting.
class EquipmentCirculationRepository {
  EquipmentCirculationRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    NotificationRepository? notificationRepository,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _notifications = notificationRepository ?? NotificationRepository();

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final NotificationRepository _notifications;

  DocumentReference<Map<String, dynamic>> _societyRef(String societyId) =>
      _firestore.collection(AppConstants.societiesCollection).doc(societyId);

  CollectionReference<Map<String, dynamic>> _categoriesRef(String societyId) =>
      _societyRef(societyId)
          .collection(AppConstants.equipmentCategoriesSubcollection);

  CollectionReference<Map<String, dynamic>> _itemsRef(String societyId) =>
      _societyRef(societyId)
          .collection(AppConstants.equipmentItemsSubcollection);

  CollectionReference<Map<String, dynamic>> _txRef(String societyId) =>
      _societyRef(societyId)
          .collection(AppConstants.equipmentTransactionsSubcollection);

  CollectionReference<Map<String, dynamic>> _sessionsRef(String societyId) =>
      _societyRef(societyId)
          .collection(AppConstants.equipmentSessionsSubcollection);

  CollectionReference<Map<String, dynamic>> _retirementRequestsRef(
    String societyId,
  ) =>
      _societyRef(societyId)
          .collection(AppConstants.equipmentRetirementRequestsSubcollection);

  CollectionReference<Map<String, dynamic>> _policiesRef(String societyId) =>
      _societyRef(societyId)
          .collection(AppConstants.equipmentPoliciesSubcollection);

  CollectionReference<Map<String, dynamic>> _handoversRef(String societyId) =>
      _societyRef(societyId)
          .collection(AppConstants.equipmentShiftHandoversSubcollection);

  // ===========================================================================
  // Streams
  // ===========================================================================

  Stream<List<EquipmentCategory>> watchCategories(String societyId) {
    return _categoriesRef(societyId).snapshots().map((snap) {
      final list = snap.docs
          .map((d) => EquipmentCategory.fromFirestore(d, societyId))
          .toList();
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return list;
    });
  }

  Stream<List<TrackedEquipmentItem>> watchItems(String societyId) {
    return _itemsRef(societyId).snapshots().map((snap) {
      final list = snap.docs
          .map((d) => TrackedEquipmentItem.fromFirestore(d, societyId))
          .toList();
      list.sort((a, b) => a.itemNumber.compareTo(b.itemNumber));
      return list;
    });
  }

  Stream<TrackedEquipmentItem?> watchItem(String societyId, String itemId) {
    return _itemsRef(societyId).doc(itemId).snapshots().map(
          (doc) => doc.exists
              ? TrackedEquipmentItem.fromFirestore(doc, societyId)
              : null,
        );
  }

  Stream<List<CirculationTransaction>> watchAllTransactions(String societyId) {
    return _txRef(societyId)
        .orderBy('createdAt', descending: true)
        .limit(200)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => CirculationTransaction.fromFirestore(d, societyId))
              .toList(),
        );
  }

  Stream<List<CirculationTransaction>> watchItemTransactions(
    String societyId,
    String itemId,
  ) {
    return _txRef(societyId)
        .where('itemId', isEqualTo: itemId)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => CirculationTransaction.fromFirestore(d, societyId))
          .toList();
      list.sort((a, b) =>
          (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
      return list;
    });
  }

  Stream<List<EquipmentSession>> watchSessions(String societyId) {
    return _sessionsRef(societyId).snapshots().map((snap) {
      final list = snap.docs
          .map((d) => EquipmentSession.fromFirestore(d, societyId))
          .toList();
      list.sort((a, b) =>
          (b.startTime ?? DateTime(0)).compareTo(a.startTime ?? DateTime(0)));
      return list;
    });
  }

  Stream<List<EquipmentRetirementRequest>> watchRetirementRequests(
    String societyId,
  ) {
    return _retirementRequestsRef(societyId).snapshots().map((snap) {
      final list = snap.docs
          .map((d) => EquipmentRetirementRequest.fromFirestore(d, societyId))
          .toList();
      list.sort((a, b) =>
          (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
      return list;
    });
  }

  Stream<EquipmentPolicy> watchPolicy(String societyId) {
    return _policiesRef(societyId).doc('default').snapshots().map(
          (doc) => doc.exists
              ? EquipmentPolicy.fromFirestore(doc, societyId)
              : EquipmentPolicy(societyId: societyId),
        );
  }

  Stream<List<EquipmentShiftHandover>> watchShiftHandovers(String societyId) {
    return _handoversRef(societyId).snapshots().map((snap) {
      final list = snap.docs
          .map((d) => EquipmentShiftHandover.fromFirestore(d, societyId))
          .toList();
      list.sort((a, b) =>
          (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
      return list;
    });
  }

  // ===========================================================================
  // Categories & Policy
  // ===========================================================================

  Future<String> saveCategory({
    required String societyId,
    String? categoryId,
    required String name,
    String description = '',
    bool isEnabled = true,
    bool requiresIndividualTracking = true,
    bool isConsumable = false,
    bool requiresSecurityIssuance = true,
  }) async {
    try {
      final actor = await _requireRole(
        societyId,
        RolePermissions.canManageEquipment,
        'Only society admins or sports coordinators can manage categories.',
      );
      final id = categoryId ?? CodeGenerator.generateId(length: 10);
      final ref = _categoriesRef(societyId).doc(id);
      final now = FieldValue.serverTimestamp();
      if (categoryId == null) {
        await ref.set({
          'id': id,
          'societyId': societyId,
          'name': name.trim(),
          'description': description.trim(),
          'isEnabled': isEnabled,
          'requiresIndividualTracking': requiresIndividualTracking,
          'isConsumable': isConsumable,
          'requiresSecurityIssuance': requiresSecurityIssuance,
          'createdBy': actor.uid,
          'createdAt': now,
          'updatedAt': now,
        });
      } else {
        await ref.update({
          'name': name.trim(),
          'description': description.trim(),
          'isEnabled': isEnabled,
          'requiresIndividualTracking': requiresIndividualTracking,
          'isConsumable': isConsumable,
          'requiresSecurityIssuance': requiresSecurityIssuance,
          'updatedAt': now,
        });
      }
      return id;
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  Future<void> updatePolicy({
    required String societyId,
    required bool requireAdminApprovalForRetirement,
    required bool allowOvernightMultiDayExtension,
    required bool requireAdminApprovalForExtension,
    required int defaultOvernightHours,
  }) async {
    try {
      final actor = await _requireRole(
        societyId,
        RolePermissions.canManageSocietySettings,
        'Only society administrators can update equipment policies.',
      );
      await _policiesRef(societyId).doc('default').set({
        'id': 'default',
        'societyId': societyId,
        'requireAdminApprovalForRetirement':
            requireAdminApprovalForRetirement,
        'allowOvernightMultiDayExtension': allowOvernightMultiDayExtension,
        'requireAdminApprovalForExtension': requireAdminApprovalForExtension,
        'defaultOvernightHours': defaultOvernightHours,
        'updatedBy': actor.uid,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }



  /// Seeds standard society sports & equipment categories in one batch,
  /// skipping any category name that already exists. Returns count created.
  Future<int> seedDefaultCategories(String societyId) async {
    try {
      final actor = await _requireRole(
        societyId,
        RolePermissions.canManageEquipment,
        'Only society admins or sports coordinators can manage categories.',
      );

      final existingSnap = await _categoriesRef(societyId).get();
      final existingNames = existingSnap.docs
          .map((d) => (d.data()['name'] as String? ?? '').trim().toLowerCase())
          .toSet();

      const defaults = [
        (name: 'Tennis Ball Cans', desc: 'Pressurized tennis ball cans', consumable: true),
        (name: 'Cricket Bats', desc: 'Shared cricket bats', consumable: false),
        (name: 'Cricket Balls', desc: 'Leather & tennis cricket balls', consumable: true),
        (name: 'Footballs', desc: 'Size 4 & 5 footballs', consumable: false),
        (name: 'Volleyballs', desc: 'Indoor & outdoor volleyballs', consumable: false),
        (name: 'Basketballs', desc: 'Court basketballs', consumable: false),
        (name: 'Badminton Rackets', desc: 'Badminton rackets', consumable: false),
        (name: 'Shuttlecock Tubes', desc: 'Feather & nylon shuttlecock tubes', consumable: true),
        (name: 'Chess & Board Games', desc: 'Chess sets, carrom, and board games', consumable: false),
        (name: 'Projectors & Speakers', desc: 'Community AV equipment', consumable: false),
        (name: 'Other Shared Equipment', desc: 'General community assets', consumable: false),
      ];

      final batch = _firestore.batch();
      final now = FieldValue.serverTimestamp();
      var added = 0;

      for (final item in defaults) {
        if (existingNames.contains(item.name.toLowerCase())) continue;
        final id = CodeGenerator.generateId(length: 10);
        batch.set(_categoriesRef(societyId).doc(id), {
          'id': id,
          'societyId': societyId,
          'name': item.name,
          'description': item.desc,
          'isEnabled': true,
          'requiresIndividualTracking': true,
          'isConsumable': item.consumable,
          'requiresSecurityIssuance': true,
          'createdBy': actor.uid,
          'createdAt': now,
          'updatedAt': now,
        });
        added++;
      }

      if (added > 0) {
        await batch.commit();
      }
      return added;
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  // ===========================================================================
  // Item Registration
  // ===========================================================================

  Future<String> registerEquipmentItem({
    required String societyId,
    required String categoryId,
    required String categoryName,
    required String name,
    required String itemNumber,
    required EquipmentCondition initialCondition,
    required EquipmentLocationType initialLocation,
    String description = '',
    DateTime? purchaseDate,
    double? purchaseCost,
    String? brand,
    String? supplier,
    DateTime? warrantyOrExpiryDate,
    String notes = '',
    String? imageUrl,
    String? replacesItemId,
    String accessScope = 'everyone',
    String? allowedGroupId,
    String? allowedGroupName,
  }) async {
    try {
      final actor = await _requireRole(
        societyId,
        RolePermissions.canManageEquipment,
        'Only society admins or equipment managers can register items.',
      );

      final existingSnap = await _itemsRef(societyId)
          .where('categoryId', isEqualTo: categoryId)
          .get();
      final existingItems = existingSnap.docs
          .map((d) => TrackedEquipmentItem.fromFirestore(d, societyId))
          .toList();

      final uniqueness = EquipmentCirculationEngine.validateUniqueItemNumber(
        itemNumber: itemNumber,
        categoryId: categoryId,
        existingItems: existingItems,
      );
      if (!uniqueness.isValid) {
        throw AppException(uniqueness.errorMessage!);
      }

      final itemId = CodeGenerator.generateId(length: 10);
      final qrValue = EquipmentCirculationEngine.buildQrPayload(
        societyId: societyId,
        itemId: itemId,
        itemNumber: itemNumber,
      );
      final txId = CodeGenerator.generateId(length: 12);

      await _firestore.runTransaction((tx) async {
        final itemRef = _itemsRef(societyId).doc(itemId);
        final txRef = _txRef(societyId).doc(txId);
        final now = FieldValue.serverTimestamp();

        if (replacesItemId != null && replacesItemId.isNotEmpty) {
          final oldRef = _itemsRef(societyId).doc(replacesItemId);
          final oldSnap = await tx.get(oldRef);
          if (oldSnap.exists) {
            tx.update(oldRef, {
              'replacedByItemId': itemId,
              'updatedAt': now,
            });
          }
        }

        tx.set(itemRef, {
          'id': itemId,
          'societyId': societyId,
          'categoryId': categoryId,
          'categoryName': categoryName,
          'name': name.trim(),
          'itemNumber': itemNumber.trim(),
          'qrCodeValue': qrValue,
          'status': initialLocation == EquipmentLocationType.maintenanceArea
              ? TrackedEquipmentStatus.maintenance.value
              : TrackedEquipmentStatus.available.value,
          'condition': initialCondition.value,
          'currentCustodianId': null,
          'currentCustodianName': null,
          'currentLocationType': initialLocation.value,
          'currentLocationId': initialLocation.label,
          'currentSessionId': null,
          'pendingTransferToUserId': null,
          'pendingTransferToUserName': null,
          'pendingTransferByUserId': null,
          'pendingTransferTransactionId': null,
          'returnRequestedBy': null,
          'returnRequestedAt': null,
          if (purchaseDate != null)
            'purchaseDate': Timestamp.fromDate(purchaseDate),
          if (purchaseCost != null) 'purchaseCost': purchaseCost,
          if (brand != null && brand.trim().isNotEmpty) 'brand': brand.trim(),
          'description': description.trim(),
          if (supplier != null && supplier.trim().isNotEmpty)
            'supplier': supplier.trim(),
          if (warrantyOrExpiryDate != null)
            'warrantyOrExpiryDate': Timestamp.fromDate(warrantyOrExpiryDate),
          'notes': notes.trim(),
          if (imageUrl != null && imageUrl.trim().isNotEmpty)
            'imageUrl': imageUrl.trim(),
          if (replacesItemId != null && replacesItemId.isNotEmpty)
            'replacesItemId': replacesItemId,
          'accessScope': accessScope,
          if (allowedGroupId != null && allowedGroupId.isNotEmpty)
            'allowedGroupId': allowedGroupId,
          if (allowedGroupName != null && allowedGroupName.isNotEmpty)
            'allowedGroupName': allowedGroupName,
          'circulationCount': 0,
          'lastTransactionAt': now,
          'createdAt': now,
          'updatedAt': now,
          'createdBy': actor.uid,
        });

        tx.set(txRef, {
          'id': txId,
          'societyId': societyId,
          'itemId': itemId,
          'itemName': name.trim(),
          'itemNumber': itemNumber.trim(),
          'transactionType': CirculationTransactionType.initialRegistration.value,
          'fromUserId': null,
          'fromUserName': null,
          'toUserId': null,
          'toUserName': 'Security Desk',
          'fromLocation': null,
          'toLocation': initialLocation.value,
          'initiatedBy': actor.uid,
          'acceptedBy': actor.uid,
          'performedBy': actor.uid,
          'performedByName': actor.displayName,
          'status': 'COMPLETED',
          'condition': initialCondition.value,
          'reason': replacesItemId != null ? 'Replacement item' : null,
          'notes': notes.trim(),
          'createdAt': now,
          'completedAt': now,
        });
      });

      return itemId;
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  /// Registers a numbered range of individually tracked items (e.g. Can #01 to
  /// Can #30) atomically in a single WriteBatch, each with its own unique QR
  /// code and `INITIAL_REGISTRATION` audit transaction.
  Future<List<String>> registerEquipmentItemsBatch({
    required String societyId,
    required String categoryId,
    required String categoryName,
    required String name,
    required String prefix,
    required int startNumber,
    required int endNumber,
    int padDigits = 2,
    required EquipmentCondition initialCondition,
    required EquipmentLocationType initialLocation,
    String description = '',
    DateTime? purchaseDate,
    double? purchaseCost,
    String? brand,
    String? supplier,
    DateTime? warrantyOrExpiryDate,
    String notes = '',
    String accessScope = 'everyone',
    String? allowedGroupId,
    String? allowedGroupName,
  }) async {
    try {
      final actor = await _requireRole(
        societyId,
        RolePermissions.canManageEquipment,
        'Only society admins or equipment managers can register items.',
      );

      if (startNumber < 0 || endNumber < startNumber) {
        throw AppException('End number must be greater than or equal to start number.');
      }
      final count = endNumber - startNumber + 1;
      if (count > 100) {
        throw AppException('You can register at most 100 items in a single batch.');
      }

      final existingSnap = await _itemsRef(societyId)
          .where('categoryId', isEqualTo: categoryId)
          .get();
      final existingItems = existingSnap.docs
          .map((d) => TrackedEquipmentItem.fromFirestore(d, societyId))
          .toList();

      final generatedNumbers = <String>[];
      for (var n = startNumber; n <= endNumber; n++) {
        final padded = padDigits > 0 ? n.toString().padLeft(padDigits, '0') : '$n';
        final itemNumber = '${prefix.trim()} $padded'.trim();
        final check = EquipmentCirculationEngine.validateUniqueItemNumber(
          itemNumber: itemNumber,
          categoryId: categoryId,
          existingItems: existingItems,
        );
        if (!check.isValid) {
          throw AppException(check.errorMessage!);
        }
        generatedNumbers.add(itemNumber);
      }

      final batch = _firestore.batch();
      final now = FieldValue.serverTimestamp();
      final createdIds = <String>[];

      for (final itemNumber in generatedNumbers) {
        final itemId = CodeGenerator.generateId(length: 10);
        final txId = CodeGenerator.generateId(length: 12);
        final qrValue = EquipmentCirculationEngine.buildQrPayload(
          societyId: societyId,
          itemId: itemId,
          itemNumber: itemNumber,
        );

        batch.set(_itemsRef(societyId).doc(itemId), {
          'id': itemId,
          'societyId': societyId,
          'categoryId': categoryId,
          'categoryName': categoryName,
          'name': name.trim(),
          'itemNumber': itemNumber,
          'qrCodeValue': qrValue,
          'status': initialLocation == EquipmentLocationType.maintenanceArea
              ? TrackedEquipmentStatus.maintenance.value
              : TrackedEquipmentStatus.available.value,
          'condition': initialCondition.value,
          'currentCustodianId': null,
          'currentCustodianName': null,
          'currentLocationType': initialLocation.value,
          'currentLocationId': initialLocation.label,
          'currentSessionId': null,
          'pendingTransferToUserId': null,
          'pendingTransferToUserName': null,
          'pendingTransferByUserId': null,
          'pendingTransferTransactionId': null,
          'returnRequestedBy': null,
          'returnRequestedAt': null,
          if (purchaseDate != null)
            'purchaseDate': Timestamp.fromDate(purchaseDate),
          if (purchaseCost != null) 'purchaseCost': purchaseCost,
          if (brand != null && brand.trim().isNotEmpty) 'brand': brand.trim(),
          'description': description.trim(),
          if (supplier != null && supplier.trim().isNotEmpty)
            'supplier': supplier.trim(),
          if (warrantyOrExpiryDate != null)
            'warrantyOrExpiryDate': Timestamp.fromDate(warrantyOrExpiryDate),
          'notes': notes.trim(),
          'accessScope': accessScope,
          if (allowedGroupId != null && allowedGroupId.isNotEmpty)
            'allowedGroupId': allowedGroupId,
          if (allowedGroupName != null && allowedGroupName.isNotEmpty)
            'allowedGroupName': allowedGroupName,
          'circulationCount': 0,
          'lastTransactionAt': now,
          'createdAt': now,
          'updatedAt': now,
          'createdBy': actor.uid,
        });

        batch.set(_txRef(societyId).doc(txId), {
          'id': txId,
          'societyId': societyId,
          'itemId': itemId,
          'itemName': name.trim(),
          'itemNumber': itemNumber,
          'transactionType': CirculationTransactionType.initialRegistration.value,
          'fromUserId': null,
          'fromUserName': null,
          'toUserId': null,
          'toUserName': 'Security Desk',
          'fromLocation': null,
          'toLocation': initialLocation.value,
          'initiatedBy': actor.uid,
          'acceptedBy': actor.uid,
          'performedBy': actor.uid,
          'performedByName': actor.displayName,
          'status': 'COMPLETED',
          'condition': initialCondition.value,
          'reason': 'Bulk registration ($startNumber-$endNumber)',
          'notes': notes.trim(),
          'createdAt': now,
          'completedAt': now,
        });

        createdIds.add(itemId);
      }

      await batch.commit();
      return createdIds;
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  // ===========================================================================
  // Issue from Security
  // ===========================================================================

  Future<void> issueEquipment({
    required String societyId,
    required String itemId,
    required String residentId,
    required String residentName,
    DateTime? expectedReturnAt,
    bool startInUse = false,
    String notes = '',
  }) async {
    try {
      final actor = await _requireRole(
        societyId,
        RolePermissions.canOperateSecurityDesk,
        'Only authorized security staff or society admins can issue equipment.',
      );

      late TrackedEquipmentItem issuedItem;
      final txId = CodeGenerator.generateId(length: 12);

      await _firestore.runTransaction((tx) async {
        final itemRef = _itemsRef(societyId).doc(itemId);
        final snap = await tx.get(itemRef);
        if (!snap.exists) {
          throw AppException('Equipment item not found.');
        }
        final item = TrackedEquipmentItem.fromFirestore(snap, societyId);
        final inGroup = item.isGroupRestricted
            ? await _isGroupMemberInTx(
                tx,
                societyId,
                item.allowedGroupId!,
                residentId,
              )
            : true;
        final check = EquipmentCirculationEngine.validateIssue(
          item: item,
          actorRole: actor.role,
          targetResidentId: residentId,
          isTargetInAllowedGroup: inGroup,
        );
        if (!check.isValid) {
          throw AppException(check.errorMessage!);
        }

        final newStatus = startInUse
            ? TrackedEquipmentStatus.inUse
            : TrackedEquipmentStatus.issued;
        final newLoc = startInUse
            ? EquipmentLocationType.sportsCourt
            : EquipmentLocationType.residentPossession;
        final now = FieldValue.serverTimestamp();

        tx.update(itemRef, {
          'status': newStatus.value,
          'currentCustodianId': residentId,
          'currentCustodianName': residentName,
          'currentLocationType': newLoc.value,
          'currentLocationId': residentName,
          'expectedReturnAt':
              expectedReturnAt != null ? Timestamp.fromDate(expectedReturnAt) : null,
          'lastIssuedBy': actor.uid,
          'lastIssuedAt': now,
          'lastTransactionAt': now,
          'circulationCount': item.circulationCount + 1,
          'returnRequestedBy': null,
          'returnRequestedAt': null,
          'updatedAt': now,
        });

        tx.set(_txRef(societyId).doc(txId), {
          'id': txId,
          'societyId': societyId,
          'itemId': itemId,
          'itemName': item.name,
          'itemNumber': item.itemNumber,
          'transactionType': CirculationTransactionType.issue.value,
          'fromUserId': actor.uid,
          'fromUserName': actor.displayName,
          'toUserId': residentId,
          'toUserName': residentName,
          'fromLocation': EquipmentLocationType.securityDesk.value,
          'toLocation': newLoc.value,
          'initiatedBy': actor.uid,
          'acceptedBy': residentId,
          'performedBy': actor.uid,
          'status': 'COMPLETED',
          'notes': notes.trim(),
          if (expectedReturnAt != null)
            'expectedReturnAt': Timestamp.fromDate(expectedReturnAt),
          'createdAt': now,
          'completedAt': now,
        });

        issuedItem = item;
      });

      await _sendNotificationSafe(
        userId: residentId,
        title: 'Equipment Issued: ${issuedItem.itemNumber}',
        body:
            '${issuedItem.name} (${issuedItem.itemNumber}) has been issued to you by ${actor.displayName}.',
        type: 'equipment_issued',
        data: {
          'route': '/circulation/item/$itemId',
          'itemId': itemId,
          'societyId': societyId,
        },
      );
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  /// Issues multiple available equipment items to a single resident atomically
  /// in one Firestore transaction (e.g. 1 Cricket Bat + 2 Cricket Balls).
  Future<void> issueEquipmentBatch({
    required String societyId,
    required List<String> itemIds,
    required String residentId,
    required String residentName,
    DateTime? expectedReturnAt,
    bool startInUse = false,
    String notes = '',
  }) async {
    if (itemIds.isEmpty) {
      throw AppException('Select at least one equipment item to issue.');
    }
    try {
      final actor = await _requireRole(
        societyId,
        RolePermissions.canOperateSecurityDesk,
        'Only authorized security staff or society admins can issue equipment.',
      );

      final issuedLabels = <String>[];

      await _firestore.runTransaction((tx) async {
        final itemSnaps = <DocumentSnapshot<Map<String, dynamic>>>[];
        for (final id in itemIds) {
          itemSnaps.add(await tx.get(_itemsRef(societyId).doc(id)));
        }

        final groupCache = <String, bool>{};
        final validatedItems = <TrackedEquipmentItem>[];

        for (final snap in itemSnaps) {
          if (!snap.exists) {
            throw AppException('One of the selected items was not found.');
          }
          final item = TrackedEquipmentItem.fromFirestore(snap, societyId);
          var inGroup = true;
          if (item.isGroupRestricted) {
            final gid = item.allowedGroupId!;
            inGroup = groupCache[gid] ??
                await _isGroupMemberInTx(tx, societyId, gid, residentId);
            groupCache[gid] = inGroup;
          }
          final check = EquipmentCirculationEngine.validateIssue(
            item: item,
            actorRole: actor.role,
            targetResidentId: residentId,
            isTargetInAllowedGroup: inGroup,
          );
          if (!check.isValid) {
            throw AppException('${item.itemNumber}: ${check.errorMessage}');
          }
          validatedItems.add(item);
        }

        final newStatus = startInUse
            ? TrackedEquipmentStatus.inUse
            : TrackedEquipmentStatus.issued;
        final newLoc = startInUse
            ? EquipmentLocationType.sportsCourt
            : EquipmentLocationType.residentPossession;
        final now = FieldValue.serverTimestamp();

        for (final item in validatedItems) {
          final txId = CodeGenerator.generateId(length: 12);
          tx.update(_itemsRef(societyId).doc(item.id), {
            'status': newStatus.value,
            'currentCustodianId': residentId,
            'currentCustodianName': residentName,
            'currentLocationType': newLoc.value,
            'currentLocationId': residentName,
            'expectedReturnAt': expectedReturnAt != null
                ? Timestamp.fromDate(expectedReturnAt)
                : null,
            'lastIssuedBy': actor.uid,
            'lastIssuedAt': now,
            'lastTransactionAt': now,
            'circulationCount': item.circulationCount + 1,
            'returnRequestedBy': null,
            'returnRequestedAt': null,
            'updatedAt': now,
          });

          tx.set(_txRef(societyId).doc(txId), {
            'id': txId,
            'societyId': societyId,
            'itemId': item.id,
            'itemName': item.name,
            'itemNumber': item.itemNumber,
            'transactionType': CirculationTransactionType.issue.value,
            'fromUserId': actor.uid,
            'fromUserName': actor.displayName,
            'toUserId': residentId,
            'toUserName': residentName,
            'fromLocation': EquipmentLocationType.securityDesk.value,
            'toLocation': newLoc.value,
            'initiatedBy': actor.uid,
            'acceptedBy': residentId,
            'performedBy': actor.uid,
            'status': 'COMPLETED',
            'notes': notes.trim(),
            if (expectedReturnAt != null)
              'expectedReturnAt': Timestamp.fromDate(expectedReturnAt),
            'createdAt': now,
            'completedAt': now,
          });

          issuedLabels.add(item.itemNumber);
        }
      });

      await _sendNotificationSafe(
        userId: residentId,
        title: 'Equipment Issued (${issuedLabels.length} items)',
        body:
            '${issuedLabels.join(", ")} issued to you by ${actor.displayName}.',
        type: 'equipment_issued',
        data: {
          'route': '/circulation',
          'societyId': societyId,
        },
      );
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  // ===========================================================================
  // Resident-to-Resident Custody Transfer & Security-Assisted Transfer
  // ===========================================================================

  Future<void> requestCustodyTransfer({
    required String societyId,
    required String itemId,
    required String targetUserId,
    required String targetUserName,
    String notes = '',
  }) async {
    try {
      final actor = await _requireActiveMember(societyId);
      late TrackedEquipmentItem targetItem;
      final txId = CodeGenerator.generateId(length: 12);

      await _firestore.runTransaction((tx) async {
        final itemRef = _itemsRef(societyId).doc(itemId);
        final snap = await tx.get(itemRef);
        if (!snap.exists) {
          throw AppException('Equipment item not found.');
        }
        final item = TrackedEquipmentItem.fromFirestore(snap, societyId);
        final inGroup = item.isGroupRestricted
            ? await _isGroupMemberInTx(
                tx,
                societyId,
                item.allowedGroupId!,
                targetUserId,
              )
            : true;
        final check = EquipmentCirculationEngine.validateTransferRequest(
          item: item,
          actorUid: actor.uid,
          targetUserId: targetUserId,
          isTargetInAllowedGroup: inGroup,
        );
        if (!check.isValid) {
          throw AppException(check.errorMessage!);
        }

        final now = FieldValue.serverTimestamp();
        tx.update(itemRef, {
          'status': TrackedEquipmentStatus.pendingTransfer.value,
          'pendingTransferToUserId': targetUserId,
          'pendingTransferToUserName': targetUserName,
          'pendingTransferByUserId': actor.uid,
          'pendingTransferTransactionId': txId,
          'lastTransactionAt': now,
          'updatedAt': now,
        });

        tx.set(_txRef(societyId).doc(txId), {
          'id': txId,
          'societyId': societyId,
          'itemId': itemId,
          'itemName': item.name,
          'itemNumber': item.itemNumber,
          'transactionType':
              CirculationTransactionType.custodyTransferRequested.value,
          'fromUserId': actor.uid,
          'fromUserName': actor.displayName,
          'toUserId': targetUserId,
          'toUserName': targetUserName,
          'fromLocation': item.currentLocationType.value,
          'toLocation': EquipmentLocationType.residentPossession.value,
          'initiatedBy': actor.uid,
          'performedBy': actor.uid,
          'status': 'PENDING',
          'notes': notes.trim(),
          'createdAt': now,
        });
        targetItem = item;
      });

      await _sendNotificationSafe(
        userId: targetUserId,
        title: 'Custody Transfer Request: ${targetItem.itemNumber}',
        body:
            '${actor.displayName} wants to transfer ${targetItem.name} (${targetItem.itemNumber}) to you. Accept after physical handover.',
        type: 'equipment_transfer_request',
        data: {
          'route': '/circulation/item/$itemId',
          'itemId': itemId,
          'societyId': societyId,
        },
      );
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  Future<void> acceptCustodyTransfer({
    required String societyId,
    required String itemId,
    String notes = '',
  }) async {
    try {
      final actor = await _requireActiveMember(societyId);
      late TrackedEquipmentItem previousItem;
      final txId = CodeGenerator.generateId(length: 12);

      await _firestore.runTransaction((tx) async {
        final itemRef = _itemsRef(societyId).doc(itemId);
        final snap = await tx.get(itemRef);
        if (!snap.exists) {
          throw AppException('Equipment item not found.');
        }
        final item = TrackedEquipmentItem.fromFirestore(snap, societyId);
        final check = EquipmentCirculationEngine.validateAcceptTransfer(
          item: item,
          actorUid: actor.uid,
        );
        if (!check.isValid) {
          throw AppException(check.errorMessage!);
        }

        final now = FieldValue.serverTimestamp();
        tx.update(itemRef, {
          'status': TrackedEquipmentStatus.issued.value,
          'currentCustodianId': actor.uid,
          'currentCustodianName': actor.displayName,
          'currentLocationType': EquipmentLocationType.residentPossession.value,
          'currentLocationId': actor.displayName,
          'pendingTransferToUserId': null,
          'pendingTransferToUserName': null,
          'pendingTransferByUserId': null,
          'pendingTransferTransactionId': null,
          'lastTransactionAt': now,
          'updatedAt': now,
        });

        tx.set(_txRef(societyId).doc(txId), {
          'id': txId,
          'societyId': societyId,
          'itemId': itemId,
          'itemName': item.name,
          'itemNumber': item.itemNumber,
          'transactionType':
              CirculationTransactionType.custodyTransferAccepted.value,
          'fromUserId': item.currentCustodianId,
          'fromUserName': item.currentCustodianName,
          'toUserId': actor.uid,
          'toUserName': actor.displayName,
          'fromLocation': item.currentLocationType.value,
          'toLocation': EquipmentLocationType.residentPossession.value,
          'initiatedBy': item.pendingTransferByUserId ?? item.currentCustodianId ?? '',
          'acceptedBy': actor.uid,
          'performedBy': actor.uid,
          'status': 'COMPLETED',
          'notes': notes.trim(),
          'createdAt': now,
          'completedAt': now,
        });
        previousItem = item;
      });

      final fromUid = previousItem.currentCustodianId;
      if (fromUid != null && fromUid.isNotEmpty) {
        await _sendNotificationSafe(
          userId: fromUid,
          title: 'Transfer Accepted: ${previousItem.itemNumber}',
          body:
              '${actor.displayName} accepted custody of ${previousItem.name} (${previousItem.itemNumber}).',
          type: 'equipment_transfer_accepted',
          data: {
            'route': '/circulation/item/$itemId',
            'itemId': itemId,
            'societyId': societyId,
          },
        );
      }
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  Future<void> rejectCustodyTransfer({
    required String societyId,
    required String itemId,
    String reason = '',
  }) async {
    try {
      final actor = await _requireActiveMember(societyId);
      late TrackedEquipmentItem previousItem;
      final txId = CodeGenerator.generateId(length: 12);

      await _firestore.runTransaction((tx) async {
        final itemRef = _itemsRef(societyId).doc(itemId);
        final snap = await tx.get(itemRef);
        if (!snap.exists) {
          throw AppException('Equipment item not found.');
        }
        final item = TrackedEquipmentItem.fromFirestore(snap, societyId);
        final check = EquipmentCirculationEngine.validateRejectTransfer(
          item: item,
          actorUid: actor.uid,
        );
        if (!check.isValid) {
          throw AppException(check.errorMessage!);
        }

        final now = FieldValue.serverTimestamp();
        tx.update(itemRef, {
          'status': TrackedEquipmentStatus.issued.value,
          'pendingTransferToUserId': null,
          'pendingTransferToUserName': null,
          'pendingTransferByUserId': null,
          'pendingTransferTransactionId': null,
          'lastTransactionAt': now,
          'updatedAt': now,
        });

        tx.set(_txRef(societyId).doc(txId), {
          'id': txId,
          'societyId': societyId,
          'itemId': itemId,
          'itemName': item.name,
          'itemNumber': item.itemNumber,
          'transactionType':
              CirculationTransactionType.custodyTransferRejected.value,
          'fromUserId': item.currentCustodianId,
          'fromUserName': item.currentCustodianName,
          'toUserId': actor.uid,
          'toUserName': actor.displayName,
          'fromLocation': item.currentLocationType.value,
          'toLocation': item.currentLocationType.value,
          'initiatedBy': item.pendingTransferByUserId ?? '',
          'performedBy': actor.uid,
          'status': 'COMPLETED',
          'reason': reason.trim(),
          'notes': 'Rejected by recipient; previous custodian remains responsible.',
          'createdAt': now,
          'completedAt': now,
        });
        previousItem = item;
      });

      final fromUid = previousItem.currentCustodianId;
      if (fromUid != null && fromUid.isNotEmpty) {
        await _sendNotificationSafe(
          userId: fromUid,
          title: 'Transfer Rejected: ${previousItem.itemNumber}',
          body:
              '${actor.displayName} rejected the custody transfer for ${previousItem.itemNumber}. You remain responsible.',
          type: 'equipment_transfer_rejected',
          data: {
            'route': '/circulation/item/$itemId',
            'itemId': itemId,
            'societyId': societyId,
          },
        );
      }
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  Future<void> cancelCustodyTransfer({
    required String societyId,
    required String itemId,
    String reason = '',
  }) async {
    try {
      final actor = await _requireActiveMember(societyId);
      final txId = CodeGenerator.generateId(length: 12);

      await _firestore.runTransaction((tx) async {
        final itemRef = _itemsRef(societyId).doc(itemId);
        final snap = await tx.get(itemRef);
        if (!snap.exists) {
          throw AppException('Equipment item not found.');
        }
        final item = TrackedEquipmentItem.fromFirestore(snap, societyId);
        final check = EquipmentCirculationEngine.validateCancelTransfer(
          item: item,
          actorUid: actor.uid,
          actorRole: actor.role,
        );
        if (!check.isValid) {
          throw AppException(check.errorMessage!);
        }

        final now = FieldValue.serverTimestamp();
        tx.update(itemRef, {
          'status': TrackedEquipmentStatus.issued.value,
          'pendingTransferToUserId': null,
          'pendingTransferToUserName': null,
          'pendingTransferByUserId': null,
          'pendingTransferTransactionId': null,
          'lastTransactionAt': now,
          'updatedAt': now,
        });

        tx.set(_txRef(societyId).doc(txId), {
          'id': txId,
          'societyId': societyId,
          'itemId': itemId,
          'itemName': item.name,
          'itemNumber': item.itemNumber,
          'transactionType':
              CirculationTransactionType.custodyTransferCancelled.value,
          'fromUserId': item.currentCustodianId,
          'fromUserName': item.currentCustodianName,
          'toUserId': item.pendingTransferToUserId,
          'toUserName': item.pendingTransferToUserName,
          'initiatedBy': actor.uid,
          'performedBy': actor.uid,
          'status': 'COMPLETED',
          'reason': reason.trim(),
          'createdAt': now,
          'completedAt': now,
        });
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  /// Security-assisted direct custody transfer (when security confirms physical handover).
  Future<void> securityAssistedTransfer({
    required String societyId,
    required String itemId,
    required String newCustodianId,
    required String newCustodianName,
    String notes = '',
  }) async {
    try {
      final actor = await _requireRole(
        societyId,
        RolePermissions.canOperateSecurityDesk,
        'Only authorized security staff or admins can perform security-assisted transfers.',
      );
      final txId = CodeGenerator.generateId(length: 12);

      await _firestore.runTransaction((tx) async {
        final itemRef = _itemsRef(societyId).doc(itemId);
        final snap = await tx.get(itemRef);
        if (!snap.exists) {
          throw AppException('Equipment item not found.');
        }
        final item = TrackedEquipmentItem.fromFirestore(snap, societyId);
        if (item.isRetired) {
          throw AppException('Retired equipment cannot be transferred.');
        }
        if (item.status == TrackedEquipmentStatus.available) {
          throw AppException('Use Issue Equipment for available items.');
        }
        if (item.isGroupRestricted) {
          final inGroup = await _isGroupMemberInTx(
            tx,
            societyId,
            item.allowedGroupId!,
            newCustodianId,
          );
          if (!inGroup) {
            throw AppException(
              'This equipment is restricted to ${item.allowedGroupName ?? "group"} members only.',
            );
          }
        }

        final now = FieldValue.serverTimestamp();
        tx.update(itemRef, {
          'status': TrackedEquipmentStatus.issued.value,
          'currentCustodianId': newCustodianId,
          'currentCustodianName': newCustodianName,
          'currentLocationType': EquipmentLocationType.residentPossession.value,
          'currentLocationId': newCustodianName,
          'pendingTransferToUserId': null,
          'pendingTransferToUserName': null,
          'pendingTransferByUserId': null,
          'pendingTransferTransactionId': null,
          'lastTransactionAt': now,
          'updatedAt': now,
        });

        tx.set(_txRef(societyId).doc(txId), {
          'id': txId,
          'societyId': societyId,
          'itemId': itemId,
          'itemName': item.name,
          'itemNumber': item.itemNumber,
          'transactionType':
              CirculationTransactionType.custodyTransferAccepted.value,
          'fromUserId': item.currentCustodianId,
          'fromUserName': item.currentCustodianName,
          'toUserId': newCustodianId,
          'toUserName': newCustodianName,
          'fromLocation': item.currentLocationType.value,
          'toLocation': EquipmentLocationType.residentPossession.value,
          'initiatedBy': actor.uid,
          'acceptedBy': actor.uid,
          'performedBy': actor.uid,
          'status': 'COMPLETED',
          'notes': 'Security-assisted transfer. ${notes.trim()}'.trim(),
          'createdAt': now,
          'completedAt': now,
        });
      });

      await _sendNotificationSafe(
        userId: newCustodianId,
        title: 'Equipment Transferred: $newCustodianName',
        body: 'Security confirmed custody transfer of equipment to you.',
        type: 'equipment_transfer_accepted',
        data: {
          'route': '/circulation/item/$itemId',
          'itemId': itemId,
          'societyId': societyId,
        },
      );
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  // ===========================================================================
  // Keep Overnight & Extensions
  // ===========================================================================

  Future<void> keepOvernight({
    required String societyId,
    required String itemId,
    required DateTime expectedReturnAt,
    String notes = '',
    bool isExtension = false,
  }) async {
    try {
      final actor = await _requireActiveMember(societyId);
      final txId = CodeGenerator.generateId(length: 12);

      await _firestore.runTransaction((tx) async {
        final itemRef = _itemsRef(societyId).doc(itemId);
        final snap = await tx.get(itemRef);
        if (!snap.exists) {
          throw AppException('Equipment item not found.');
        }
        final item = TrackedEquipmentItem.fromFirestore(snap, societyId);
        final check = EquipmentCirculationEngine.validateKeepOvernight(
          item: item,
          actorUid: actor.uid,
          expectedReturnAt: expectedReturnAt,
          now: DateTime.now(),
        );
        if (!check.isValid) {
          throw AppException(check.errorMessage!);
        }

        final now = FieldValue.serverTimestamp();
        tx.update(itemRef, {
          'status': TrackedEquipmentStatus.keptOvernight.value,
          'currentLocationType': EquipmentLocationType.residentPossession.value,
          'expectedReturnAt': Timestamp.fromDate(expectedReturnAt),
          'lastTransactionAt': now,
          'updatedAt': now,
        });

        tx.set(_txRef(societyId).doc(txId), {
          'id': txId,
          'societyId': societyId,
          'itemId': itemId,
          'itemName': item.name,
          'itemNumber': item.itemNumber,
          'transactionType': isExtension
              ? CirculationTransactionType.overnightExtension.value
              : CirculationTransactionType.overnightRetention.value,
          'fromUserId': actor.uid,
          'fromUserName': actor.displayName,
          'toUserId': actor.uid,
          'toUserName': actor.displayName,
          'fromLocation': item.currentLocationType.value,
          'toLocation': EquipmentLocationType.residentPossession.value,
          'initiatedBy': actor.uid,
          'performedBy': actor.uid,
          'status': 'COMPLETED',
          'notes': notes.trim(),
          'expectedReturnAt': Timestamp.fromDate(expectedReturnAt),
          'createdAt': now,
          'completedAt': now,
        });
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  // ===========================================================================
  // Return to Security
  // ===========================================================================

  Future<void> requestReturnToSecurity({
    required String societyId,
    required String itemId,
    String notes = '',
  }) async {
    try {
      final actor = await _requireActiveMember(societyId);
      final txId = CodeGenerator.generateId(length: 12);

      await _firestore.runTransaction((tx) async {
        final itemRef = _itemsRef(societyId).doc(itemId);
        final snap = await tx.get(itemRef);
        if (!snap.exists) {
          throw AppException('Equipment item not found.');
        }
        final item = TrackedEquipmentItem.fromFirestore(snap, societyId);
        final check = EquipmentCirculationEngine.validateReturnRequest(
          item: item,
          actorUid: actor.uid,
        );
        if (!check.isValid) {
          throw AppException(check.errorMessage!);
        }

        final now = FieldValue.serverTimestamp();
        tx.update(itemRef, {
          'returnRequestedBy': actor.uid,
          'returnRequestedAt': now,
          'lastTransactionAt': now,
          'updatedAt': now,
        });

        tx.set(_txRef(societyId).doc(txId), {
          'id': txId,
          'societyId': societyId,
          'itemId': itemId,
          'itemName': item.name,
          'itemNumber': item.itemNumber,
          'transactionType': CirculationTransactionType.returnRequested.value,
          'fromUserId': actor.uid,
          'fromUserName': actor.displayName,
          'toUserName': 'Security Desk',
          'fromLocation': item.currentLocationType.value,
          'toLocation': EquipmentLocationType.securityDesk.value,
          'initiatedBy': actor.uid,
          'performedBy': actor.uid,
          'status': 'COMPLETED',
          'notes': notes.trim(),
          'createdAt': now,
          'completedAt': now,
        });
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  Future<void> confirmReturnToSecurity({
    required String societyId,
    required String itemId,
    required EquipmentCondition condition,
    String notes = '',
  }) async {
    try {
      final actor = await _requireRole(
        societyId,
        RolePermissions.canOperateSecurityDesk,
        'Only authorized security staff or admins can confirm physical return.',
      );

      late TrackedEquipmentItem prevItem;
      final txId = CodeGenerator.generateId(length: 12);

      await _firestore.runTransaction((tx) async {
        final itemRef = _itemsRef(societyId).doc(itemId);
        final snap = await tx.get(itemRef);
        if (!snap.exists) {
          throw AppException('Equipment item not found.');
        }
        final item = TrackedEquipmentItem.fromFirestore(snap, societyId);
        final check = EquipmentCirculationEngine.validateConfirmReturn(
          item: item,
          actorRole: actor.role,
        );
        if (!check.isValid) {
          throw AppException(check.errorMessage!);
        }

        // Only Good condition returns directly to AVAILABLE.
        // Damaged / Worn out / Empty / Requires inspection route to MAINTENANCE.
        final isUsable = condition == EquipmentCondition.good;
        final nextStatus = isUsable
            ? TrackedEquipmentStatus.available
            : TrackedEquipmentStatus.maintenance;
        final nextLoc = isUsable
            ? EquipmentLocationType.securityDesk
            : EquipmentLocationType.maintenanceArea;

        final now = FieldValue.serverTimestamp();
        tx.update(itemRef, {
          'status': nextStatus.value,
          'condition': condition.value,
          'currentCustodianId': null,
          'currentCustodianName': null,
          'currentLocationType': nextLoc.value,
          'currentLocationId': nextLoc.label,
          'currentSessionId': null,
          'pendingTransferToUserId': null,
          'pendingTransferToUserName': null,
          'pendingTransferByUserId': null,
          'pendingTransferTransactionId': null,
          'returnRequestedBy': null,
          'returnRequestedAt': null,
          'expectedReturnAt': null,
          'lastTransactionAt': now,
          'updatedAt': now,
        });

        tx.set(_txRef(societyId).doc(txId), {
          'id': txId,
          'societyId': societyId,
          'itemId': itemId,
          'itemName': item.name,
          'itemNumber': item.itemNumber,
          'transactionType': CirculationTransactionType.returnConfirmed.value,
          'fromUserId': item.currentCustodianId,
          'fromUserName': item.currentCustodianName,
          'toUserId': actor.uid,
          'toUserName': 'Security Desk (${actor.displayName})',
          'fromLocation': item.currentLocationType.value,
          'toLocation': nextLoc.value,
          'initiatedBy': item.returnRequestedBy ?? item.currentCustodianId ?? actor.uid,
          'acceptedBy': actor.uid,
          'performedBy': actor.uid,
          'status': 'COMPLETED',
          'condition': condition.value,
          'notes': notes.trim(),
          'createdAt': now,
          'completedAt': now,
        });

        prevItem = item;
      });

      final prevCustodian = prevItem.currentCustodianId;
      if (prevCustodian != null && prevCustodian.isNotEmpty) {
        await _sendNotificationSafe(
          userId: prevCustodian,
          title: 'Return Confirmed: ${prevItem.itemNumber}',
          body:
              'Security confirmed return of ${prevItem.name} (${prevItem.itemNumber}) in ${condition.label} condition.',
          type: 'equipment_return_confirmed',
          data: {
            'route': '/circulation/item/$itemId',
            'itemId': itemId,
            'societyId': societyId,
          },
        );
      }
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  // ===========================================================================
  // Damage, Maintenance & Missing
  // ===========================================================================

  Future<void> reportDamage({
    required String societyId,
    required String itemId,
    required EquipmentCondition condition,
    String notes = '',
    String? photoUrl,
  }) async {
    try {
      final actor = await _requireActiveMember(societyId);
      final txId = CodeGenerator.generateId(length: 12);

      await _firestore.runTransaction((tx) async {
        final itemRef = _itemsRef(societyId).doc(itemId);
        final snap = await tx.get(itemRef);
        if (!snap.exists) {
          throw AppException('Equipment item not found.');
        }
        final item = TrackedEquipmentItem.fromFirestore(snap, societyId);
        if (item.isRetired) {
          throw AppException('Cannot report damage on a retired item.');
        }

        final now = FieldValue.serverTimestamp();
        final updates = <String, dynamic>{
          'condition': condition.value,
          'lastTransactionAt': now,
          'updatedAt': now,
        };
        if (item.status == TrackedEquipmentStatus.available) {
          updates['status'] = TrackedEquipmentStatus.maintenance.value;
          updates['currentLocationType'] =
              EquipmentLocationType.maintenanceArea.value;
        }
        tx.update(itemRef, updates);

        tx.set(_txRef(societyId).doc(txId), {
          'id': txId,
          'societyId': societyId,
          'itemId': itemId,
          'itemName': item.name,
          'itemNumber': item.itemNumber,
          'transactionType': CirculationTransactionType.damageReported.value,
          'fromUserId': actor.uid,
          'fromUserName': actor.displayName,
          'initiatedBy': actor.uid,
          'performedBy': actor.uid,
          'status': 'COMPLETED',
          'condition': condition.value,
          'notes': notes.trim(),
          if (photoUrl != null && photoUrl.trim().isNotEmpty)
            'photoUrl': photoUrl.trim(),
          'createdAt': now,
          'completedAt': now,
        });
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  Future<void> completeMaintenance({
    required String societyId,
    required String itemId,
    String notes = '',
  }) async {
    try {
      final actor = await _requireRole(
        societyId,
        (r) =>
            RolePermissions.canManageEquipment(r) ||
            RolePermissions.canOperateSecurityDesk(r),
        'Only staff or security can complete maintenance.',
      );
      final txId = CodeGenerator.generateId(length: 12);

      await _firestore.runTransaction((tx) async {
        final itemRef = _itemsRef(societyId).doc(itemId);
        final snap = await tx.get(itemRef);
        if (!snap.exists) {
          throw AppException('Equipment item not found.');
        }
        final item = TrackedEquipmentItem.fromFirestore(snap, societyId);
        if (item.status != TrackedEquipmentStatus.maintenance) {
          throw AppException('Item is not currently under maintenance.');
        }

        final now = FieldValue.serverTimestamp();
        tx.update(itemRef, {
          'status': TrackedEquipmentStatus.available.value,
          'condition': EquipmentCondition.good.value,
          'currentCustodianId': null,
          'currentCustodianName': null,
          'currentLocationType': EquipmentLocationType.securityDesk.value,
          'currentLocationId': EquipmentLocationType.securityDesk.label,
          'lastTransactionAt': now,
          'updatedAt': now,
        });

        tx.set(_txRef(societyId).doc(txId), {
          'id': txId,
          'societyId': societyId,
          'itemId': itemId,
          'itemName': item.name,
          'itemNumber': item.itemNumber,
          'transactionType':
              CirculationTransactionType.maintenanceCompleted.value,
          'toLocation': EquipmentLocationType.securityDesk.value,
          'initiatedBy': actor.uid,
          'performedBy': actor.uid,
          'status': 'COMPLETED',
          'condition': EquipmentCondition.good.value,
          'notes': notes.trim(),
          'createdAt': now,
          'completedAt': now,
        });
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  Future<void> markMissing({
    required String societyId,
    required String itemId,
    String notes = '',
  }) async {
    try {
      final actor = await _requireRole(
        societyId,
        (r) =>
            RolePermissions.canManageEquipment(r) ||
            RolePermissions.canOperateSecurityDesk(r),
        'Only staff or security can mark an item as missing.',
      );
      final txId = CodeGenerator.generateId(length: 12);

      await _firestore.runTransaction((tx) async {
        final itemRef = _itemsRef(societyId).doc(itemId);
        final snap = await tx.get(itemRef);
        if (!snap.exists) {
          throw AppException('Equipment item not found.');
        }
        final item = TrackedEquipmentItem.fromFirestore(snap, societyId);
        if (item.isRetired) {
          throw AppException('Retired items cannot be marked missing.');
        }

        final now = FieldValue.serverTimestamp();
        tx.update(itemRef, {
          'status': TrackedEquipmentStatus.missing.value,
          'currentLocationType': EquipmentLocationType.other.value,
          'pendingTransferToUserId': null,
          'pendingTransferToUserName': null,
          'pendingTransferByUserId': null,
          'pendingTransferTransactionId': null,
          'lastTransactionAt': now,
          'updatedAt': now,
        });

        tx.set(_txRef(societyId).doc(txId), {
          'id': txId,
          'societyId': societyId,
          'itemId': itemId,
          'itemName': item.name,
          'itemNumber': item.itemNumber,
          'transactionType': CirculationTransactionType.markedMissing.value,
          'fromUserId': item.currentCustodianId,
          'fromUserName': item.currentCustodianName,
          'initiatedBy': actor.uid,
          'performedBy': actor.uid,
          'status': 'COMPLETED',
          'notes': notes.trim(),
          'createdAt': now,
          'completedAt': now,
        });
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  Future<void> recoverMissingItem({
    required String societyId,
    required String itemId,
    required EquipmentCondition condition,
    String notes = '',
  }) async {
    try {
      final actor = await _requireRole(
        societyId,
        (r) =>
            RolePermissions.canManageEquipment(r) ||
            RolePermissions.canOperateSecurityDesk(r),
        'Only staff or security can recover a missing item.',
      );
      final txId = CodeGenerator.generateId(length: 12);

      await _firestore.runTransaction((tx) async {
        final itemRef = _itemsRef(societyId).doc(itemId);
        final snap = await tx.get(itemRef);
        if (!snap.exists) {
          throw AppException('Equipment item not found.');
        }
        final item = TrackedEquipmentItem.fromFirestore(snap, societyId);
        if (item.status != TrackedEquipmentStatus.missing) {
          throw AppException('Item is not marked as missing.');
        }

        final isUsable = condition == EquipmentCondition.good;
        final nextStatus = isUsable
            ? TrackedEquipmentStatus.available
            : TrackedEquipmentStatus.maintenance;
        final nextLoc = isUsable
            ? EquipmentLocationType.securityDesk
            : EquipmentLocationType.maintenanceArea;

        final now = FieldValue.serverTimestamp();
        tx.update(itemRef, {
          'status': nextStatus.value,
          'condition': condition.value,
          'currentCustodianId': null,
          'currentCustodianName': null,
          'currentLocationType': nextLoc.value,
          'currentLocationId': nextLoc.label,
          'expectedReturnAt': null,
          'lastTransactionAt': now,
          'updatedAt': now,
        });

        tx.set(_txRef(societyId).doc(txId), {
          'id': txId,
          'societyId': societyId,
          'itemId': itemId,
          'itemName': item.name,
          'itemNumber': item.itemNumber,
          'transactionType': CirculationTransactionType.foundRecovered.value,
          'toLocation': nextLoc.value,
          'initiatedBy': actor.uid,
          'performedBy': actor.uid,
          'status': 'COMPLETED',
          'condition': condition.value,
          'notes': notes.trim(),
          'createdAt': now,
          'completedAt': now,
        });
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  // ===========================================================================
  // Retirement & Reinstatement
  // ===========================================================================

  Future<String> requestRetirement({
    required String societyId,
    required String itemId,
    required RetirementReason reason,
    String notes = '',
    String? photoUrl,
  }) async {
    try {
      final actor = await _requireRole(
        societyId,
        RolePermissions.canInitiateRetirementRequest,
        'Only security staff, equipment managers, or admins can request retirement.',
      );
      final reqId = CodeGenerator.generateId(length: 10);
      final txId = CodeGenerator.generateId(length: 12);

      await _firestore.runTransaction((tx) async {
        final itemRef = _itemsRef(societyId).doc(itemId);
        final snap = await tx.get(itemRef);
        if (!snap.exists) {
          throw AppException('Equipment item not found.');
        }
        final item = TrackedEquipmentItem.fromFirestore(snap, societyId);
        if (item.isRetired) {
          throw AppException('This item is already retired.');
        }
        if (item.isWithResident ||
            (item.currentCustodianId != null &&
                item.currentCustodianId!.isNotEmpty)) {
          throw AppException(
            'Item must be returned to security or inspected before requesting retirement.',
          );
        }

        final now = FieldValue.serverTimestamp();
        tx.set(_retirementRequestsRef(societyId).doc(reqId), {
          'id': reqId,
          'societyId': societyId,
          'itemId': itemId,
          'itemName': item.name,
          'itemNumber': item.itemNumber,
          'categoryId': item.categoryId,
          'reason': reason.value,
          'notes': notes.trim(),
          if (photoUrl != null && photoUrl.trim().isNotEmpty)
            'photoUrl': photoUrl.trim(),
          'requestedBy': actor.uid,
          'requestedByName': actor.displayName,
          'status': RetirementRequestStatus.pending.value,
          'itemStatusAtRequest': item.status.value,
          'lastCustodianId': item.currentCustodianId,
          'lastLocationType': item.currentLocationType.value,
          'createdAt': now,
        });

        tx.set(_txRef(societyId).doc(txId), {
          'id': txId,
          'societyId': societyId,
          'itemId': itemId,
          'itemName': item.name,
          'itemNumber': item.itemNumber,
          'transactionType':
              CirculationTransactionType.retirementRequested.value,
          'initiatedBy': actor.uid,
          'performedBy': actor.uid,
          'status': 'COMPLETED',
          'reason': reason.value,
          'notes': notes.trim(),
          if (photoUrl != null && photoUrl.trim().isNotEmpty)
            'photoUrl': photoUrl.trim(),
          'createdAt': now,
          'completedAt': now,
        });
      });

      return reqId;
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  Future<void> retireEquipmentDirectly({
    required String societyId,
    required String itemId,
    required RetirementReason reason,
    String notes = '',
    String? photoUrl,
  }) async {
    try {
      final actor = await _requireRole(
        societyId,
        RolePermissions.canApproveEquipmentRetirement,
        'Only authorized administrators or equipment managers can retire equipment.',
      );
      final txId = CodeGenerator.generateId(length: 12);

      await _firestore.runTransaction((tx) async {
        final itemRef = _itemsRef(societyId).doc(itemId);
        final snap = await tx.get(itemRef);
        if (!snap.exists) {
          throw AppException('Equipment item not found.');
        }
        final item = TrackedEquipmentItem.fromFirestore(snap, societyId);
        final check = EquipmentCirculationEngine.validateRetire(
          item: item,
          actorRole: actor.role,
        );
        if (!check.isValid) {
          throw AppException(check.errorMessage!);
        }

        final now = FieldValue.serverTimestamp();
        tx.update(itemRef, {
          'status': TrackedEquipmentStatus.retired.value,
          'currentLocationType': EquipmentLocationType.other.value,
          'currentCustodianId': null,
          'currentCustodianName': null,
          'retiredAt': now,
          'retiredBy': actor.uid,
          'retirementReason': reason.value,
          'retirementNotes': notes.trim(),
          if (photoUrl != null && photoUrl.trim().isNotEmpty)
            'retirementPhotoUrl': photoUrl.trim(),
          'lastTransactionAt': now,
          'updatedAt': now,
        });

        tx.set(_txRef(societyId).doc(txId), {
          'id': txId,
          'societyId': societyId,
          'itemId': itemId,
          'itemName': item.name,
          'itemNumber': item.itemNumber,
          'transactionType': CirculationTransactionType.retired.value,
          'fromLocation': item.currentLocationType.value,
          'toLocation': EquipmentLocationType.other.value,
          'initiatedBy': actor.uid,
          'acceptedBy': actor.uid,
          'performedBy': actor.uid,
          'status': 'COMPLETED',
          'reason': reason.value,
          'notes': notes.trim(),
          if (photoUrl != null && photoUrl.trim().isNotEmpty)
            'photoUrl': photoUrl.trim(),
          'createdAt': now,
          'completedAt': now,
        });
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  Future<void> reviewRetirementRequest({
    required String societyId,
    required String requestId,
    required bool approve,
    String rejectionReason = '',
  }) async {
    try {
      final actor = await _requireRole(
        societyId,
        RolePermissions.canApproveEquipmentRetirement,
        'Only authorized administrators or equipment managers can review retirement requests.',
      );

      late EquipmentRetirementRequest req;
      final txId = CodeGenerator.generateId(length: 12);

      await _firestore.runTransaction((tx) async {
        final reqRef = _retirementRequestsRef(societyId).doc(requestId);
        final reqSnap = await tx.get(reqRef);
        if (!reqSnap.exists) {
          throw AppException('Retirement request not found.');
        }
        req = EquipmentRetirementRequest.fromFirestore(reqSnap, societyId);
        if (!req.isPending) {
          throw AppException('This retirement request has already been reviewed.');
        }

        final itemRef = _itemsRef(societyId).doc(req.itemId);
        final itemSnap = await tx.get(itemRef);
        if (!itemSnap.exists) {
          throw AppException('Equipment item not found.');
        }
        final item = TrackedEquipmentItem.fromFirestore(itemSnap, societyId);

        final now = FieldValue.serverTimestamp();
        if (approve) {
          final check = EquipmentCirculationEngine.validateRetire(
            item: item,
            actorRole: actor.role,
          );
          if (!check.isValid) {
            throw AppException(check.errorMessage!);
          }

          tx.update(itemRef, {
            'status': TrackedEquipmentStatus.retired.value,
            'currentLocationType': EquipmentLocationType.other.value,
            'currentCustodianId': null,
            'currentCustodianName': null,
            'retiredAt': now,
            'retiredBy': actor.uid,
            'retirementReason': req.reason,
            'retirementNotes': req.notes,
            if (req.photoUrl != null) 'retirementPhotoUrl': req.photoUrl,
            'lastTransactionAt': now,
            'updatedAt': now,
          });
        }

        tx.update(reqRef, {
          'status': approve
              ? RetirementRequestStatus.approved.value
              : RetirementRequestStatus.rejected.value,
          'reviewedBy': actor.uid,
          'reviewedByName': actor.displayName,
          if (!approve) 'rejectionReason': rejectionReason.trim(),
          'reviewedAt': now,
        });

        tx.set(_txRef(societyId).doc(txId), {
          'id': txId,
          'societyId': societyId,
          'itemId': req.itemId,
          'itemName': item.name,
          'itemNumber': item.itemNumber,
          'transactionType': approve
              ? CirculationTransactionType.retirementApproved.value
              : CirculationTransactionType.retirementRejected.value,
          'initiatedBy': req.requestedBy,
          'acceptedBy': actor.uid,
          'performedBy': actor.uid,
          'status': 'COMPLETED',
          'reason': approve ? req.reason : rejectionReason.trim(),
          'notes': approve ? req.notes : 'Retirement request rejected.',
          'createdAt': now,
          'completedAt': now,
        });
      });

      await _sendNotificationSafe(
        userId: req.requestedBy,
        title: approve
            ? 'Retirement Approved: ${req.itemNumber}'
            : 'Retirement Rejected: ${req.itemNumber}',
        body: approve
            ? '${req.itemName} (${req.itemNumber}) has been permanently retired.'
            : 'Retirement request for ${req.itemNumber} was rejected: $rejectionReason',
        type: 'equipment_retirement_reviewed',
        data: {
          'route': '/circulation/item/${req.itemId}',
          'itemId': req.itemId,
          'societyId': societyId,
        },
      );
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  Future<void> reinstateRetiredItem({
    required String societyId,
    required String itemId,
    required String reason,
  }) async {
    try {
      final actor = await _requireRole(
        societyId,
        RolePermissions.canReinstateRetiredEquipment,
        'Only society owners or administrators can reinstate retired equipment.',
      );
      final txId = CodeGenerator.generateId(length: 12);

      await _firestore.runTransaction((tx) async {
        final itemRef = _itemsRef(societyId).doc(itemId);
        final snap = await tx.get(itemRef);
        if (!snap.exists) {
          throw AppException('Equipment item not found.');
        }
        final item = TrackedEquipmentItem.fromFirestore(snap, societyId);
        final check = EquipmentCirculationEngine.validateReinstate(
          item: item,
          actorRole: actor.role,
          reason: reason,
        );
        if (!check.isValid) {
          throw AppException(check.errorMessage!);
        }

        final now = FieldValue.serverTimestamp();
        tx.update(itemRef, {
          'status': TrackedEquipmentStatus.available.value,
          'condition': EquipmentCondition.requiresInspection.value,
          'currentLocationType': EquipmentLocationType.securityDesk.value,
          'currentLocationId': EquipmentLocationType.securityDesk.label,
          'retiredAt': null,
          'retiredBy': null,
          'retirementReason': null,
          'retirementNotes': null,
          'lastTransactionAt': now,
          'updatedAt': now,
        });

        tx.set(_txRef(societyId).doc(txId), {
          'id': txId,
          'societyId': societyId,
          'itemId': itemId,
          'itemName': item.name,
          'itemNumber': item.itemNumber,
          'transactionType': CirculationTransactionType.reinstated.value,
          'toLocation': EquipmentLocationType.securityDesk.value,
          'initiatedBy': actor.uid,
          'performedBy': actor.uid,
          'status': 'COMPLETED',
          'reason': reason.trim(),
          'notes': 'Controlled reinstatement from RETIRED.',
          'createdAt': now,
          'completedAt': now,
        });
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  // ===========================================================================
  // Playing Sessions (Custody-preserving)
  // ===========================================================================

  Future<String> startPlayingSession({
    required String societyId,
    required String sport,
    required String courtOrLocation,
    required List<String> equipmentItemIds,
    required Map<String, String> participantNames,
    String notes = '',
  }) async {
    try {
      final actor = await _requireActiveMember(societyId);
      final sessionId = CodeGenerator.generateId(length: 10);
      final participants = {
        actor.uid: actor.displayName,
        ...participantNames,
      };

      await _firestore.runTransaction((tx) async {
        final now = FieldValue.serverTimestamp();
        final itemSnaps = <DocumentSnapshot<Map<String, dynamic>>>[];
        for (final itemId in equipmentItemIds) {
          itemSnaps.add(await tx.get(_itemsRef(societyId).doc(itemId)));
        }

        tx.set(_sessionsRef(societyId).doc(sessionId), {
          'id': sessionId,
          'societyId': societyId,
          'sport': sport.trim(),
          'courtOrLocation': courtOrLocation.trim(),
          'organizerId': actor.uid,
          'organizerName': actor.displayName,
          'participantIds': participants.keys.toList(),
          'participantNames': participants,
          'equipmentItemIds': equipmentItemIds,
          'startTime': now,
          'endTime': null,
          'status': EquipmentSessionStatus.active.value,
          'notes': notes.trim(),
          'createdAt': now,
        });

        for (final snap in itemSnaps) {
          if (!snap.exists) continue;
          final item = TrackedEquipmentItem.fromFirestore(snap, societyId);
          if (item.isRetired) continue;
          tx.update(snap.reference, {
            'status': TrackedEquipmentStatus.inUse.value,
            'currentLocationType': EquipmentLocationType.sportsCourt.value,
            'currentLocationId': courtOrLocation.trim(),
            'currentSessionId': sessionId,
            'lastTransactionAt': now,
            'updatedAt': now,
          });
          final txId = CodeGenerator.generateId(length: 12);
          tx.set(_txRef(societyId).doc(txId), {
            'id': txId,
            'societyId': societyId,
            'itemId': item.id,
            'itemName': item.name,
            'itemNumber': item.itemNumber,
            'transactionType': CirculationTransactionType.sessionStart.value,
            'fromUserId': item.currentCustodianId,
            'fromUserName': item.currentCustodianName,
            'toLocation': EquipmentLocationType.sportsCourt.value,
            'initiatedBy': actor.uid,
            'performedBy': actor.uid,
            'status': 'COMPLETED',
            'notes': 'Session: $sport at $courtOrLocation (custodian unchanged)',
            'createdAt': now,
            'completedAt': now,
          });
        }
      });

      return sessionId;
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  /// Ends a playing session.
  /// IMPORTANT: Never automatically marks items as returned or changes custody.
  Future<void> endPlayingSession({
    required String societyId,
    required String sessionId,
  }) async {
    try {
      final actor = await _requireActiveMember(societyId);

      await _firestore.runTransaction((tx) async {
        final sessionRef = _sessionsRef(societyId).doc(sessionId);
        final sessionSnap = await tx.get(sessionRef);
        if (!sessionSnap.exists) {
          throw AppException('Session not found.');
        }
        final session = EquipmentSession.fromFirestore(sessionSnap, societyId);
        if (!session.isActive) return;

        final itemSnaps = <DocumentSnapshot<Map<String, dynamic>>>[];
        for (final itemId in session.equipmentItemIds) {
          itemSnaps.add(await tx.get(_itemsRef(societyId).doc(itemId)));
        }

        final now = FieldValue.serverTimestamp();
        tx.update(sessionRef, {
          'status': EquipmentSessionStatus.ended.value,
          'endTime': now,
        });

        for (final snap in itemSnaps) {
          if (!snap.exists) continue;
          final item = TrackedEquipmentItem.fromFirestore(snap, societyId);
          // Only clear session link and move status from IN_USE -> ISSUED;
          // custody remains strictly with item.currentCustodianId.
          if (item.currentSessionId == sessionId) {
            final nextStatus = item.status == TrackedEquipmentStatus.inUse
                ? TrackedEquipmentStatus.issued
                : item.status;
            tx.update(snap.reference, {
              'status': nextStatus.value,
              'currentSessionId': null,
              if (item.currentLocationType == EquipmentLocationType.sportsCourt)
                'currentLocationType':
                    EquipmentLocationType.residentPossession.value,
              'lastTransactionAt': now,
              'updatedAt': now,
            });
          }
          final txId = CodeGenerator.generateId(length: 12);
          tx.set(_txRef(societyId).doc(txId), {
            'id': txId,
            'societyId': societyId,
            'itemId': item.id,
            'itemName': item.name,
            'itemNumber': item.itemNumber,
            'transactionType': CirculationTransactionType.sessionEnd.value,
            'fromUserId': item.currentCustodianId,
            'fromUserName': item.currentCustodianName,
            'initiatedBy': actor.uid,
            'performedBy': actor.uid,
            'status': 'COMPLETED',
            'notes':
                'Session ended. Custody remains with ${item.currentCustodianName ?? 'current custodian'}.',
            'createdAt': now,
            'completedAt': now,
          });
        }
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  Future<void> addSessionParticipant({
    required String societyId,
    required String sessionId,
    required String userId,
    required String displayName,
  }) async {
    try {
      await _requireActiveMember(societyId);
      await _sessionsRef(societyId).doc(sessionId).update({
        'participantIds': FieldValue.arrayUnion([userId]),
        'participantNames.$userId': displayName,
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  // ===========================================================================
  // Security Shift Handover
  // ===========================================================================

  Future<String> recordShiftHandover({
    required String societyId,
    String? incomingGuardId,
    String? incomingGuardName,
    required List<String> availableItemIds,
    required List<String> outstandingItemIds,
    required List<String> maintenanceItemIds,
    String notes = '',
  }) async {
    try {
      final actor = await _requireRole(
        societyId,
        RolePermissions.canOperateSecurityDesk,
        'Only authorized security staff or admins can record shift handovers.',
      );
      final id = CodeGenerator.generateId(length: 10);
      await _handoversRef(societyId).doc(id).set({
        'id': id,
        'societyId': societyId,
        'outgoingGuardId': actor.uid,
        'outgoingGuardName': actor.displayName,
        if (incomingGuardId != null) 'incomingGuardId': incomingGuardId,
        if (incomingGuardName != null) 'incomingGuardName': incomingGuardName,
        'availableItemIds': availableItemIds,
        'outstandingItemIds': outstandingItemIds,
        'maintenanceItemIds': maintenanceItemIds,
        'notes': notes.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      return id;
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }


  // ===========================================================================
  // Helpers
  // ===========================================================================

  Future<bool> _isGroupMemberInTx(
    Transaction tx,
    String societyId,
    String groupId,
    String userId,
  ) async {
    final doc = await tx.get(
      _societyRef(societyId)
          .collection(AppConstants.groupsSubcollection)
          .doc(groupId)
          .collection(AppConstants.membersSubcollection)
          .doc(userId),
    );
    return doc.exists && doc.data()?['status'] == 'active';
  }

  Future<({String uid, String displayName, CommunityRole role})>
      _requireActiveMember(String societyId) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw AppException('You must be signed in.');
    }
    final doc = await _societyRef(societyId)
        .collection(AppConstants.membersSubcollection)
        .doc(user.uid)
        .get();
    if (!doc.exists) {
      throw AppException('You are not a member of this society.');
    }
    final data = doc.data() ?? {};
    if (data['membershipStatus'] != 'active') {
      throw AppException('Your society membership is not active.');
    }
    final role = CommunityRole.fromString(data['role'] as String?);
    if (role == CommunityRole.guest) {
      throw AppException('Guests cannot perform equipment operations.');
    }
    final displayName = (data['displayName'] as String?)?.trim().isNotEmpty == true
        ? data['displayName'] as String
        : (user.displayName ?? 'Resident');
    return (uid: user.uid, displayName: displayName, role: role);
  }

  Future<({String uid, String displayName, CommunityRole role})> _requireRole(
    String societyId,
    bool Function(CommunityRole role) predicate,
    String errorMessage,
  ) async {
    final member = await _requireActiveMember(societyId);
    if (!predicate(member.role)) {
      throw AppException(errorMessage);
    }
    return member;
  }

  Future<void> _sendNotificationSafe({
    required String userId,
    required String title,
    required String body,
    required String type,
    Map<String, dynamic> data = const {},
  }) async {
    try {
      await _notifications.saveNotification(
        userId: userId,
        title: title,
        body: body,
        type: type,
        data: data,
      );
    } catch (_) {
      // Notification delivery is best-effort and must not fail the custody transaction.
    }
  }
}
