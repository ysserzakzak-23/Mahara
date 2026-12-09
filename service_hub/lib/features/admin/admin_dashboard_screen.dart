import 'package:flutter/material.dart';

import '../../core/api/api_exception.dart';
import '../../core/api/paged_result.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/price_format.dart';
import '../auth/data/auth_service.dart';
import '../auth/logout_flow.dart';
import '../profile/provider_profile_screen.dart';
import '../service/data/catalog_service.dart';
import '../service/service_details_screen.dart';
import 'admin_categories_tab.dart';
import 'admin_search_field.dart';
import 'admin_stats_tab.dart';
import 'data/admin_models.dart';
import 'data/admin_service.dart';
import '../../core/utils/status_labels.dart';
import '../../core/utils/error_text.dart';

/// The admin's whole app (item: "صفحة الادمن"). An account whose role is
/// "admin" opens straight onto this console instead of the marketplace —
/// no home, no profile, no services of its own — so the only things in its
/// app bar are the tabs and «تسجيل الخروج».
///
/// The backend enforces admin access independently via `require_admin`, so
/// even a modified client can't call these endpoints without an admin
/// account.
///
/// It wears its own black/grey/red theme ([adminTheme]) rather than the
/// app's light/dark one: the back office should never be mistaken for a
/// normal user's screen.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({
    super.key,
    this.adminService,
    this.catalogService,
    this.authService,
    this.loginBuilder,
    this.userProfileBuilder,
    this.serviceDetailsBuilder,
  });

  /// Optional overrides, mainly so widget tests can inject a fake backend
  /// and stand-in destination screens. In the real app all are null.
  final AdminService? adminService;
  final CatalogService? catalogService;
  final AuthService? authService;
  final WidgetBuilder? loginBuilder;
  final Widget Function(int userId)? userProfileBuilder;
  final Widget Function(int serviceId)? serviceDetailsBuilder;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final AdminService _admin = widget.adminService ?? AdminService();
  late final AuthService _authService = widget.authService ?? AuthService();
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  /// The same flow as «حسابي»: it asks first, then clears the session and
  /// replaces everything with the login screen.
  Future<void> _confirmLogout() => confirmAndLogout(
    context,
    authService: _authService,
    loginBuilder: widget.loginBuilder,
  );

  /// Screens opened from the console keep its look: a pushed route gets the
  /// app's own theme, which would drop the admin back into the light
  /// marketplace colours mid-task.
  void _openFromConsole(Widget Function() screen) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Theme(data: adminTheme, child: screen()),
      ),
    );
  }

  void _openUser(int userId) => _openFromConsole(
    () =>
        widget.userProfileBuilder?.call(userId) ??
        ProviderProfileScreen(providerId: userId, title: 'ملف المستخدم'),
  );

  void _openService(int serviceId) => _openFromConsole(
    () =>
        widget.serviceDetailsBuilder?.call(serviceId) ??
        // An admin inspects a listing; booking it or reviewing it are a
        // customer's actions and are left out.
        ServiceDetailsScreen(serviceId: serviceId, forModeration: true),
  );

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: adminTheme,
      child: Builder(
        builder: (context) => Scaffold(
          appBar: AppBar(
            title: const Text("لوحة الإدارة"),
            actions: [
              IconButton(
                key: const Key('admin-logout'),
                tooltip: 'تسجيل الخروج',
                // Mirrored like the one on «حسابي»: the arrow points out.
                icon: Transform.flip(
                  flipX: true,
                  child: const Icon(
                    Icons.logout_rounded,
                    color: AdminColors.redSoft,
                  ),
                ),
                onPressed: _confirmLogout,
              ),
              const SizedBox(width: 4),
            ],
            bottom: TabBar(
              controller: _tabController,
              tabs: const [
                Tab(text: "الإحصائيات"),
                Tab(text: "المستخدمون"),
                Tab(text: "الخدمات"),
                Tab(text: "التصنيفات"),
              ],
            ),
          ),
          body: TabBarView(
            controller: _tabController,
            children: [
              AdminStatsTab(admin: _admin),
              _UsersTab(admin: _admin, onOpenUser: _openUser),
              _ServicesTab(admin: _admin, onOpenService: _openService),
              AdminCategoriesTab(catalogService: widget.catalogService),
            ],
          ),
        ),
      ),
    );
  }
}

