import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:service_hub/core/storage/token_store.dart';
import 'package:service_hub/core/theme/admin_theme.dart';
import 'package:service_hub/features/admin/admin_dashboard_screen.dart';
import 'package:service_hub/features/admin/data/admin_service.dart';
import 'package:service_hub/features/auth/data/auth_service.dart';
import 'package:service_hub/features/service/data/catalog_service.dart';
import 'package:service_hub/features/service/service_details_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fixtures.dart';
import '../helpers/screen_helpers.dart';

const _stats = {
  'total_users': 120,
  'total_providers': 30,
  'active_services': 55,
  'total_appointments': 400,
  'completed_appointments': 250,
  'total_reviews': 99,
  'average_platform_rating': 4.5,
};

Map<String, dynamic> _user(int id, {String role = 'user', bool active = true, bool provider = false, String? name}) => {
      'id': id,
      'email': 'user$id@example.com',
      'role': role,
      'is_provider': provider,
      'is_active': active,
      'profile': name == null ? null : {'full_name': name},
    };

Map<String, dynamic> _listing(int id, {String status = 'active', double? price = 25.5}) => {
      'id': id,
      'title': 'Listing $id',
      'price': price?.toString(),
      'status': status,
      'provider_id': 3,
      'category_id': 1,
    };

Map<String, dynamic> _category(int id, String name, {bool isOther = false}) => {
      'id': id,
      'name': name,
      'is_active': true,
      'is_other': isOther,
    };

RoutedBackend _backend({
  List<Map<String, dynamic>>? users,
  List<Map<String, dynamic>>? services,
  List<Map<String, dynamic>>? categories,
  Map<String, Reply> extra = const {},
}) =>
    RoutedBackend({
      'GET /admin/stats': const Reply(_stats),
      'GET /admin/users': Reply(users ?? [_user(5, name: 'Sara Hassan', provider: true)]),
      'GET /admin/services': Reply(services ?? [_listing(1)]),
      'GET /categories': Reply(categories ?? [_category(1, 'سباكة')]),
      ...extra,
    });

Future<TokenStore> _open(WidgetTester tester, RoutedBackend backend) async {
  useTallScreen(tester);
  final store = TokenStore();
  final api = apiFor(backend, tokenStore: store);
  await tester.pumpWidget(MaterialApp(
    home: AdminDashboardScreen(
      adminService: AdminService(apiClient: api),
      catalogService: CatalogService(apiClient: api),
      authService: AuthService(apiClient: api, tokenStore: store),
      loginBuilder: (_) => const Scaffold(body: Center(child: Text('LOGIN'))),
      userProfileBuilder: (id) => Scaffold(body: Center(child: Text('USER $id'))),
      serviceDetailsBuilder: (id) =>
          Scaffold(body: Center(child: Text('SERVICE $id'))),
    ),
  ));
  await tester.pumpAndSettle();
  return store;
}

