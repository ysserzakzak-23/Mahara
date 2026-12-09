import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:service_hub/features/booking/data/appointment_models.dart';
import 'package:service_hub/features/booking/data/appointment_service.dart';
import 'package:service_hub/features/notifications/data/notification_service.dart';
import 'package:service_hub/features/notifications/notifications_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fixtures.dart';
import '../helpers/screen_helpers.dart';

Map<String, dynamic> _n(
  int id, {
  String type = 'appointment_booked',
  String title = 'Title',
  String message = 'Message',
  bool read = false,
  int? entityId,
}) =>
    {
      'id': id,
      'type': type,
      'title': title,
      'message': message,
      'is_read': read,
      'related_entity_id': entityId,
      'created_at': '2026-10-05T10:00:00Z',
    };

Widget _app(
  RoutedBackend backend, {
  Widget Function(Appointment appointment, bool asProvider)? appointmentBuilder,
  Widget Function()? exchangeBuilder,
}) =>
    MaterialApp(
      home: NotificationsScreen(
        service: NotificationService(apiClient: apiFor(backend)),
        appointmentService: AppointmentService(apiClient: apiFor(backend)),
        appointmentBuilder: appointmentBuilder,
        exchangeBuilder: exchangeBuilder,
      ),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({'access_token': 'acc'}));

  testWidgets('shows a spinner, then the notifications', (tester) async {
    final backend = RoutedBackend({
      'GET /notifications': Reply([_n(1, title: 'New booking', message: 'Ahmad booked you')]),
    });
    await tester.pumpWidget(_app(backend));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('New booking'), findsOneWidget);
    expect(find.text('Ahmad booked you'), findsOneWidget);
  });

  testWidgets('asks the backend for the full list (not only unread)', (tester) async {
    final backend = RoutedBackend({'GET /notifications': const Reply([])});
    await tester.pumpWidget(_app(backend));
    await tester.pumpAndSettle();

    expect(backend.requests.first.url.queryParameters['unread_only'], 'false');
  });

  testWidgets('empty state', (tester) async {
    await tester.pumpWidget(_app(RoutedBackend({'GET /notifications': const Reply([])})));
    await tester.pumpAndSettle();

    expect(find.text('لا توجد إشعارات بعد.'), findsOneWidget);
  });

  testWidgets('shows the error when loading fails', (tester) async {
    final backend = RoutedBackend({
      'GET /notifications': const Reply({'detail': 'Invalid or expired token'}, status: 401),
    });
    await tester.pumpWidget(_app(backend));
    await tester.pumpAndSettle();

    expect(find.text('Invalid or expired token'), findsOneWidget);
  });

  testWidgets('unread items are bold, read items are normal', (tester) async {
    final backend = RoutedBackend({
      'GET /notifications': Reply([
        _n(1, title: 'Unread one'),
        _n(2, title: 'Read one', read: true),
      ]),
    });
    await tester.pumpWidget(_app(backend));
    await tester.pumpAndSettle();

    expect(tester.widget<Text>(find.text('Unread one')).style?.fontWeight, FontWeight.bold);
    expect(tester.widget<Text>(find.text('Read one')).style?.fontWeight, FontWeight.normal);
  });

  testWidgets('each type gets its own icon', (tester) async {
    final backend = RoutedBackend({
      'GET /notifications': Reply([
        _n(1, type: 'appointment_accepted', title: 'a'),
        _n(2, type: 'exchange_match_found', title: 'b'),
        _n(3, type: 'barter_match', title: 'c'),
        _n(4, type: 'new_review', title: 'd'),
        _n(5, type: 'system', title: 'e'),
      ]),
    });
    await tester.pumpWidget(_app(backend));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.event_note), findsOneWidget);
    expect(find.byIcon(Icons.swap_horiz), findsOneWidget);
    expect(find.byIcon(Icons.handshake_outlined), findsOneWidget);
    expect(find.byIcon(Icons.star_border), findsOneWidget);
    expect(find.byIcon(Icons.notifications_none), findsOneWidget);
  });

  testWidgets('tapping an unread notification marks it read and reloads',
      (tester) async {
    final backend = RoutedBackend({
      'GET /notifications': Reply([_n(7, title: 'Unread one')]),
      'POST /notifications/7/read': const Reply(null, status: 204),
    });
    await tester.pumpWidget(_app(backend));
    await tester.pumpAndSettle();

    backend.routes['GET /notifications'] = Reply([_n(7, title: 'Unread one', read: true)]);
    await tester.tap(find.text('Unread one'));
    await tester.pumpAndSettle();

    expect(backend.callsTo('POST /notifications/7/read'), 1);
    expect(backend.callsTo('GET /notifications'), 2);
    expect(tester.widget<Text>(find.text('Unread one')).style?.fontWeight, FontWeight.normal);
  });

  testWidgets('tapping an already-read notification does nothing', (tester) async {
    final backend = RoutedBackend({
      'GET /notifications': Reply([_n(7, title: 'Old one', read: true)]),
    });
    await tester.pumpWidget(_app(backend));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Old one'));
    await tester.pumpAndSettle();

    expect(backend.callsTo('POST /notifications/7/read'), 0);
    expect(backend.callsTo('GET /notifications'), 1);
  });

  testWidgets('"تحديد الكل كمقروء" calls the backend and reloads', (tester) async {
    final backend = RoutedBackend({
      'GET /notifications': Reply([_n(1), _n(2)]),
      'POST /notifications/read-all': const Reply(null, status: 204),
    });
    await tester.pumpWidget(_app(backend));
    await tester.pumpAndSettle();

    await tester.tap(find.text('تحديد الكل كمقروء'));
    await tester.pumpAndSettle();

    expect(backend.callsTo('POST /notifications/read-all'), 1);
    expect(backend.callsTo('GET /notifications'), 2);
  });

  group('tapping a notification opens what it refers to', () {
    // appointmentJson puts the customer at id 1 and the provider at id 2.
    RoutedBackend backendFor(Map<String, dynamic> notification,
            {Reply? appointment}) =>
        RoutedBackend({
          'GET /notifications': Reply([notification]),
          'POST /notifications/1/read': const Reply(null, status: 204),
          'GET /appointments/5': appointment ?? Reply(appointmentJson(id: 5)),
        });

    Widget Function(Appointment, bool) stub() => (a, asProvider) =>
        Scaffold(body: Text('BOOKING ${a.id} provider=$asProvider'));

    testWidgets('ONE tap marks it read and opens the booking — not two',
        (tester) async {
      final backend = backendFor(
          _n(1, type: 'appointment_accepted', title: 'تم القبول', entityId: 5));
      await tester.pumpWidget(_app(backend, appointmentBuilder: stub()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('تم القبول'));
      await tester.pumpAndSettle();

      // Both happen on that single tap: read first, then the booking opens.
      expect(backend.callsTo('POST /notifications/1/read'), 1);
      expect(backend.callsTo('GET /appointments/5'), 1);
      expect(find.textContaining('BOOKING 5'), findsOneWidget);
    });

    testWidgets('opens it as the provider when the user is the provider',
        (tester) async {
      SharedPreferences.setMockInitialValues({'access_token': tokenFor(2)});
      await tester.pumpWidget(_app(backendFor(_n(1, title: 'حجز', entityId: 5)),
          appointmentBuilder: stub()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('حجز'));
      await tester.pumpAndSettle();

      expect(find.text('BOOKING 5 provider=true'), findsOneWidget);
    });

    testWidgets('and as the customer when they are the customer',
        (tester) async {
      SharedPreferences.setMockInitialValues({'access_token': tokenFor(1)});
      await tester.pumpWidget(_app(backendFor(_n(1, title: 'حجز', entityId: 5)),
          appointmentBuilder: stub()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('حجز'));
      await tester.pumpAndSettle();

      expect(find.text('BOOKING 5 provider=false'), findsOneWidget);
    });

    testWidgets('an exchange notification opens the exchange section',
        (tester) async {
      final backend = backendFor(_n(1,
          type: 'exchange_proposal_received', title: 'عرض جديد', entityId: 9));
      await tester.pumpWidget(_app(backend,
          exchangeBuilder: () => const Scaffold(body: Text('EXCHANGE'))));
      await tester.pumpAndSettle();

      await tester.tap(find.text('عرض جديد'));
      await tester.pumpAndSettle();

      expect(find.text('EXCHANGE'), findsOneWidget);
      // The id means a different entity per exchange type, so it is never used.
      expect(backend.callsTo('GET /appointments/5'), 0);
    });

    testWidgets('a system notification opens nothing, only marks it read',
        (tester) async {
      final backend =
          backendFor(_n(1, type: 'system', title: 'إعلان', entityId: 5));
      await tester.pumpWidget(_app(backend,
          appointmentBuilder: stub(),
          exchangeBuilder: () => const Scaffold(body: Text('EXCHANGE'))));
      await tester.pumpAndSettle();

      await tester.tap(find.text('إعلان'));
      await tester.pumpAndSettle();

      expect(find.text('EXCHANGE'), findsNothing);
      expect(find.textContaining('BOOKING'), findsNothing);
      expect(backend.callsTo('POST /notifications/1/read'), 1);
    });

    testWidgets('a booking notification with no id opens nothing',
        (tester) async {
      final backend = backendFor(_n(1, title: 'بلا رقم'));
      await tester.pumpWidget(_app(backend, appointmentBuilder: stub()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('بلا رقم'));
      await tester.pumpAndSettle();

      expect(backend.callsTo('GET /appointments/5'), 0);
      expect(find.textContaining('BOOKING'), findsNothing);
    });

    testWidgets('a booking that is gone says so instead of opening a blank screen',
        (tester) async {
      final backend = backendFor(
        _n(1, title: 'موعد قديم', entityId: 5),
        appointment: const Reply({'detail': 'الموعد غير موجود'}, status: 404),
      );
      await tester.pumpWidget(_app(backend, appointmentBuilder: stub()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('موعد قديم'));
      await tester.pumpAndSettle();

      expect(find.text('الموعد غير موجود'), findsOneWidget);
      expect(find.textContaining('BOOKING'), findsNothing);
      expect(find.text('موعد قديم'), findsOneWidget); // still listed
    });

    testWidgets('the tapped row shows a spinner while the booking is fetched',
        (tester) async {
      // Already read, so the gate below holds the booking fetch rather than
      // the mark-read call that would otherwise come first.
      final backend = backendFor(_n(1, title: 'حجز', entityId: 5, read: true));
      await tester.pumpWidget(_app(backend, appointmentBuilder: stub()));
      await tester.pumpAndSettle();

      backend.gate = Completer<void>();
      await tester.tap(find.text('حجز'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      backend.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('a second tap while fetching does not open it twice',
        (tester) async {
      final backend = backendFor(_n(1, title: 'حجز', entityId: 5, read: true));
      await tester.pumpWidget(_app(backend, appointmentBuilder: stub()));
      await tester.pumpAndSettle();

      backend.gate = Completer<void>();
      await tester.tap(find.text('حجز'));
      await tester.pump();
      await tester.tap(find.text('حجز'));
      await tester.pump();

      backend.gate!.complete();
      await tester.pumpAndSettle();

      expect(backend.callsTo('GET /appointments/5'), 1);
    });
  });
}