/// The paging state machine behind both list tabs.
///
/// Opt-in pagination means a page request can be answered in either shape,
/// and [parsePagedResponse] has already reduced both to a [PagedResult]:
/// a legacy bare array arrives as one complete page with `hasNext` false,
/// so this stops after it instead of asking for a page 2 that does not
/// exist. A malformed response is an error, never an empty list.
abstract class _PagedTabState<W extends StatefulWidget, T> extends State<W> {
  /// Rows per request. The backend's own default is 20, its ceiling 100.
  static const _pageSize = 20;

  final List<T> items = [];

  /// The ids already on screen, so a row that shifts across a page boundary
  /// between two requests is not shown twice.
  final Set<int> _shownIds = {};

  bool _loadingFirstPage = true;
  bool _loadingMore = false;
  Object? _error;
  Object? _nextPageError;
  bool _hasNext = false;
  int _page = 1;

  /// Incremented by every reload, so a reply from a request a refresh has
  /// already superseded is dropped rather than overwriting newer rows.
  int _generation = 0;

  // --- what each tab fills in -------------------------------------------

  /// Fetches one page. Called with 1-based page numbers.
  Future<PagedResult<T>> loadPage(int page, int pageSize);

  /// Stable identity of a row, for duplicate prevention.
  int idOf(T item);

  Widget buildRow(BuildContext context, T item);

  /// What the search box matches a row against.
  String searchTextOf(T item);

  /// The search box's placeholder.
  String get searchHint;

  // ----------------------------------------------------------------------

  final _searchController = TextEditingController();
  String _query = '';

  /// The rows the search leaves. The backend has no search parameter, so
  /// this filters what has been loaded — and because the footer below
  /// keeps asking for the next page while it is on screen, a search that
  /// matches little simply pulls the remaining pages in and searches them
  /// too.
  List<T> get _visibleItems {
    if (_query.trim().isEmpty) return items;
    return items.where((i) => matchesSearch(searchTextOf(i), _query)).toList();
  }

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Loads page 1 from scratch, dropping whatever is on screen. Used for the
  /// initial load, pull-to-refresh, and after every moderation action.
  Future<void> reload() async {
    final generation = ++_generation;
    setState(() {
      _loadingFirstPage = true;
      _loadingMore = false;
      _error = null;
      _nextPageError = null;
    });

    try {
      final result = await loadPage(1, _pageSize);
      if (!mounted || generation != _generation) return;
      setState(() {
        items
          ..clear()
          ..addAll(result.items);
        _shownIds
          ..clear()
          ..addAll(result.items.map(idOf));
        _page = result.page;
        _hasNext = result.hasNext;
        _loadingFirstPage = false;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = error;
        _loadingFirstPage = false;
      });
    }
  }

  Future<void> _loadNextPage() async {
    if (_loadingFirstPage || _loadingMore || !_hasNext || _nextPageError != null) {
      return;
    }
    // Keeps the generation it started on: a refresh must invalidate this.
    final generation = _generation;
    setState(() => _loadingMore = true);

    try {
      final result = await loadPage(_page + 1, _pageSize);
      if (!mounted || generation != _generation) return;
      setState(() {
        for (final item in result.items) {
          if (_shownIds.add(idOf(item))) items.add(item);
        }
        _page = result.page;
        _hasNext = result.hasNext;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _nextPageError = error;
        _loadingMore = false;
      });
    }
  }

  void _retryNextPage() {
    setState(() => _nextPageError = null);
    _loadNextPage();
  }

  void showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// Runs a moderation action, then reloads — as this screen always has.
  /// A refusal from the backend (403, 422, ...) is shown and nothing
  /// reloads, so the row keeps showing its real state.
  Future<void> runAction(Future<void> Function() action) async {
    try {
      await action();
      await reload();
    } on ApiException catch (e) {
      showMessage(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AdminSearchField(
          controller: _searchController,
          hint: searchHint,
          onChanged: (value) => setState(() => _query = value),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: reload,
            child: _buildBody(context),
          ),
        ),
      ],
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loadingFirstPage) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Padding(
            padding: const EdgeInsets.all(40),
            child: Column(
              children: [
                Text(errorText(_error), textAlign: TextAlign.center),
                const SizedBox(height: 12),
                TextButton(onPressed: reload, child: const Text("إعادة المحاولة")),
              ],
            ),
          ),
        ],
      );
    }

    final visible = _visibleItems;
    final hasFooter = _hasNext || _nextPageError != null;

    // Everything is loaded and nothing matched: say so instead of an
    // empty screen. While pages are still coming the footer keeps
    // loading, so this only appears once there is nothing left to search.
    if (visible.isEmpty && !hasFooter) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Padding(
            padding: const EdgeInsets.all(40),
            child: Text(
              _query.trim().isEmpty ? 'لا توجد نتائج.' : 'لا توجد نتائج للبحث.',
              textAlign: TextAlign.center,
            ),
          ),
        ],
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(12),
      itemCount: visible.length + (hasFooter ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, i) =>
          i == visible.length ? _buildFooter() : buildRow(context, visible[i]),
    );
  }

  Widget _buildFooter() {
    if (_nextPageError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          children: [
            Text(errorText(_nextPageError), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _retryNextPage,
              child: const Text("إعادة المحاولة"),
            ),
          ],
        ),
      );
    }

    // Reaching this row means the bottom of what is loaded is on screen,
    // which is the signal to fetch the next page. After the frame, because
    // setState during build is not allowed.
    if (!_loadingMore) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadNextPage());
    }
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 16),
      child: Center(child: CircularProgressIndicator()),
    );
  }
}

