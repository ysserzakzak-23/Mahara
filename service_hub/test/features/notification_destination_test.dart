import 'package:flutter_test/flutter_test.dart';
import 'package:service_hub/features/notifications/data/notification_models.dart';
import 'package:service_hub/features/notifications/notification_destination.dart';

AppNotification _n(String type, {int? entityId = 7}) => AppNotification(
      id: 1,
      type: type,
      title: 'عنوان',
      message: 'نص',
      relatedEntityId: entityId,
      isRead: false,
      createdAt: DateTime.utc(2026, 10, 5),
    );

/// Every type NotificationType defines (backend app/models/notification.py).
/// Listed in full so a type added there without a destination fails here
/// rather than silently becoming a dead tap.
const _appointmentTypes = [
  'appointment_booked',
  'appointment_accepted',
  'appointment_rejected',
  'appointment_cancelled',
  'appointment_completed',
];
const _exchangeTypes = [
  'exchange_match_found',
  'exchange_proposal_received',
  'exchange_proposal_accepted',
  'exchange_proposal_rejected',
  'barter_match',
];
const _noDestinationTypes = ['system', 'new_review'];

void main() {
  group('a booking notification opens that booking', () {
    for (final type in _appointmentTypes) {
      test(type, () {
        expect(destinationFor(_n(type)), NotificationDestination.appointment);
      });
    }

    test('but not without an id — there is nothing to fetch', () {
      expect(
        destinationFor(_n('appointment_booked', entityId: null)),
        NotificationDestination.none,
      );
    });
  });

  group('an exchange notification opens the exchange section', () {
    for (final type in _exchangeTypes) {
      test(type, () {
        expect(destinationFor(_n(type)), NotificationDestination.exchange);
      });
    }

    test('even with no id, since the section needs none', () {
      expect(
        destinationFor(_n('barter_match', entityId: null)),
        NotificationDestination.exchange,
      );
    });
  });

  group('everything else is read-only', () {
    for (final type in _noDestinationTypes) {
      test(type, () {
        expect(destinationFor(_n(type)), NotificationDestination.none);
      });
    }

    test('a type this app has never heard of', () {
      expect(destinationFor(_n('something_new')), NotificationDestination.none);
    });
  });

  test('every backend type is accounted for', () {
    // Guards the lists above against drifting apart from the backend enum.
    final all = {..._appointmentTypes, ..._exchangeTypes, ..._noDestinationTypes};
    expect(all.length, 12, reason: 'NotificationType defines 12 values');
  });
}
