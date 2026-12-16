import 'package:flutter_test/flutter_test.dart';
import 'package:societyplay/data/models/app_notification.dart';

void main() {
  group('AppNotification.resolveRouteFromData', () {
    test('uses explicit route when valid', () {
      expect(
        AppNotification.resolveRouteFromData({'route': '/equipment/eq_1'}),
        '/equipment/eq_1',
      );
    });

    test('resolves equipment, match, purchase, and join request routes', () {
      expect(
        AppNotification.resolveRouteFromData({
          'type': 'equipmentOverdue',
          'equipmentId': 'eq_99',
        }),
        '/equipment/eq_99',
      );
      expect(
        AppNotification.resolveRouteFromData({
          'type': 'match',
          'matchId': 'ABC2345',
        }),
        '/games/ABC2345',
      );
      expect(
        AppNotification.resolveRouteFromData({
          'type': 'purchase',
          'purchaseId': 'PUR12345',
        }),
        '/pooling/PUR12345',
      );
      expect(
        AppNotification.resolveRouteFromData({'type': 'joinRequest'}),
        '/admin/requests',
      );
      expect(
        AppNotification.resolveRouteFromData({'type': 'joinRequestResult'}),
        '/communities',
      );
    });

    test('falls back to /notifications for unknown payloads', () {
      expect(
        AppNotification.resolveRouteFromData({'type': 'general'}),
        '/notifications',
      );
    });
  });
}
