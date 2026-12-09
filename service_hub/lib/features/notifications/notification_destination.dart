import 'data/notification_models.dart';

/// Where tapping a notification should take the user.
enum NotificationDestination {
  /// The booking it is about. The notification's `relatedEntityId` is its id.
  appointment,

  /// The exchange section — not one request inside it. See [destinationFor].
  exchange,

  /// Nothing to open: tapping only marks it read.
  none,
}

/// The destination for [notification], decided by its type and whether it
/// carries an id at all.
///
/// Exchange notifications land on the section rather than on one item, on
/// purpose. The backend sends `exchange_match_found` with a REQUEST id to one
/// side of the match and a MATCH id to the other (exchange_service.py), while
/// the three proposal types carry a PROPOSAL id — which is a different entity
/// again from the request that the detail screen takes. One field, three
/// meanings, with nothing in the notification to tell them apart: resolving it
/// to a single screen would be guesswork, and guessing wrong opens someone
/// else's request. The section is always right.
///
/// `new_review` exists on the backend but nothing sends it today, so it has no
/// mapping; it belongs with the reviewed service if that ever changes.
NotificationDestination destinationFor(AppNotification notification) {
  final type = notification.type;

  if (type.startsWith('appointment_')) {
    // No id means there is no booking to fetch, only text to read.
    return notification.relatedEntityId == null
        ? NotificationDestination.none
        : NotificationDestination.appointment;
  }

  if (type.startsWith('exchange_') || type == 'barter_match') {
    return NotificationDestination.exchange;
  }

  return NotificationDestination.none;
}
