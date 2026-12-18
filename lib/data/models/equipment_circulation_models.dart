import 'package:cloud_firestore/cloud_firestore.dart';

/// Lifecycle status of an individually tracked equipment item.
enum TrackedEquipmentStatus {
  available('AVAILABLE', 'Available'),
  issued('ISSUED', 'Issued'),
  inUse('IN_USE', 'In Use'),
  keptOvernight('KEPT_OVERNIGHT', 'Kept Overnight'),
  pendingTransfer('PENDING_TRANSFER', 'Pending Transfer'),
  maintenance('MAINTENANCE', 'Maintenance'),
  missing('MISSING', 'Missing'),
  retired('RETIRED', 'Retired');

  const TrackedEquipmentStatus(this.value, this.label);
  final String value;
  final String label;

  static TrackedEquipmentStatus fromString(String? value) {
    return TrackedEquipmentStatus.values.firstWhere(
      (s) => s.value == value,
      orElse: () => TrackedEquipmentStatus.available,
    );
  }
}

/// Physical location type of an equipment item, kept separate from custodian.
enum EquipmentLocationType {
  securityDesk('SECURITY_DESK', 'Security Desk'),
  residentPossession('RESIDENT_POSSESSION', 'Resident Possession'),
  sportsCourt('SPORTS_COURT', 'Sports Court'),
  maintenanceArea('MAINTENANCE_AREA', 'Maintenance Area'),
  other('OTHER', 'Other');

  const EquipmentLocationType(this.value, this.label);
  final String value;
  final String label;

  static EquipmentLocationType fromString(String? value) {
    return EquipmentLocationType.values.firstWhere(
      (l) => l.value == value,
      orElse: () => EquipmentLocationType.securityDesk,
    );
  }
}

/// Condition of an equipment item recorded at registration, return, or inspection.
enum EquipmentCondition {
  good('Good', 'Good'),
  wornOut('Worn out', 'Worn out'),
  damaged('Damaged', 'Damaged'),
  empty('Empty', 'Empty'),
  requiresInspection('Requires inspection', 'Requires inspection');

  const EquipmentCondition(this.value, this.label);
  final String value;
  final String label;

  static EquipmentCondition fromString(String? value) {
    return EquipmentCondition.values.firstWhere(
      (c) => c.value.toLowerCase() == (value ?? '').toLowerCase(),
      orElse: () => EquipmentCondition.good,
    );
  }
}

/// Predefined retirement / disposal reasons.
enum RetirementReason {
  wornOut('Worn out', 'Worn out'),
  damaged('Damaged', 'Damaged'),
  empty('Empty / Consumable exhausted', 'Empty / Consumable exhausted'),
  lost('Lost', 'Lost'),
  beyondRepair('Beyond repair', 'Beyond repair'),
  expired('Expired', 'Expired'),
  other('Other', 'Other');

  const RetirementReason(this.value, this.label);
  final String value;
  final String label;

  static RetirementReason fromString(String? value) {
    return RetirementReason.values.firstWhere(
      (r) => r.value.toLowerCase() == (value ?? '').toLowerCase(),
      orElse: () => RetirementReason.other,
    );
  }
}

/// Auditable transaction types for every state-changing event.
enum CirculationTransactionType {
  initialRegistration('INITIAL_REGISTRATION', 'Initial Registration'),
  issue('ISSUE', 'Issued from Security'),
  sessionStart('SESSION_START', 'Playing Session Started'),
  sessionEnd('SESSION_END', 'Playing Session Ended'),
  custodyTransferRequested(
    'CUSTODY_TRANSFER_REQUESTED',
    'Custody Transfer Requested',
  ),
  custodyTransferAccepted(
    'CUSTODY_TRANSFER_ACCEPTED',
    'Custody Transfer Accepted',
  ),
  custodyTransferRejected(
    'CUSTODY_TRANSFER_REJECTED',
    'Custody Transfer Rejected',
  ),
  custodyTransferCancelled(
    'CUSTODY_TRANSFER_CANCELLED',
    'Custody Transfer Cancelled',
  ),
  overnightRetention('OVERNIGHT_RETENTION', 'Kept Overnight'),
  overnightExtension('OVERNIGHT_EXTENSION', 'Overnight Extension'),
  returnRequested('RETURN_REQUESTED', 'Return Requested'),
  returnConfirmed('RETURN_CONFIRMED', 'Return Confirmed'),
  damageReported('DAMAGE_REPORTED', 'Damage Reported'),
  maintenanceStarted('MAINTENANCE_STARTED', 'Maintenance Started'),
  maintenanceCompleted('MAINTENANCE_COMPLETED', 'Maintenance Completed'),
  markedMissing('MARKED_MISSING', 'Marked Missing'),
  foundRecovered('FOUND_RECOVERED', 'Recovered / Found'),
  retirementRequested('RETIREMENT_REQUESTED', 'Retirement Requested'),
  retirementApproved('RETIREMENT_APPROVED', 'Retirement Approved'),
  retirementRejected('RETIREMENT_REJECTED', 'Retirement Rejected'),
  retired('RETIRED', 'Retired / Discarded'),
  reinstated('REINSTATED', 'Reinstated');

