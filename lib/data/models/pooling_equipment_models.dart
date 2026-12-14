import 'package:cloud_firestore/cloud_firestore.dart';

class GroupPurchase {
  const GroupPurchase({
    required this.purchaseId,
    required this.communityId,
    required this.groupId,
    this.category = 'sports_gear',
    required this.title,
    this.description = '',
    required this.createdBy,
    required this.targetAmount,
    this.collectedAmount = 0,
    required this.contributionMode,
    this.deadline,
    required this.status,
    this.participants = const [],
    this.receiptUrls = const [],
    this.selectedQuotationId,
    this.selectedQuotationPrice,
    this.payeeUid,
    this.payeeName,
    this.payeePaymentDetails,
    this.createdAt,
  });

  final String purchaseId;
  final String communityId;
  final String groupId;
  final String category;
  final String title;
  final String description;
  final String createdBy;
  final double targetAmount;
  final double collectedAmount;
  final String contributionMode;
  final DateTime? deadline;
  final String status;
  final List<String> participants;
  final List<String> receiptUrls;
  final String? selectedQuotationId;
  final double? selectedQuotationPrice;
  final String? payeeUid;
  final String? payeeName;
  final String? payeePaymentDetails;
  final DateTime? createdAt;

  double get progress =>
      targetAmount > 0 ? (collectedAmount / targetAmount).clamp(0.0, 1.0) : 0.0;

  factory GroupPurchase.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
    String communityId,
  ) {
    final data = doc.data() ?? {};
    return GroupPurchase(
      purchaseId: doc.id,
      communityId: communityId,
      groupId: data['groupId'] as String? ?? '',
      category: data['category'] as String? ??
          ((data['groupId'] as String? ?? '').isNotEmpty
              ? data['groupId'] as String
              : 'sports_gear'),
      title: data['title'] as String? ?? '',
      description: data['description'] as String? ?? '',
      createdBy: data['createdBy'] as String? ?? '',
      targetAmount: (data['targetAmount'] as num?)?.toDouble() ?? 0,
      collectedAmount: (data['collectedAmount'] as num?)?.toDouble() ?? 0,
      contributionMode: data['contributionMode'] as String? ?? 'equalSplit',
      deadline: (data['deadline'] as Timestamp?)?.toDate(),
      status: data['status'] as String? ?? 'open',
      participants: List<String>.from(data['participants'] as List? ?? const []),
      receiptUrls: List<String>.from(data['receiptUrls'] as List? ?? const []),
      selectedQuotationId: data['selectedQuotationId'] as String?,
      selectedQuotationPrice:
          (data['selectedQuotationPrice'] as num?)?.toDouble(),
      payeeUid: data['payeeUid'] as String?,
      payeeName: data['payeeName'] as String?,
      payeePaymentDetails: data['payeePaymentDetails'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

class PoolParticipant {
  const PoolParticipant({
    required this.userId,
    required this.displayName,
    this.username = '',
    this.quantity = 1,
    required this.participationStatus,
    this.notes = '',
    this.pledgedAmount = 0,
    this.joinedAt,
  });

  final String userId;
  final String displayName;
  final String username;
  final int quantity;
  final String participationStatus; // 'interested' | 'maybe' | 'confirmed' | 'withdrawn'
  final String notes;
  final double pledgedAmount;
  final DateTime? joinedAt;

  bool get isActive => participationStatus != 'withdrawn';
  bool get isInterested => participationStatus == 'interested';
  bool get isMaybe => participationStatus == 'maybe';
  bool get isConfirmed => participationStatus == 'confirmed';

  factory PoolParticipant.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};
    return PoolParticipant(
      userId: doc.id,
      displayName: data['displayName'] as String? ?? '',
      username: data['username'] as String? ?? '',
      quantity: (data['quantity'] as num?)?.toInt() ?? 1,
      participationStatus:
          data['participationStatus'] as String? ?? 'interested',
      notes: data['notes'] as String? ?? '',
      pledgedAmount: (data['pledgedAmount'] as num?)?.toDouble() ?? 0,
      joinedAt: (data['joinedAt'] as Timestamp?)?.toDate(),
    );
  }
}

class VendorQuotation {
  const VendorQuotation({
    required this.quotationId,
    required this.providerName,
    required this.pricePerUnit,
    required this.totalEstimate,
    this.notes = '',
    this.isSelected = false,
    required this.createdBy,
    this.createdAt,
  });

  final String quotationId;
  final String providerName;
  final double pricePerUnit;
  final double totalEstimate;
  final String notes;
  final bool isSelected;
  final String createdBy;
  final DateTime? createdAt;

  factory VendorQuotation.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};
    return VendorQuotation(
      quotationId: doc.id,
      providerName: data['providerName'] as String? ?? '',
      pricePerUnit: (data['pricePerUnit'] as num?)?.toDouble() ?? 0,
      totalEstimate: (data['totalEstimate'] as num?)?.toDouble() ?? 0,
      notes: data['notes'] as String? ?? '',
      isSelected: data['isSelected'] as bool? ?? false,
      createdBy: data['createdBy'] as String? ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

class Contribution {
  const Contribution({
    required this.userId,
    required this.displayName,
    required this.expectedAmount,
    required this.paidAmount,
    required this.paymentStatus,
    this.paymentMethod = 'UPI/Cash',
    this.transactionReference,
    this.paidAt,
  });

  final String userId;
  final String displayName;
  final double expectedAmount;
  final double paidAmount;
  final String paymentStatus;
  final String paymentMethod;
  final String? transactionReference;
  final DateTime? paidAt;

  double get pendingAmount =>
      (expectedAmount - paidAmount).clamp(0.0, double.infinity);

  factory Contribution.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};
    return Contribution(
      userId: doc.id,
      displayName: data['displayName'] as String? ?? '',
      expectedAmount: (data['expectedAmount'] as num?)?.toDouble() ?? 0,
      paidAmount: (data['paidAmount'] as num?)?.toDouble() ?? 0,
      paymentStatus: data['paymentStatus'] as String? ?? 'pending',
      paymentMethod: data['paymentMethod'] as String? ?? 'UPI/Cash',
      transactionReference: data['transactionReference'] as String?,
      paidAt: (data['paidAt'] as Timestamp?)?.toDate(),
    );
  }
}

