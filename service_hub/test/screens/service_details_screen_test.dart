import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:service_hub/features/reviews/data/review_service.dart';
import 'package:service_hub/features/service/data/catalog_service.dart';
import 'package:service_hub/features/service/data/portfolio_service.dart';
import 'package:service_hub/features/service/service_details_screen.dart';
import 'package:service_hub/shared/widgets/full_screen_image_viewer.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fixtures.dart';
import '../helpers/screen_helpers.dart';

Map<String, dynamic> _detail({
  bool remote = false,
  Map<String, dynamic>? category,
  String? label,
}) =>
    {
      'id': 100,
      'title': 'Fix pipes',
      'description': 'I fix all kinds of pipes',
      'price': '25.50',
      'price_unit': 'hour',
      'status': 'active',
      'is_remote': remote,
      'category': category ?? categoryJson(),
      'provider': withoutAvatar(providerJson()),
      'custom_category_label': label,
    };

Map<String, dynamic> _review(int id, int rating, String? comment, String name) => {
      'id': id,
      'rating': rating,
      'comment': comment,
      'reviewer': withoutAvatar(providerJson(id: 50 + id, name: name)),
    };

/// One "previous work" photo of this service.
Map<String, dynamic> _photo(int id) => {
      'id': id,
      'image_url': '/uploads/work$id.jpg',
      'caption': null,
      'display_order': id,
    };

RoutedBackend _backend({
  Map<String, dynamic>? detail,
  List<Map<String, dynamic>> reviews = const [],
  Map<String, dynamic> summary = const {'average_rating': 0, 'review_count': 0},
  List<Map<String, dynamic>> photos = const [],
  Map<String, Reply> extra = const {},
}) =>
    RoutedBackend({
      'GET /services/100': Reply(detail ?? _detail()),
      'GET /services/100/reviews': Reply(reviews),
      'GET /services/100/reviews/summary': Reply(summary),
      'GET /services/100/portfolio': Reply(photos),
      ...extra,
    });

Widget _app(RoutedBackend backend, {bool forModeration = false}) {
  final api = apiFor(backend);
  return MaterialApp(
    home: ServiceDetailsScreen(
      serviceId: 100,
      catalogService: CatalogService(apiClient: api),
      reviewService: ReviewService(apiClient: api),
      portfolioService: PortfolioService(apiClient: api),
      bookingBuilder: (s) => Scaffold(body: Text('BOOKING ${s.id} ${s.title}')),
      providerBuilder: (id) => Scaffold(body: Text('PROVIDER $id')),
      forModeration: forModeration,
    ),
  );
}

Future<void> _open(WidgetTester tester, RoutedBackend backend) async {
  useTallScreen(tester);
  await tester.pumpWidget(_app(backend));
  await tester.pumpAndSettle();
}