  const CirculationTransactionType(this.value, this.label);
  final String value;
  final String label;

  static CirculationTransactionType fromString(String? value) {
    return CirculationTransactionType.values.firstWhere(
      (t) => t.value == value,
      orElse: () => CirculationTransactionType.initialRegistration,
    );
  }
}

enum EquipmentSessionStatus {
  active('ACTIVE', 'Active'),
  ended('ENDED', 'Ended');

  const EquipmentSessionStatus(this.value, this.label);
  final String value;
  final String label;

  static EquipmentSessionStatus fromString(String? value) {
    return EquipmentSessionStatus.values.firstWhere(
      (s) => s.value == value,
      orElse: () => EquipmentSessionStatus.active,
    );
  }
}

enum RetirementRequestStatus {
  pending('PENDING', 'Pending Review'),
  approved('APPROVED', 'Approved'),
  rejected('REJECTED', 'Rejected');

  const RetirementRequestStatus(this.value, this.label);
  final String value;
  final String label;

  static RetirementRequestStatus fromString(String? value) {
    return RetirementRequestStatus.values.firstWhere(
      (s) => s.value == value,
      orElse: () => RetirementRequestStatus.pending,
    );
  }
}

/// Configurable equipment category under `societies/{societyId}/equipmentCategories`.
class EquipmentCategory {
  const EquipmentCategory({
    required this.id,
    required this.societyId,
    required this.name,
    this.description = '',
    this.isEnabled = true,
    this.requiresIndividualTracking = true,
    this.isConsumable = false,
    this.requiresSecurityIssuance = true,
    this.createdBy = '',
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String societyId;
  final String name;
  final String description;
  final bool isEnabled;
  final bool requiresIndividualTracking;
  final bool isConsumable;
  final bool requiresSecurityIssuance;
  final String createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory EquipmentCategory.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
    String societyId,
  ) {
    final data = doc.data() ?? {};
    return EquipmentCategory(
      id: doc.id,
      societyId: data['societyId'] as String? ?? societyId,
      name: data['name'] as String? ?? '',
      description: data['description'] as String? ?? '',
      isEnabled: data['isEnabled'] as bool? ?? true,
      requiresIndividualTracking:
          data['requiresIndividualTracking'] as bool? ?? true,
      isConsumable: data['isConsumable'] as bool? ?? false,
      requiresSecurityIssuance:
          data['requiresSecurityIssuance'] as bool? ?? true,
      createdBy: data['createdBy'] as String? ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'societyId': societyId,
        'name': name,
        'description': description,
        'isEnabled': isEnabled,
        'requiresIndividualTracking': requiresIndividualTracking,
        'isConsumable': isConsumable,
        'requiresSecurityIssuance': requiresSecurityIssuance,
        'createdBy': createdBy,
      };
}

/// Individually tracked physical equipment item under
/// `societies/{societyId}/equipmentItems/{itemId}`.
class TrackedEquipmentItem {
  const TrackedEquipmentItem({
    required this.id,
    required this.societyId,
    required this.categoryId,
    this.categoryName = '',
    required this.name,
    required this.itemNumber,
    required this.qrCodeValue,
    required this.status,
    required this.condition,
    this.currentCustodianId,
    this.currentCustodianName,
    required this.currentLocationType,
    this.currentLocationId = '',
    this.currentSessionId,
    this.pendingTransferToUserId,
    this.pendingTransferToUserName,
    this.pendingTransferByUserId,
    this.pendingTransferTransactionId,
    this.returnRequestedBy,
    this.returnRequestedAt,
    this.purchaseDate,
    this.purchaseCost,
    this.brand,
    this.description = '',
    this.supplier,
    this.warrantyOrExpiryDate,
    this.notes = '',
    this.imageUrl,
    this.expectedReturnAt,
    this.lastTransactionAt,
    this.lastIssuedBy,
    this.lastIssuedAt,
    this.retiredAt,
    this.retiredBy,
    this.retirementReason,
    this.retirementNotes,
    this.retirementPhotoUrl,
    this.replacedByItemId,
    this.replacesItemId,
    this.accessScope = 'everyone',
    this.allowedGroupId,
    this.allowedGroupName,
    this.circulationCount = 0,
    this.createdAt,
    this.updatedAt,
    this.createdBy = '',
  });

  final String id;
  final String societyId;
  final String categoryId;
  final String categoryName;
  final String name;
  final String itemNumber;
  final String qrCodeValue;
  final TrackedEquipmentStatus status;
  final EquipmentCondition condition;
  final String? currentCustodianId;
  final String? currentCustodianName;
  final EquipmentLocationType currentLocationType;
  final String currentLocationId;
  final String? currentSessionId;
  final String? pendingTransferToUserId;
  final String? pendingTransferToUserName;
  final String? pendingTransferByUserId;
  final String? pendingTransferTransactionId;
  final String? returnRequestedBy;
  final DateTime? returnRequestedAt;
  final DateTime? purchaseDate;
  final double? purchaseCost;
  final String? brand;
  final String description;
  final String? supplier;
  final DateTime? warrantyOrExpiryDate;
  final String notes;
  final String? imageUrl;
  final DateTime? expectedReturnAt;
  final DateTime? lastTransactionAt;
  final String? lastIssuedBy;
  final DateTime? lastIssuedAt;
  final DateTime? retiredAt;
  final String? retiredBy;
  final String? retirementReason;
  final String? retirementNotes;
  final String? retirementPhotoUrl;
  final String? replacedByItemId;
  final String? replacesItemId;
  final String accessScope; // 'everyone' | 'groupMembers'
  final String? allowedGroupId;
  final String? allowedGroupName;
  final int circulationCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String createdBy;

  bool get isGroupRestricted =>
      accessScope == 'groupMembers' &&
      allowedGroupId != null &&
      allowedGroupId!.isNotEmpty;

  bool get isRetired => status == TrackedEquipmentStatus.retired;
  bool get isAvailable => status == TrackedEquipmentStatus.available;
  bool get isWithResident =>
      currentLocationType == EquipmentLocationType.residentPossession ||
      status == TrackedEquipmentStatus.issued ||
      status == TrackedEquipmentStatus.inUse ||
      status == TrackedEquipmentStatus.keptOvernight ||
      status == TrackedEquipmentStatus.pendingTransfer;

  factory TrackedEquipmentItem.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
    String societyId,
  ) {
    final data = doc.data() ?? {};
    return TrackedEquipmentItem(
      id: doc.id,
      societyId: data['societyId'] as String? ?? societyId,
      categoryId: data['categoryId'] as String? ?? '',
      categoryName: data['categoryName'] as String? ?? '',
      name: data['name'] as String? ?? '',
      itemNumber: data['itemNumber'] as String? ?? '',
      qrCodeValue: data['qrCodeValue'] as String? ?? '',
      status: TrackedEquipmentStatus.fromString(data['status'] as String?),
      condition: EquipmentCondition.fromString(data['condition'] as String?),
      currentCustodianId: data['currentCustodianId'] as String?,
      currentCustodianName: data['currentCustodianName'] as String?,
      currentLocationType: EquipmentLocationType.fromString(
        data['currentLocationType'] as String?,
      ),
      currentLocationId: data['currentLocationId'] as String? ?? '',
      currentSessionId: data['currentSessionId'] as String?,
      pendingTransferToUserId: data['pendingTransferToUserId'] as String?,
      pendingTransferToUserName: data['pendingTransferToUserName'] as String?,
      pendingTransferByUserId: data['pendingTransferByUserId'] as String?,
      pendingTransferTransactionId:
          data['pendingTransferTransactionId'] as String?,
      returnRequestedBy: data['returnRequestedBy'] as String?,
      returnRequestedAt: (data['returnRequestedAt'] as Timestamp?)?.toDate(),
      purchaseDate: (data['purchaseDate'] as Timestamp?)?.toDate(),
      purchaseCost: (data['purchaseCost'] as num?)?.toDouble(),
      brand: data['brand'] as String?,
      description: data['description'] as String? ?? '',
      supplier: data['supplier'] as String?,
      warrantyOrExpiryDate:
          (data['warrantyOrExpiryDate'] as Timestamp?)?.toDate(),
      notes: data['notes'] as String? ?? '',
      imageUrl: data['imageUrl'] as String?,
      expectedReturnAt: (data['expectedReturnAt'] as Timestamp?)?.toDate(),
      lastTransactionAt: (data['lastTransactionAt'] as Timestamp?)?.toDate(),
      lastIssuedBy: data['lastIssuedBy'] as String?,
      lastIssuedAt: (data['lastIssuedAt'] as Timestamp?)?.toDate(),
      retiredAt: (data['retiredAt'] as Timestamp?)?.toDate(),
      retiredBy: data['retiredBy'] as String?,
      retirementReason: data['retirementReason'] as String?,
      retirementNotes: data['retirementNotes'] as String?,
      retirementPhotoUrl: data['retirementPhotoUrl'] as String?,
      replacedByItemId: data['replacedByItemId'] as String?,
      replacesItemId: data['replacesItemId'] as String?,
      accessScope: data['accessScope'] as String? ?? 'everyone',
      allowedGroupId: data['allowedGroupId'] as String?,
      allowedGroupName: data['allowedGroupName'] as String?,
      circulationCount: (data['circulationCount'] as num?)?.toInt() ?? 0,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
      createdBy: data['createdBy'] as String? ?? '',
    );
  }
}

/// Immutable audit transaction under
/// `societies/{societyId}/equipmentTransactions/{transactionId}`.
class CirculationTransaction {
  const CirculationTransaction({
    required this.id,
    required this.societyId,
    required this.itemId,
    this.itemName = '',
    this.itemNumber = '',
    required this.transactionType,
    this.fromUserId,
    this.fromUserName,
    this.toUserId,
    this.toUserName,
    this.fromLocation,
    this.toLocation,
    this.initiatedBy = '',
    this.acceptedBy,
    this.performedBy = '',
    this.performedByName = '',
    this.status = 'COMPLETED',
    this.condition,
    this.reason,
    this.notes = '',
    this.photoUrl,
    this.expectedReturnAt,
    this.createdAt,
    this.completedAt,
  });

