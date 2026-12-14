import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/features/notifications/presentation/widgets/notification_tile.dart';

void main() {
  group('NotificationTile.localizeNotificationText', () {
    test('translates all backend expiration and leftover templates to VI', () {
      expect(
        NotificationTile.localizeNotificationText('Food expired', isVi: true),
        'Thực phẩm đã quá hạn',
      );
      expect(
        NotificationTile.localizeNotificationText(
          'Food expires today',
          isVi: true,
        ),
        'Thực phẩm hết hạn hôm nay',
      );
      expect(
        NotificationTile.localizeNotificationText(
          'Food expires soon',
          isVi: true,
        ),
        'Thực phẩm sắp hết hạn',
      );
      expect(
        NotificationTile.localizeNotificationText(
          'Use your leftovers',
          isVi: true,
        ),
        'Dùng nốt thức ăn thừa',
      );
      expect(
        NotificationTile.localizeNotificationText(
          'Thịt bò has expired.',
          isVi: true,
        ),
        'Thịt bò đã quá hạn sử dụng.',
      );
      expect(
        NotificationTile.localizeNotificationText(
          'Sữa tươi expires today.',
          isVi: true,
        ),
        'Sữa tươi sẽ hết hạn trong hôm nay.',
      );
      expect(
        NotificationTile.localizeNotificationText(
          'Cà chua expires in 2 day(s).',
          isVi: true,
        ),
        'Cà chua sẽ hết hạn sau 2 ngày.',
      );
      expect(
        NotificationTile.localizeNotificationText(
          'Use Canh gà within 1 day(s).',
          isVi: true,
        ),
        'Nên dùng Canh gà trong vòng 1 ngày tới.',
      );
    });

    test('preserves English text when locale is not Vietnamese', () {
      expect(
        NotificationTile.localizeNotificationText(
          'Thịt bò has expired.',
          isVi: false,
        ),
        'Thịt bò has expired.',
      );
    });
  });
}