Future<void> _tab(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(Tab, label));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    CatalogService.invalidateCategoriesCache();
    SharedPreferences.setMockInitialValues(
      {'access_token': 'acc', 'refresh_token': 'ref'},
    );
  });

  testWidgets('has four tabs and starts on Stats', (tester) async {
    await _open(tester, _backend());

    expect(find.text('لوحة الإدارة'), findsOneWidget);
    expect(find.widgetWithText(Tab, 'الإحصائيات'), findsOneWidget);
    expect(find.widgetWithText(Tab, 'المستخدمون'), findsOneWidget);
    expect(find.widgetWithText(Tab, 'الخدمات'), findsOneWidget);
    expect(find.widgetWithText(Tab, 'التصنيفات'), findsOneWidget);
    expect(find.text('إجمالي المستخدمين'), findsOneWidget);
  });

  group('the console is its own app', () {
    testWidgets('wears the black/grey/red admin theme, not the app theme',
        (tester) async {
      await _open(tester, _backend());

      final theme = Theme.of(tester.element(find.text('لوحة الإدارة')));
      expect(theme.brightness, Brightness.dark);
      expect(theme.scaffoldBackgroundColor, AdminColors.background);
      expect(theme.colorScheme.primary, AdminColors.red);
    });

    testWidgets('its only app bar action is logout, which asks first',
        (tester) async {
      final store = await _open(tester, _backend());
      final logout = find.byKey(const Key('admin-logout'));

      expect(find.descendant(of: find.byType(AppBar), matching: logout),
          findsOneWidget);
      expect(tester.widget<IconButton>(logout).tooltip, 'تسجيل الخروج');

      await tester.tap(logout);
      await tester.pumpAndSettle();
      expect(find.text('هل أنت متأكد أنك تريد تسجيل الخروج؟'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'إلغاء'));
      await tester.pumpAndSettle();
      expect(await store.isLoggedIn, isTrue);
      expect(find.text('LOGIN'), findsNothing);
    });

    testWidgets('confirming logout clears the session and opens login',
        (tester) async {
      final store = await _open(tester, _backend());

      await tester.tap(find.byKey(const Key('admin-logout')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'تسجيل الخروج'));
      await tester.pumpAndSettle();

      expect(await store.isLoggedIn, isFalse);
      expect(find.text('LOGIN'), findsOneWidget);
      expect(find.text('لوحة الإدارة'), findsNothing);
    });
  });

  group('الإحصائيات', () {
    testWidgets('shows every counter', (tester) async {
      await _open(tester, _backend());

      for (final label in [
        'إجمالي المستخدمين', 'مزوّدو الخدمة', 'الخدمات النشطة', 'المواعيد',
        'المواعيد المكتملة', 'التقييمات', 'متوسط التقييم',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('120'), findsOneWidget);
      expect(find.text('250'), findsOneWidget);
      expect(find.text('4.50'), findsOneWidget);
    });

    testWidgets('draws the overview bars and the appointments donut', (tester) async {
      await _open(tester, _backend());

      final bars = tester.widget<BarChart>(
        find.byKey(const Key('admin-overview-bars')),
      );
      // One bar per figure, each as tall as the number it stands for.
      expect(
        bars.data.barGroups.map((g) => g.barRods.single.toY).toList(),
        [120.0, 30.0, 55.0, 400.0, 99.0],
      );

      final donut = tester.widget<PieChart>(
        find.byKey(const Key('admin-appointments-donut')),
      );
      // Completed vs the rest: 250 of 400.
      expect(donut.data.sections.map((s) => s.value).toList(), [250.0, 150.0]);
      expect(donut.data.sections.first.color, AdminColors.red);
      expect(find.text('63%'), findsOneWidget); // 250/400 rounded
    });

    testWidgets('a platform with no data yet draws without crashing', (tester) async {
      await _open(tester, _backend(extra: {
        'GET /admin/stats': const Reply({
          'total_users': 0,
          'total_providers': 0,
          'active_services': 0,
          'total_appointments': 0,
          'completed_appointments': 0,
          'total_reviews': 0,
          'average_platform_rating': 0,
        }),
      }));

      expect(tester.takeException(), isNull);
      expect(find.text('0%'), findsOneWidget);
      expect(find.text('0.00'), findsOneWidget);
    });

    testWidgets('shows the error when stats fail (e.g. not an admin)', (tester) async {
      await _open(
        tester,
        _backend(extra: {
          'GET /admin/stats': const Reply({'detail': 'Admin access required'}, status: 403),
        }),
      );
      expect(find.text('Admin access required'), findsOneWidget);
    });
  });

  group('المستخدمون', () {
    testWidgets('lists users with role and provider flag', (tester) async {
      await _open(
        tester,
        _backend(users: [
          _user(5, name: 'Sara Hassan', provider: true),
          _user(6, role: 'admin'),
        ]),
      );
      await _tab(tester, 'المستخدمون');

      expect(find.text('Sara Hassan'), findsOneWidget);
      expect(find.text('user5@example.com · مستخدم · مزوّد خدمة'), findsOneWidget);
      expect(find.text('user6@example.com'), findsOneWidget); // no name -> email as title
      expect(find.text('user6@example.com · مشرف'), findsOneWidget);
    });

    testWidgets('there is no "make this account an admin" control any more',
        (tester) async {
      final backend = _backend(
        users: [_user(5, name: 'Sara Hassan'), _user(6, role: 'admin')],
      );
      await _open(tester, backend);
      await _tab(tester, 'المستخدمون');

      expect(find.byTooltip('منح صلاحية المشرف'), findsNothing);
      expect(find.byTooltip('إزالة صلاحية المشرف'), findsNothing);
      expect(find.byIcon(Icons.admin_panel_settings), findsNothing);
      // The role is still shown, it just can't be handed out from here.
      expect(find.text('user6@example.com · مشرف'), findsOneWidget);
    });

    testWidgets('tapping a user opens their profile, still in admin colours',
        (tester) async {
      await _open(tester, _backend(users: [_user(7, name: 'Sara Hassan')]));
      await _tab(tester, 'المستخدمون');

      await tester.tap(find.text('Sara Hassan'));
      await tester.pumpAndSettle();

      expect(find.text('USER 7'), findsOneWidget);
      expect(Theme.of(tester.element(find.text('USER 7'))).scaffoldBackgroundColor,
          AdminColors.background);
    });

    testWidgets('the switch deactivates an active user', (tester) async {
      final backend = _backend(extra: {
        'PUT /admin/users/5/active-status': Reply(_user(5, active: false)),
      });
      await _open(tester, backend);
      await _tab(tester, 'المستخدمون');
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(backend.lastBodyOf('PUT /admin/users/5/active-status'), {'is_active': false});
    });

    testWidgets('backend refusals are shown (e.g. deactivating yourself)', (tester) async {
      final backend = _backend(extra: {
        'PUT /admin/users/5/active-status': const Reply(
          {'detail': 'You cannot deactivate your own admin account'},
          status: 422,
        ),
      });
      await _open(tester, backend);
      await _tab(tester, 'المستخدمون');

      await tester.tap(find.byType(Switch));
      await pumpFrames(tester);

      expect(find.text('You cannot deactivate your own admin account'), findsOneWidget);
    });
  });

  group('الخدمات', () {
    testWidgets('lists listings with price, status and provider', (tester) async {
      await _open(tester, _backend());
      await _tab(tester, 'الخدمات');

      expect(find.text('Listing 1'), findsOneWidget);
      expect(find.text('25.50 \$ · نشطة · مزوّد #3'), findsOneWidget);
      expect(find.text('إيقاف'), findsOneWidget);
    });

    testWidgets('a listing without a price says so instead of showing 0', (tester) async {
      await _open(tester, _backend(services: [_listing(1, price: null)]));
      await _tab(tester, 'الخدمات');

      expect(find.text('السعر غير محدد · نشطة · مزوّد #3'), findsOneWidget);
    });

    testWidgets('suspending sends status=suspended and reloads', (tester) async {
      final backend = _backend(extra: {
        'PUT /admin/services/1/status': Reply(_listing(1, status: 'suspended')),
      });
      await _open(tester, backend);
      await _tab(tester, 'الخدمات');

      await tester.tap(find.text('إيقاف'));
      await tester.pumpAndSettle();

      expect(backend.lastBodyOf('PUT /admin/services/1/status'), {'status': 'suspended'});
      expect(backend.callsTo('GET /admin/services'), 2);
    });

    testWidgets('a suspended listing offers Reinstate -> status=active', (tester) async {
      final backend = _backend(services: [_listing(1, status: 'suspended')], extra: {
        'PUT /admin/services/1/status': Reply(_listing(1)),
      });
      await _open(tester, backend);
      await _tab(tester, 'الخدمات');

      await tester.tap(find.text('إعادة تفعيل'));
      await tester.pumpAndSettle();

      expect(backend.lastBodyOf('PUT /admin/services/1/status'), {'status': 'active'});
    });

    testWidgets('tapping a listing opens its details', (tester) async {
      await _open(tester, _backend(services: [_listing(42)]));
      await _tab(tester, 'الخدمات');

      await tester.tap(find.text('Listing 42'));
      await tester.pumpAndSettle();

      expect(find.text('SERVICE 42'), findsOneWidget);
    });

    testWidgets('it opens the details as a moderation view, not a customer view',
        (tester) async {
      // The real screen this time (no stub builder), to check the flag the
      // console hands it. What the flag hides is covered in
      // test/screens/service_details_screen_test.dart.
      useTallScreen(tester);
      final api = apiFor(_backend(services: [_listing(42)]), tokenStore: TokenStore());
      await tester.pumpWidget(MaterialApp(
        home: AdminDashboardScreen(
          adminService: AdminService(apiClient: api),
          catalogService: CatalogService(apiClient: api),
          authService: AuthService(apiClient: api, tokenStore: TokenStore()),
        ),
      ));
      await tester.pumpAndSettle();
      await _tab(tester, 'الخدمات');
      await tester.tap(find.text('Listing 42'));
      await tester.pumpAndSettle();

      final details = tester.widget<ServiceDetailsScreen>(
        find.byType(ServiceDetailsScreen),
      );
      expect(details.serviceId, 42);
      expect(details.forModeration, isTrue);
    });

    group('deleting a listing', () {
      testWidgets('sits next to «إيقاف» and asks before deleting', (tester) async {
        final backend = _backend();
        await _open(tester, backend);
        await _tab(tester, 'الخدمات');

        // Both actions are on the row: stop it, or remove it for good.
        expect(find.text('إيقاف'), findsOneWidget);
        expect(find.byTooltip('حذف الخدمة'), findsOneWidget);

        await tester.tap(find.byTooltip('حذف الخدمة'));
        await tester.pumpAndSettle();
        expect(find.text('حذف الخدمة؟'), findsOneWidget);
        expect(find.text('سيتم حذف «Listing 1» نهائياً ولا يمكن التراجع.'),
            findsOneWidget);

        await tester.tap(find.widgetWithText(TextButton, 'إلغاء'));
        await tester.pumpAndSettle();
        expect(backend.callsTo('DELETE /services/1'), 0);
      });

      testWidgets('confirming deletes it and reloads the list', (tester) async {
        final backend = _backend(extra: {
          'DELETE /services/1': const Reply(null, status: 204),
        });
        await _open(tester, backend);
        await _tab(tester, 'الخدمات');

        await tester.tap(find.byTooltip('حذف الخدمة'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(TextButton, 'حذف'));
        await pumpFrames(tester);

        expect(backend.callsTo('DELETE /services/1'), 1);
        expect(find.text('تم حذف الخدمة.'), findsOneWidget);
        expect(backend.callsTo('GET /admin/services'), 2);
      });

      testWidgets('a refusal is shown and the listing stays', (tester) async {
        final backend = _backend(extra: {
          'DELETE /services/1': const Reply({'detail': 'لا يمكن حذف الخدمة'}, status: 403),
        });
        await _open(tester, backend);
        await _tab(tester, 'الخدمات');

        await tester.tap(find.byTooltip('حذف الخدمة'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(TextButton, 'حذف'));
        await pumpFrames(tester);

        expect(find.text('لا يمكن حذف الخدمة'), findsOneWidget);
        expect(find.text('Listing 1'), findsOneWidget);
      });
    });
  });

  group('البحث', () {
    Future<void> type(WidgetTester tester, String text) async {
      await tester.enterText(find.byKey(const Key('admin-search')), text);
      await tester.pumpAndSettle();
    }

    testWidgets('every list tab has one, with its own placeholder', (tester) async {
      await _open(tester, _backend());

      // Not on الإحصائيات — there is no list to filter there.
      expect(find.byKey(const Key('admin-search')), findsNothing);

      for (final (tab, hint) in [
        ('المستخدمون', 'ابحث بالاسم أو البريد...'),
        ('الخدمات', 'ابحث باسم الخدمة أو رقم المزوّد...'),
        ('التصنيفات', 'ابحث عن تصنيف...'),
      ]) {
        await _tab(tester, tab);
        expect(find.byKey(const Key('admin-search')), findsOneWidget, reason: tab);
        expect(find.text(hint), findsOneWidget, reason: tab);
      }
    });

    testWidgets('users: filters by name or email, ignoring spelling', (tester) async {
      await _open(
        tester,
        _backend(users: [
          _user(1, name: 'أحمد علي'),
          _user(2, name: 'Sara Hassan'),
        ]),
      );
      await _tab(tester, 'المستخدمون');

      await type(tester, 'احمد'); // bare alef finds أحمد
      expect(find.text('أحمد علي'), findsOneWidget);
      expect(find.text('Sara Hassan'), findsNothing);

      await type(tester, 'user2@');
      expect(find.text('Sara Hassan'), findsOneWidget);
      expect(find.text('أحمد علي'), findsNothing);

      await type(tester, 'لا أحد');
      expect(find.text('لا توجد نتائج للبحث.'), findsOneWidget);

      // Clearing brings everyone back.
      await tester.tap(find.byTooltip('مسح'));
      await tester.pumpAndSettle();
      expect(find.text('أحمد علي'), findsOneWidget);
      expect(find.text('Sara Hassan'), findsOneWidget);
    });

    testWidgets('services: filters by title and by provider number', (tester) async {
      await _open(
        tester,
        _backend(services: [
          _listing(1)..['title'] = 'سباكة',
          _listing(2)..['title'] = 'كهرباء',
        ]),
      );
      await _tab(tester, 'الخدمات');
      // By key, not by text: what is typed into the search box is itself
      // text on screen.
      final plumbing = find.byKey(const Key('admin-service-1'));
      final electric = find.byKey(const Key('admin-service-2'));

      await type(tester, 'سباكة');
      expect(plumbing, findsOneWidget);
      expect(electric, findsNothing);

      await type(tester, '3'); // both rows are provider #3
      expect(plumbing, findsOneWidget);
      expect(electric, findsOneWidget);
    });

    testWidgets('categories: filters the list', (tester) async {
      await _open(
        tester,
        _backend(categories: [_category(1, 'سباكة'), _category(2, 'كهرباء')]),
      );
      await _tab(tester, 'التصنيفات');

      await type(tester, 'كهر');
      expect(find.text('كهرباء'), findsOneWidget);
      expect(find.text('سباكة'), findsNothing);

      await type(tester, 'نجارة');
      expect(find.text('لا يوجد تصنيف بهذا الاسم.'), findsOneWidget);
    });

    testWidgets('searching does not disturb the row actions', (tester) async {
      final backend = _backend(
        users: [_user(1, name: 'أحمد علي'), _user(2, name: 'Sara Hassan')],
        extra: {'PUT /admin/users/1/active-status': Reply(_user(1, active: false))},
      );
      await _open(tester, backend);
      await _tab(tester, 'المستخدمون');

      await type(tester, 'أحمد');
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      // The switch acted on the row that was on screen, not on row 1 of
      // the unfiltered list.
      expect(backend.lastBodyOf('PUT /admin/users/1/active-status'),
          {'is_active': false});
    });
  });

  group('التصنيفات', () {
    Future<void> openTab(WidgetTester tester, RoutedBackend backend) async {
      await _open(tester, backend);
      await _tab(tester, 'التصنيفات');
    }

    testWidgets('lists the categories', (tester) async {
      await openTab(
        tester,
        _backend(categories: [
          _category(1, 'سباكة'),
          _category(2, 'كهرباء'),
          _category(9, 'أخرى', isOther: true),
        ]),
      );

      expect(find.text('سباكة'), findsOneWidget);
      expect(find.text('كهرباء'), findsOneWidget);
      expect(find.text('أخرى'), findsOneWidget);
    });

    testWidgets('adding one sends the name and reloads', (tester) async {
      final backend = _backend(extra: {
        'POST /categories': Reply(_category(2, 'نجارة'), status: 201),
      });
      await openTab(tester, backend);

      await tester.tap(find.byKey(const Key('add-category')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('category-name-field')), ' نجارة ');
      await tester.tap(find.widgetWithText(TextButton, 'حفظ'));
      await pumpFrames(tester);

      expect(backend.lastBodyOf('POST /categories'), {'name': 'نجارة'});
      expect(find.text('تمت إضافة التصنيف.'), findsOneWidget);
      expect(backend.callsTo('GET /categories'), 2);
    });

    testWidgets('a one-letter name is refused without calling the backend',
        (tester) async {
      final backend = _backend();
      await openTab(tester, backend);

      await tester.tap(find.byKey(const Key('add-category')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('category-name-field')), 'ن');
      await tester.tap(find.widgetWithText(TextButton, 'حفظ'));
      await tester.pumpAndSettle();

      expect(find.text('اكتب اسماً من حرفين على الأقل'), findsOneWidget);
      expect(backend.callsTo('POST /categories'), 0);
    });

    testWidgets('a duplicate name is reported from the backend', (tester) async {
      final backend = _backend(extra: {
        'POST /categories': const Reply(
          {'detail': "يوجد تصنيف بالاسم 'سباكة' مسبقاً"},
          status: 409,
        ),
      });
      await openTab(tester, backend);

      await tester.tap(find.byKey(const Key('add-category')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('category-name-field')), 'سباكة');
      await tester.tap(find.widgetWithText(TextButton, 'حفظ'));
      await pumpFrames(tester);

      expect(find.text("يوجد تصنيف بالاسم 'سباكة' مسبقاً"), findsOneWidget);
    });

    testWidgets('renaming sends only the new name', (tester) async {
      final backend = _backend(extra: {
        'PATCH /categories/1': Reply(_category(1, 'سباكة وتمديدات')),
      });
      await openTab(tester, backend);

      await tester.tap(find.byTooltip('تعديل الاسم'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const Key('category-name-field')), 'سباكة وتمديدات');
      await tester.tap(find.widgetWithText(TextButton, 'حفظ'));
      await pumpFrames(tester);

      expect(backend.lastBodyOf('PATCH /categories/1'), {'name': 'سباكة وتمديدات'});
      expect(find.text('تم تعديل التصنيف.'), findsOneWidget);
    });

    testWidgets('deleting asks first, then takes the category out of use',
        (tester) async {
      final backend = _backend(extra: {
        'PATCH /categories/1': Reply(_category(1, 'سباكة')..['is_active'] = false),
      });
      await openTab(tester, backend);

      await tester.tap(find.byTooltip('حذف التصنيف'));
      await tester.pumpAndSettle();
      expect(find.text('حذف التصنيف؟'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'إلغاء'));
      await tester.pumpAndSettle();
      expect(backend.callsTo('PATCH /categories/1'), 0);

      await tester.tap(find.byTooltip('حذف التصنيف'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'حذف'));
      await pumpFrames(tester);

      expect(backend.lastBodyOf('PATCH /categories/1'), {'is_active': false});
      expect(find.text('تم حذف التصنيف.'), findsOneWidget);
    });

    testWidgets('the «أخرى» bucket can be renamed but not deleted', (tester) async {
      await openTab(
        tester,
        _backend(categories: [_category(9, 'أخرى', isOther: true)]),
      );

      expect(find.byTooltip('تعديل الاسم'), findsOneWidget);
      expect(find.byTooltip('حذف التصنيف'), findsNothing);
      expect(find.text('تصنيف «أخرى» — لا يمكن حذفه'), findsOneWidget);
    });

    testWidgets('a failed load shows the error and Retry recovers', (tester) async {
      final backend = _backend(extra: {
        'GET /categories': const Reply({'detail': 'db down'}, status: 500),
      });
      await openTab(tester, backend);

      expect(find.text('db down'), findsOneWidget);

      backend.routes['GET /categories'] = Reply([_category(1, 'سباكة')]);
      await tester.tap(find.text('إعادة المحاولة'));
      await tester.pumpAndSettle();

      expect(find.text('سباكة'), findsOneWidget);
    });

    testWidgets('an empty taxonomy says so', (tester) async {
      await openTab(tester, _backend(categories: []));
      expect(find.text('لا توجد تصنيفات بعد.'), findsOneWidget);
    });
  });

  group('Arabic labels', () {
    testWidgets('each service status has its own Arabic label (inactive is not «نشطة»)',
        (tester) async {
      await _open(tester, _backend(services: [
        _listing(1, status: 'active'),
        _listing(2, status: 'inactive'),
        _listing(3, status: 'suspended'),
      ]));
      await _tab(tester, 'الخدمات');

      expect(find.text('25.50 \$ · نشطة · مزوّد #3'), findsOneWidget);
      expect(find.text('25.50 \$ · متوقفة · مزوّد #3'), findsOneWidget);
      expect(find.text('25.50 \$ · موقوفة · مزوّد #3'), findsOneWidget);
    });

    testWidgets('user roles are shown in Arabic', (tester) async {
      await _open(tester, _backend(users: [
        _user(1, role: 'admin', name: 'Admin One'),
        _user(2, role: 'user', name: 'User Two'),
      ]));
      await _tab(tester, 'المستخدمون');

      expect(find.text('user1@example.com · مشرف'), findsOneWidget);
      expect(find.text('user2@example.com · مستخدم'), findsOneWidget);
      expect(find.textContaining('admin'), findsNothing);
    });
  });
}