Finder _inDialog(Finder matching) =>
    find.descendant(of: find.byType(AlertDialog), matching: matching);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({'access_token': 'acc'}));

  group('the admin\'s moderation view', () {
    testWidgets('hides «احجز موعداً» and «أضف تقييماً», keeps the rest',
        (tester) async {
      useTallScreen(tester);
      await tester.pumpWidget(_app(
        _backend(reviews: [_review(1, 5, 'ممتاز', 'Lina')]),
        forModeration: true,
      ));
      await tester.pumpAndSettle();

      expect(find.text('احجز موعداً'), findsNothing);
      expect(find.text('أضف تقييماً'), findsNothing);
      expect(find.byIcon(Icons.rate_review_outlined), findsNothing);

      // The listing is still fully readable, reviews included.
      expect(find.text('التقييمات'), findsOneWidget);
      expect(find.text('ممتاز'), findsOneWidget);
      expect(find.text('25.50 \$ (بالساعة)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a customer still gets both actions', (tester) async {
      await _open(tester, _backend());

      expect(find.text('احجز موعداً'), findsOneWidget);
      expect(find.text('أضف تقييماً'), findsOneWidget);
    });
  });

  group('service info', () {
    testWidgets('shows a spinner, then the service', (tester) async {
      useTallScreen(tester);
      await tester.pumpWidget(_app(_backend()));
      expect(find.byType(CircularProgressIndicator), findsWidgets);

      await tester.pumpAndSettle();

      expect(find.text('Fix pipes'), findsOneWidget);
      expect(find.text('بواسطة Ahmad Ali'), findsOneWidget);
      expect(find.text('سباكة'), findsOneWidget);
      expect(find.text('Damascus'), findsOneWidget);
      expect(find.text('I fix all kinds of pipes'), findsOneWidget);
      expect(find.text('25.50 \$ (بالساعة)'), findsOneWidget); // internal unit 'hour'
      expect(find.textContaining('hour'), findsNothing);
    });

    testWidgets('a missing service shows the server message', (tester) async {
      await _open(
        tester,
        _backend(extra: {
          'GET /services/100': const Reply({'detail': 'Service not found'}, status: 404),
        }),
      );
      expect(find.text('Service not found'), findsOneWidget);
      expect(find.text('احجز موعداً'), findsNothing);
    });

    testWidgets('remote services get a "عن بُعد" badge, others do not', (tester) async {
      await _open(tester, _backend(detail: _detail(remote: true)));
      expect(find.text('عن بُعد'), findsOneWidget);
    });

    testWidgets('no badge for on-site services', (tester) async {
      await _open(tester, _backend());
      expect(find.text('عن بُعد'), findsNothing);
    });

    testWidgets('"أخرى" services show the provider\'s own category label',
        (tester) async {
      await _open(
        tester,
        _backend(
          detail: _detail(
            category: categoryJson(id: 9, name: 'أخرى', isOther: true),
            label: 'Gardener',
          ),
        ),
      );
      expect(find.text('Gardener'), findsOneWidget);
      expect(find.text('أخرى'), findsNothing);
    });
  });

  group('navigation', () {
    testWidgets('Book Appointment opens the booking screen for this service',
        (tester) async {
      await _open(tester, _backend());

      await tester.tap(find.text('احجز موعداً'));
      await tester.pumpAndSettle();

      expect(find.text('BOOKING 100 Fix pipes'), findsOneWidget);
    });

    testWidgets('tapping the provider opens their profile', (tester) async {
      await _open(tester, _backend());

      await tester.tap(find.text('بواسطة Ahmad Ali'));
      await tester.pumpAndSettle();

      expect(find.text('PROVIDER 10'), findsOneWidget);
    });
  });

  group('reviews list', () {
    testWidgets('empty state', (tester) async {
      await _open(tester, _backend());
      expect(find.text('لا توجد تقييمات بعد.'), findsOneWidget);
    });

    testWidgets('shows each review with its comment and author', (tester) async {
      await _open(
        tester,
        _backend(
          reviews: [
            _review(1, 4, 'Great work', 'Sara Hassan'),
            _review(2, 2, null, 'Omar Khaled'),
          ],
        ),
      );

      expect(find.text('Great work'), findsOneWidget);
      expect(find.text('Sara Hassan'), findsOneWidget);
      expect(find.text('Omar Khaled'), findsOneWidget);
      expect(find.text('لا توجد تقييمات بعد.'), findsNothing);
    });

    testWidgets('shows the average rating when there are reviews', (tester) async {
      await _open(
        tester,
        _backend(
          reviews: [_review(1, 5, 'Top', 'Sara Hassan')],
          summary: const {'average_rating': 4.5, 'review_count': 2},
        ),
      );
      expect(find.text('4.5 (2 تقييم)'), findsOneWidget);
    });

    testWidgets('hides the rating line when there are no reviews', (tester) async {
      await _open(tester, _backend());
      expect(find.textContaining('تقييم)'), findsNothing);
    });

    testWidgets('a failed reviews request shows its error without hiding the service',
        (tester) async {
      await _open(
        tester,
        _backend(extra: {
          'GET /services/100/reviews': const Reply({'detail': 'reviews down'}, status: 500),
        }),
      );
      expect(find.text('reviews down'), findsOneWidget);
      expect(find.text('Fix pipes'), findsOneWidget);
    });
  });

  group('leaving a review', () {
    Future<void> openDialog(WidgetTester tester) async {
      await tester.tap(find.text('أضف تقييماً'));
      await tester.pumpAndSettle();
    }

    testWidgets('submits the chosen stars and trimmed comment, then reloads',
        (tester) async {
      final backend = _backend(extra: {
        'POST /services/100/reviews': Reply(_review(7, 3, 'Nice', 'Me'), status: 201),
      });
      await _open(tester, backend);
      await openDialog(tester);

      await tester.tap(_inDialog(find.byType(IconButton)).at(2)); // 3 stars
      await tester.enterText(_inDialog(find.byType(TextField)), '  Nice  ');
      await tester.tap(find.widgetWithText(ElevatedButton, 'إرسال'));
      await pumpFrames(tester);

      expect(backend.lastBodyOf('POST /services/100/reviews'), {'rating': 3, 'comment': 'Nice'});
      expect(find.text('شكراً على تقييمك!'), findsOneWidget);
      expect(backend.callsTo('GET /services/100/reviews'), 2);
    });

    testWidgets('defaults to 5 stars and omits an empty comment', (tester) async {
      final backend = _backend(extra: {
        'POST /services/100/reviews': Reply(_review(7, 5, null, 'Me'), status: 201),
      });
      await _open(tester, backend);
      await openDialog(tester);

      await tester.tap(find.widgetWithText(ElevatedButton, 'إرسال'));
      await pumpFrames(tester);

      expect(backend.lastBodyOf('POST /services/100/reviews'), {'rating': 5});
    });

    testWidgets('cancel sends nothing', (tester) async {
      final backend = _backend();
      await _open(tester, backend);
      await openDialog(tester);

      await tester.tap(find.widgetWithText(TextButton, 'إلغاء'));
      await tester.pumpAndSettle();

      expect(backend.callsTo('POST /services/100/reviews'), 0);
      expect(find.byType(AlertDialog), findsNothing);
    });

    group('the comment controller lives and dies with the dialog', () {
      TextEditingController commentController(WidgetTester tester) =>
          tester.widget<TextField>(_inDialog(find.byType(TextField))).controller!;

      /// A disposed controller refuses new listeners (in debug builds).
      void expectDisposed(TextEditingController controller) =>
          expect(() => controller.addListener(() {}), throwsFlutterError);

      for (final (how, close) in <(String, Future<void> Function(WidgetTester))>[
        ('cancelled', (t) => t.tap(find.widgetWithText(TextButton, 'إلغاء'))),
        ('submitted', (t) => t.tap(find.widgetWithText(ElevatedButton, 'إرسال'))),
        ('dismissed by tapping outside', (t) => t.tapAt(const Offset(5, 5))),
      ]) {
        testWidgets('disposed once the dialog is $how', (tester) async {
          final backend = _backend(extra: {
            'POST /services/100/reviews': Reply(_review(7, 5, 'Good', 'Me'), status: 201),
          });
          await _open(tester, backend);
          await openDialog(tester);
          await tester.enterText(_inDialog(find.byType(TextField)), 'Good');
          final controller = commentController(tester);

          await close(tester);
          // Still closing: the field is on screen and its controller in use.
          await tester.pump(const Duration(milliseconds: 30));
          expect(find.byType(AlertDialog), findsOneWidget);
          expect(controller.text, 'Good');
          expect(tester.takeException(), isNull);

          await pumpFrames(tester, frames: 12);
          expect(find.byType(AlertDialog), findsNothing);
          expectDisposed(controller);
          expect(tester.takeException(), isNull); // never used after disposal
        });
      }

      testWidgets('tapping outside the dialog sends nothing', (tester) async {
        final backend = _backend();
        await _open(tester, backend);
        await openDialog(tester);
        await tester.enterText(_inDialog(find.byType(TextField)), 'Never sent');

        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsNothing);
        expect(backend.callsTo('POST /services/100/reviews'), 0);
      });

      testWidgets('every opening starts fresh: 5 stars and an empty comment', (tester) async {
        final backend = _backend(extra: {
          'POST /services/100/reviews': Reply(_review(7, 5, null, 'Me'), status: 201),
        });
        await _open(tester, backend);

        await openDialog(tester);
        await tester.tap(_inDialog(find.byType(IconButton)).at(0)); // 1 star
        await tester.enterText(_inDialog(find.byType(TextField)), 'Abandoned');
        final first = commentController(tester);
        await tester.tap(find.widgetWithText(TextButton, 'إلغاء'));
        await tester.pumpAndSettle();

        await openDialog(tester);
        expect(commentController(tester), isNot(same(first)));
        expect(commentController(tester).text, isEmpty);
        expect(_inDialog(find.byIcon(Icons.star)), findsNWidgets(5));

        await tester.tap(find.widgetWithText(ElevatedButton, 'إرسال'));
        await pumpFrames(tester);
        expect(backend.lastBodyOf('POST /services/100/reviews'), {'rating': 5});
      });

      testWidgets('the chosen stars are highlighted while the dialog is open', (tester) async {
        await _open(tester, _backend());
        await openDialog(tester);

        await tester.tap(_inDialog(find.byType(IconButton)).at(1)); // 2 stars
        await tester.pump();

        expect(_inDialog(find.byIcon(Icons.star)), findsNWidgets(2));
        expect(_inDialog(find.byIcon(Icons.star_border)), findsNWidgets(3));
      });
    });

    testWidgets('shows the backend reason when reviewing is not allowed',
        (tester) async {
      final backend = _backend(extra: {
        'POST /services/100/reviews': const Reply(
          {'detail': 'You can only review services you have booked'},
          status: 403,
        ),
      });
      await _open(tester, backend);
      await openDialog(tester);

      await tester.tap(find.widgetWithText(ElevatedButton, 'إرسال'));
      await pumpFrames(tester);

      expect(find.text('You can only review services you have booked'), findsOneWidget);
      expect(backend.callsTo('GET /services/100/reviews'), 1); // no reload on failure
    });
  });

  // The gallery used to live on the provider's profile, pooled across all of
  // their services. The photos are stored per service, so this is where they
  // say something: these are this service's previous work.
  group('previous work', () {
    testWidgets('shows this service\'s photos in a grid', (tester) async {
      await _open(tester, _backend(photos: [_photo(1), _photo(2), _photo(3)]));

      expect(find.text('أعمال سابقة'), findsOneWidget);
      expect(find.byType(GridView), findsOneWidget);
      expect(find.byType(Image), findsNWidgets(3));
    });

    testWidgets('sits under the reviews, not above them', (tester) async {
      await _open(tester, _backend(
        photos: [_photo(1)],
        reviews: [_review(1, 5, 'ممتاز', 'Lina')],
      ));

      expect(
        tester.getTopLeft(find.text('أعمال سابقة')).dy,
        greaterThan(tester.getTopLeft(find.text('التقييمات')).dy),
      );
    });

    testWidgets('asks only for this service\'s gallery', (tester) async {
      final backend = _backend(photos: [_photo(1)]);
      await _open(tester, backend);

      expect(backend.callsTo('GET /services/100/portfolio'), 1);
    });

    testWidgets('the whole section is gone when there are no photos',
        (tester) async {
      await _open(tester, _backend());

      expect(find.text('أعمال سابقة'), findsNothing);
      expect(find.byType(GridView), findsNothing);
      // The rest of the screen is untouched by its absence.
      expect(find.text('التقييمات'), findsOneWidget);
      expect(find.text('احجز موعداً'), findsOneWidget);
    });

    testWidgets('a failed gallery is silent, not an error box', (tester) async {
      await _open(tester, _backend(extra: {
        'GET /services/100/portfolio':
            const Reply({'detail': 'boom'}, status: 500),
      }));

      expect(find.text('أعمال سابقة'), findsNothing);
      expect(find.text('boom'), findsNothing);
      expect(find.text('التقييمات'), findsOneWidget);
    });

    testWidgets('tapping a photo opens it full screen', (tester) async {
      await _open(tester, _backend(photos: [_photo(1)]));

      await tester.tap(find.byType(Image).last);
      await tester.pumpAndSettle();

      expect(find.byType(FullScreenImageViewer), findsOneWidget);
    });

    testWidgets('the admin moderation view sees it too', (tester) async {
      useTallScreen(tester);
      await tester.pumpWidget(
          _app(_backend(photos: [_photo(1)]), forModeration: true));
      await tester.pumpAndSettle();

      expect(find.text('أعمال سابقة'), findsOneWidget);
    });
  });
}