class _UsersTab extends StatefulWidget {
  final AdminService admin;
  final void Function(int userId) onOpenUser;
  const _UsersTab({required this.admin, required this.onOpenUser});

  @override
  State<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends _PagedTabState<_UsersTab, AdminUser> {
  @override
  Future<PagedResult<AdminUser>> loadPage(int page, int pageSize) =>
      widget.admin.users(page: page, pageSize: pageSize);

  @override
  int idOf(AdminUser user) => user.id;

  @override
  String get searchHint => 'ابحث بالاسم أو البريد...';

  @override
  String searchTextOf(AdminUser u) => '${u.fullName ?? ''} ${u.email}';

  @override
  Widget buildRow(BuildContext context, AdminUser u) {
    // No "make this account an admin" here: who is an admin is decided on
    // the server, not handed out from a screen inside the app.
    return Card(
      child: ListTile(
        key: Key('admin-user-${u.id}'),
        onTap: () => widget.onOpenUser(u.id),
        title: Text(u.fullName ?? u.email),
        subtitle: Text(
          '${u.email} · ${userRoleLabel(u.role)}${u.isProvider ? ' · مزوّد خدمة' : ''}',
        ),
        trailing: Switch(
          value: u.isActive,
          onChanged: (_) => _toggleActive(u),
        ),
      ),
    );
  }

  Future<void> _toggleActive(AdminUser u) =>
      runAction(() => widget.admin.setUserActive(u.id, !u.isActive));
}

class _ServicesTab extends StatefulWidget {
  final AdminService admin;
  final void Function(int serviceId) onOpenService;
  const _ServicesTab({required this.admin, required this.onOpenService});

  @override
  State<_ServicesTab> createState() => _ServicesTabState();
}

class _ServicesTabState extends _PagedTabState<_ServicesTab, AdminServiceListing> {
  @override
  Future<PagedResult<AdminServiceListing>> loadPage(int page, int pageSize) =>
      widget.admin.services(page: page, pageSize: pageSize);

  @override
  int idOf(AdminServiceListing service) => service.id;

  @override
  String get searchHint => 'ابحث باسم الخدمة أو رقم المزوّد...';

  @override
  String searchTextOf(AdminServiceListing s) => '${s.title} ${s.providerId}';

  @override
  Widget buildRow(BuildContext context, AdminServiceListing s) {
    final suspended = s.status == 'suspended';
    return Card(
      child: ListTile(
        key: Key('admin-service-${s.id}'),
        onTap: () => widget.onOpenService(s.id),
        title: Text(s.title),
        subtitle: Text(
          '${formatPrice(s.price)} · ${serviceStatusLabel(s.status)} · مزوّد #${s.providerId}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: () => _setStatus(s, suspended ? 'active' : 'suspended'),
              child: Text(suspended ? 'إعادة تفعيل' : 'إيقاف'),
            ),
            IconButton(
              tooltip: 'حذف الخدمة',
              icon: const Icon(
                Icons.delete_outline,
                color: AdminColors.redSoft,
              ),
              onPressed: () => _confirmDelete(s),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _setStatus(AdminServiceListing s, String status) =>
      runAction(() => widget.admin.setServiceStatus(s.id, status));

  /// Deleting a listing cannot be undone, so it is always confirmed first —
  /// unlike «إيقاف», which the provider's listing recovers from.
  Future<void> _confirmDelete(AdminServiceListing s) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('حذف الخدمة؟'),
        content: Text('سيتم حذف «${s.title}» نهائياً ولا يمكن التراجع.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'حذف',
              style: TextStyle(
                color: AdminColors.redSoft,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await runAction(() async {
      await widget.admin.deleteService(s.id);
      showMessage('تم حذف الخدمة.');
    });
  }
}