  final String id;
  final String societyId;
  final String itemId;
  final String itemName;
  final String itemNumber;
  final CirculationTransactionType transactionType;
  final String? fromUserId;
  final String? fromUserName;
  final String? toUserId;
  final String? toUserName;
  final String? fromLocation;
  final String? toLocation;
  final String initiatedBy;
  final String? acceptedBy;
  final String performedBy;
  final String performedByName;
  final String status;
  final String? condition;
  final String? reason;
  final String notes;
  final String? photoUrl;
  final DateTime? expectedReturnAt;
  final DateTime? createdAt;
  final DateTime? completedAt;

  factory CirculationTransaction.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
    String societyId,
  ) {
    final data = doc.data() ?? {};
    return CirculationTransaction(
      id: doc.id,
      societyId: data['societyId'] as String? ?? societyId,
      itemId: data['itemId'] as String? ?? '',
      itemName: data['itemName'] as String? ?? '',
      itemNumber: data['itemNumber'] as String? ?? '',
      transactionType: CirculationTransactionType.fromString(
        data['transactionType'] as String?,
      ),
      fromUserId: data['fromUserId'] as String?,
      fromUserName: data['fromUserName'] as String?,
      toUserId: data['toUserId'] as String?,
      toUserName: data['toUserName'] as String?,
      fromLocation: data['fromLocation'] as String?,
      toLocation: data['toLocation'] as String?,
      initiatedBy: data['initiatedBy'] as String? ?? '',
      acceptedBy: data['acceptedBy'] as String?,
      performedBy: data['performedBy'] as String? ?? '',
      performedByName: data['performedByName'] as String? ?? '',
      status: data['status'] as String? ?? 'COMPLETED',
      condition: data['condition'] as String?,
      reason: data['reason'] as String?,
      notes: data['notes'] as String? ?? '',
      photoUrl: data['photoUrl'] as String?,
      expectedReturnAt: (data['expectedReturnAt'] as Timestamp?)?.toDate(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      completedAt: (data['completedAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// Playing session involving one or more tracked equipment items under
/// `societies/{societyId}/equipmentSessions/{sessionId}`.
class EquipmentSession {
  const EquipmentSession({
    required this.id,
    required this.societyId,
    required this.sport,
    required this.courtOrLocation,
    required this.organizerId,
    this.organizerName = '',
    this.participantIds = const [],
    this.participantNames = const {},
    this.equipmentItemIds = const [],
    this.startTime,
    this.endTime,
    this.status = EquipmentSessionStatus.active,
    this.notes = '',
    this.createdAt,
  });

  final String id;
  final String societyId;
  final String sport;
  final String courtOrLocation;
  final String organizerId;
  final String organizerName;
  final List<String> participantIds;
  final Map<String, String> participantNames;
  final List<String> equipmentItemIds;
  final DateTime? startTime;
  final DateTime? endTime;
  final EquipmentSessionStatus status;
  final String notes;
  final DateTime? createdAt;

  bool get isActive => status == EquipmentSessionStatus.active;

  factory EquipmentSession.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
    String societyId,
  ) {
    final data = doc.data() ?? {};
    final rawNames = data['participantNames'] as Map? ?? const {};
    return EquipmentSession(
      id: doc.id,
      societyId: data['societyId'] as String? ?? societyId,
      sport: data['sport'] as String? ?? '',
      courtOrLocation: data['courtOrLocation'] as String? ?? '',
      organizerId: data['organizerId'] as String? ?? '',
      organizerName: data['organizerName'] as String? ?? '',
      participantIds:
          List<String>.from(data['participantIds'] as List? ?? const []),
      participantNames: rawNames.map(
        (k, v) => MapEntry(k.toString(), v.toString()),
      ),
      equipmentItemIds:
          List<String>.from(data['equipmentItemIds'] as List? ?? const []),
      startTime: (data['startTime'] as Timestamp?)?.toDate(),
      endTime: (data['endTime'] as Timestamp?)?.toDate(),
      status: EquipmentSessionStatus.fromString(data['status'] as String?),
      notes: data['notes'] as String? ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// Equipment retirement / disposal request under
/// `societies/{societyId}/equipmentRetirementRequests/{requestId}`.
class EquipmentRetirementRequest {
  const EquipmentRetirementRequest({
    required this.id,
    required this.societyId,
    required this.itemId,
    this.itemName = '',
    this.itemNumber = '',
    this.categoryId = '',
    required this.reason,
    this.notes = '',
    this.photoUrl,
    required this.requestedBy,
    this.requestedByName = '',
    this.status = RetirementRequestStatus.pending,
    this.reviewedBy,
    this.reviewedByName,
    this.rejectionReason,
    this.itemStatusAtRequest = '',
    this.lastCustodianId,
    this.lastLocationType = '',
    this.createdAt,
    this.reviewedAt,
  });

  final String id;
  final String societyId;
  final String itemId;
  final String itemName;
  final String itemNumber;
  final String categoryId;
  final String reason;
  final String notes;
  final String? photoUrl;
  final String requestedBy;
  final String requestedByName;
  final RetirementRequestStatus status;
  final String? reviewedBy;
  final String? reviewedByName;
  final String? rejectionReason;
  final String itemStatusAtRequest;
  final String? lastCustodianId;
  final String lastLocationType;
  final DateTime? createdAt;
  final DateTime? reviewedAt;

  bool get isPending => status == RetirementRequestStatus.pending;

  factory EquipmentRetirementRequest.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
    String societyId,
  ) {
    final data = doc.data() ?? {};
    return EquipmentRetirementRequest(
      id: doc.id,
      societyId: data['societyId'] as String? ?? societyId,
      itemId: data['itemId'] as String? ?? '',
      itemName: data['itemName'] as String? ?? '',
      itemNumber: data['itemNumber'] as String? ?? '',
      categoryId: data['categoryId'] as String? ?? '',
      reason: data['reason'] as String? ?? '',
      notes: data['notes'] as String? ?? '',
      photoUrl: data['photoUrl'] as String?,
      requestedBy: data['requestedBy'] as String? ?? '',
      requestedByName: data['requestedByName'] as String? ?? '',
      status: RetirementRequestStatus.fromString(data['status'] as String?),
      reviewedBy: data['reviewedBy'] as String?,
      reviewedByName: data['reviewedByName'] as String?,
      rejectionReason: data['rejectionReason'] as String?,
      itemStatusAtRequest: data['itemStatusAtRequest'] as String? ?? '',
      lastCustodianId: data['lastCustodianId'] as String?,
      lastLocationType: data['lastLocationType'] as String? ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      reviewedAt: (data['reviewedAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// Society-level equipment circulation policy under
/// `societies/{societyId}/equipmentPolicies/{policyId}`.
class EquipmentPolicy {
  const EquipmentPolicy({
    this.id = 'default',
    required this.societyId,
    this.requireAdminApprovalForRetirement = false,
    this.allowOvernightMultiDayExtension = true,
    this.requireAdminApprovalForExtension = false,
    this.defaultOvernightHours = 18,
    this.updatedAt,
    this.updatedBy = '',
  });

  final String id;
  final String societyId;
  final bool requireAdminApprovalForRetirement;
  final bool allowOvernightMultiDayExtension;
  final bool requireAdminApprovalForExtension;
  final int defaultOvernightHours;
  final DateTime? updatedAt;
  final String updatedBy;

  factory EquipmentPolicy.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
    String societyId,
  ) {
    final data = doc.data() ?? {};
    return EquipmentPolicy(
      id: doc.id,
      societyId: data['societyId'] as String? ?? societyId,
      requireAdminApprovalForRetirement:
          data['requireAdminApprovalForRetirement'] as bool? ?? false,
      allowOvernightMultiDayExtension:
          data['allowOvernightMultiDayExtension'] as bool? ?? true,
      requireAdminApprovalForExtension:
          data['requireAdminApprovalForExtension'] as bool? ?? false,
      defaultOvernightHours:
          (data['defaultOvernightHours'] as num?)?.toInt() ?? 18,
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
      updatedBy: data['updatedBy'] as String? ?? '',
    );
  }
}

/// Security shift handover snapshot under
/// `societies/{societyId}/equipmentShiftHandovers/{handoverId}`.
class EquipmentShiftHandover {
  const EquipmentShiftHandover({
    required this.id,
    required this.societyId,
    required this.outgoingGuardId,
    required this.outgoingGuardName,
    this.incomingGuardId,
    this.incomingGuardName,
    this.availableItemIds = const [],
    this.outstandingItemIds = const [],
    this.maintenanceItemIds = const [],
    this.notes = '',
    this.createdAt,
  });

  final String id;
  final String societyId;
  final String outgoingGuardId;
  final String outgoingGuardName;
  final String? incomingGuardId;
  final String? incomingGuardName;
  final List<String> availableItemIds;
  final List<String> outstandingItemIds;
  final List<String> maintenanceItemIds;
  final String notes;
  final DateTime? createdAt;

  factory EquipmentShiftHandover.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
    String societyId,
  ) {
    final data = doc.data() ?? {};
    return EquipmentShiftHandover(
      id: doc.id,
      societyId: data['societyId'] as String? ?? societyId,
      outgoingGuardId: data['outgoingGuardId'] as String? ?? '',
      outgoingGuardName: data['outgoingGuardName'] as String? ?? '',
      incomingGuardId: data['incomingGuardId'] as String?,
      incomingGuardName: data['incomingGuardName'] as String?,
      availableItemIds:
          List<String>.from(data['availableItemIds'] as List? ?? const []),
      outstandingItemIds:
          List<String>.from(data['outstandingItemIds'] as List? ?? const []),
      maintenanceItemIds:
          List<String>.from(data['maintenanceItemIds'] as List? ?? const []),
      notes: data['notes'] as String? ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
