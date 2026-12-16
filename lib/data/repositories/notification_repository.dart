import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:societyplay/core/constants/app_constants.dart';
import 'package:societyplay/data/models/app_notification.dart';

class NotificationRepository {
  NotificationRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _notificationsRef(String userId) =>
      _firestore
          .collection(AppConstants.usersCollection)
          .doc(userId)
          .collection('notifications');

  Stream<List<AppNotification>> watchNotifications(String userId) {
    return _notificationsRef(userId)
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map(
          (snap) => snap.docs.map(AppNotification.fromFirestore).toList(),
        );
  }

  Future<void> markAsRead({
    required String userId,
    required String notificationId,
  }) async {
    await _notificationsRef(userId).doc(notificationId).update({
      'isRead': true,
      'readAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> markAllAsRead({
    required String userId,
    required List<AppNotification> notifications,
  }) async {
    final unread = notifications.where((n) => !n.isRead).toList();
    if (unread.isEmpty) return;

    final batch = _firestore.batch();
    final now = FieldValue.serverTimestamp();
    for (final n in unread) {
      batch.update(_notificationsRef(userId).doc(n.notificationId), {
        'isRead': true,
        'readAt': now,
      });
    }
    await batch.commit();
  }

  Future<void> deleteNotification({
    required String userId,
    required String notificationId,
  }) async {
    await _notificationsRef(userId).doc(notificationId).delete();
  }

  Future<void> saveNotification({
    required String userId,
    required String title,
    required String body,
    required String type,
    String? notificationId,
    Map<String, dynamic> data = const {},
  }) async {
    final docRef = notificationId != null
        ? _notificationsRef(userId).doc(notificationId)
        : _notificationsRef(userId).doc();
    final route = AppNotification.resolveRouteFromData({'type': type, ...data});
    await docRef.set({
      'notificationId': docRef.id,
      'title': title,
      'body': body,
      'type': type,
      'route': route,
      'data': data,
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
      'readAt': null,
    }, SetOptions(merge: true));
  }
}
