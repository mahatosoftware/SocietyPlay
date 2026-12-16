import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents an in-app notification stored under `users/{uid}/notifications`.
class AppNotification {
  const AppNotification({
    required this.notificationId,
    required this.title,
    required this.body,
    required this.type,
    this.route = '/notifications',
    this.data = const {},
    this.isRead = false,
    this.createdAt,
    this.readAt,
  });

  final String notificationId;
  final String title;
  final String body;
  final String type;
  final String route;
  final Map<String, dynamic> data;
  final bool isRead;
  final DateTime? createdAt;
  final DateTime? readAt;

  /// Resolves an in-app GoRouter route from an FCM or Firestore notification
  /// payload.
  static String resolveRouteFromData(Map<String, dynamic> data) {
    final explicit = data['route'] as String?;
    if (explicit != null && explicit.startsWith('/')) {
      return explicit;
    }
    final type = (data['type'] as String? ?? '').toLowerCase();
    final equipmentId = data['equipmentId'] as String?;
    final matchId = data['matchId'] as String?;
    final purchaseId = data['purchaseId'] as String?;

    if (type.startsWith('equipment') &&
        equipmentId != null &&
        equipmentId.isNotEmpty) {
      return '/equipment/$equipmentId';
    }
    if (type == 'match' && matchId != null && matchId.isNotEmpty) {
      return '/games/$matchId';
    }
    if (type == 'purchase' && purchaseId != null && purchaseId.isNotEmpty) {
      return '/pooling/$purchaseId';
    }
    if (type == 'joinrequest') {
      return '/admin/requests';
    }
    if (type == 'joinrequestresult') {
      return '/communities';
    }
    return '/notifications';
  }

  factory AppNotification.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final raw = doc.data() ?? {};
    final payload = Map<String, dynamic>.from(raw['data'] as Map? ?? const {});
    final route = (raw['route'] as String?)?.isNotEmpty == true
        ? raw['route'] as String
        : resolveRouteFromData({'type': raw['type'], ...payload});

    return AppNotification(
      notificationId: doc.id,
      title: raw['title'] as String? ?? 'Notification',
      body: raw['body'] as String? ?? '',
      type: raw['type'] as String? ?? 'general',
      route: route,
      data: payload,
      isRead: raw['isRead'] as bool? ?? false,
      createdAt: (raw['createdAt'] as Timestamp?)?.toDate(),
      readAt: (raw['readAt'] as Timestamp?)?.toDate(),
    );
  }
}