class EquipmentItem {
  const EquipmentItem({
    required this.equipmentId,
    required this.communityId,
    this.groupId = '',
    required this.name,
    required this.category,
    this.description = '',
    required this.quantity,
    required this.availableQuantity,
    required this.condition,
    required this.ownershipType,
    this.purchaseId,
    required this.createdBy,
    required this.status,
  });

  final String equipmentId;
  final String communityId;
  final String groupId;
  final String name;
  final String category;
  final String description;
  final int quantity;
  final int availableQuantity;
  final String condition;
  final String ownershipType;
  final String? purchaseId;
  final String createdBy;
  final String status;

  factory EquipmentItem.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
    String communityId,
  ) {
    final data = doc.data() ?? {};
    return EquipmentItem(
      equipmentId: doc.id,
      communityId: communityId,
      groupId: data['groupId'] as String? ?? '',
      name: data['name'] as String? ?? '',
      category: data['category'] as String? ?? 'Other',
      description: data['description'] as String? ?? '',
      quantity: (data['quantity'] as num?)?.toInt() ?? 1,
      availableQuantity: (data['availableQuantity'] as num?)?.toInt() ?? 1,
      condition: data['condition'] as String? ?? 'good',
      ownershipType: data['ownershipType'] as String? ?? 'society',
      purchaseId: data['purchaseId'] as String?,
      createdBy: data['createdBy'] as String? ?? '',
      status: data['status'] as String? ?? 'available',
    );
  }
}

class EquipmentTransaction {
  const EquipmentTransaction({
    required this.transactionId,
    required this.userId,
    required this.displayName,
    required this.transactionType,
    required this.quantity,
    required this.reservedFrom,
    required this.reservedUntil,
    this.returnedAt,
    this.notes = '',
    required this.status,
  });

  final String transactionId;
  final String userId;
  final String displayName;
  final String transactionType;
  final int quantity;
  final DateTime reservedFrom;
  final DateTime reservedUntil;
  final DateTime? returnedAt;
  final String notes;
  final String status;

  factory EquipmentTransaction.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};
    return EquipmentTransaction(
      transactionId: doc.id,
      userId: data['userId'] as String? ?? '',
      displayName: data['displayName'] as String? ?? '',
      transactionType: data['transactionType'] as String? ?? 'reserve',
      quantity: (data['quantity'] as num?)?.toInt() ?? 1,
      reservedFrom:
          (data['reservedFrom'] as Timestamp?)?.toDate() ?? DateTime.now(),
      reservedUntil:
          (data['reservedUntil'] as Timestamp?)?.toDate() ?? DateTime.now(),
      returnedAt: (data['returnedAt'] as Timestamp?)?.toDate(),
      notes: data['notes'] as String? ?? '',
      status: data['status'] as String? ?? 'active',
    );
  }
}
