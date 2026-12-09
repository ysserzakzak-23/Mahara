import 'package:flutter/material.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/error_text.dart';
import '../service/data/catalog_service.dart';
import '../service/data/service_models.dart';
import 'admin_search_field.dart';

/// The one-field dialog behind «إضافة تصنيف» and «تعديل الاسم».
///
/// A widget of its own, not a StatefulBuilder, so the controller lives and
/// dies with the dialog: disposing it when the future completes would kill
/// it while the dialog is still animating away.
class _CategoryNameDialog extends StatefulWidget {
  const _CategoryNameDialog({required this.title, this.initial});

  final String title;
  final String? initial;

  @override
  State<_CategoryNameDialog> createState() => _CategoryNameDialogState();
}

class _CategoryNameDialogState extends State<_CategoryNameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial ?? '',
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// The backend requires 2–100 characters, so a name outside that is
  /// refused here instead of making the round trip.
  void _submit() {
    final name = _controller.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'اكتب اسماً من حرفين على الأقل');
      return;
    }
    if (name.length > 100) {
      setState(() => _error = 'الاسم طويل جداً (100 حرف كحد أقصى)');
      return;
    }
    Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        key: const Key('category-name-field'),
        controller: _controller,
        autofocus: true,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          hintText: 'اسم التصنيف',
          errorText: _error,
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        TextButton(onPressed: _submit, child: const Text('حفظ')),
      ],
    );
  }
}

/// «إدارة التصنيفات»: the admin's page for the service categories
/// (تصنيفات الخدمات) — add one, rename one, or take one out of use.
///
/// The backend has no delete endpoint for categories, and deleting a row
/// that services point at would break them anyway, so «حذف» here sends
/// `is_active: false`: the category disappears from the whole app (the
/// public list only returns active ones) while the services already filed
/// under it keep working.
class AdminCategoriesTab extends StatefulWidget {
  const AdminCategoriesTab({super.key, this.catalogService});

  /// Optional override, mainly so widget tests can inject a fake backend.
  final CatalogService? catalogService;

  @override
  State<AdminCategoriesTab> createState() => _AdminCategoriesTabState();
}

class _AdminCategoriesTabState extends State<AdminCategoriesTab> {
  late final CatalogService _catalog =
      widget.catalogService ?? CatalogService();

  List<ServiceCategory> _categories = [];
  bool _loading = true;
  Object? _error;

  final _searchController = TextEditingController();
  String _query = '';

  /// The whole list is loaded at once (there is no paging on
  /// GET /categories), so the search here is complete.
  List<ServiceCategory> get _visible => _query.trim().isEmpty
      ? _categories
      : _categories.where((c) => matchesSearch(c.name, _query)).toList();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Always from the backend: the list is cached app-wide for 5 minutes,
  /// which is fine for picking a category but not for the screen that
  /// edits them.
  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      CatalogService.invalidateCategoriesCache();
      final categories = await _catalog.categories();
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// Runs a write, then reloads. A refusal (duplicate name, not an admin,
  /// ...) is shown and the list is left exactly as it was.
  Future<void> _run(Future<void> Function() action, String success) async {
    try {
      await action();
      _showMessage(success);
      await _load();
    } on ApiException catch (e) {
      _showMessage(e.message);
    }
  }

  Future<void> _add() async {
    final name = await _askForName(title: 'إضافة تصنيف');
    if (name == null) return;
    await _run(
      () => _catalog.createCategory(name: name),
      'تمت إضافة التصنيف.',
    );
  }

  Future<void> _rename(ServiceCategory category) async {
    final name = await _askForName(
      title: 'تعديل اسم التصنيف',
      initial: category.name,
    );
    if (name == null || name == category.name) return;
    await _run(
      () => _catalog.updateCategory(category.id, name: name),
      'تم تعديل التصنيف.',
    );
  }

  Future<void> _delete(ServiceCategory category) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('حذف التصنيف؟'),
        content: Text(
          'سيختفي «${category.name}» من التطبيق ولن يظهر عند إضافة خدمة جديدة.\n'
          'الخدمات المنشورة تحته تبقى كما هي.',
        ),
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
    if (confirmed != true) return;
    await _run(
      () => _catalog.updateCategory(category.id, isActive: false),
      'تم حذف التصنيف.',
    );
  }

  /// The add / rename dialog. Returns the trimmed name, or null when the
  /// admin backs out.
  Future<String?> _askForName({required String title, String? initial}) =>
      showDialog<String>(
        context: context,
        builder: (_) => _CategoryNameDialog(title: title, initial: initial),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add-category'),
        onPressed: _add,
        backgroundColor: AdminColors.red,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('إضافة تصنيف'),
      ),
      body: Column(
        children: [
          AdminSearchField(
            controller: _searchController,
            hint: 'ابحث عن تصنيف...',
            onChanged: (value) => setState(() => _query = value),
          ),
          Expanded(
            child: RefreshIndicator(onRefresh: _load, child: _buildBody()),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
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
                TextButton(
                  onPressed: _load,
                  child: const Text('إعادة المحاولة'),
                ),
              ],
            ),
          ),
        ],
      );
    }
    final visible = _visible;
    if (visible.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Padding(
            padding: const EdgeInsets.all(40),
            child: Text(
              _query.trim().isEmpty
                  ? 'لا توجد تصنيفات بعد.'
                  : 'لا يوجد تصنيف بهذا الاسم.',
              textAlign: TextAlign.center,
            ),
          ),
        ],
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
      itemCount: visible.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, i) => _row(visible[i]),
    );
  }

  Widget _row(ServiceCategory category) {
    return Card(
      child: ListTile(
        key: Key('category-${category.id}'),
        title: Text(
          category.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: category.isOther
            ? const Text(
                'تصنيف «أخرى» — لا يمكن حذفه',
                style: TextStyle(fontSize: 12, color: AdminColors.muted),
              )
            : (category.description == null || category.description!.isEmpty
                  ? null
                  : Text(
                      category.description!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    )),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'تعديل الاسم',
              icon: const Icon(Icons.edit_outlined, color: AdminColors.muted),
              onPressed: () => _rename(category),
            ),
            // The catch-all «أخرى» bucket stays: services filed under it
            // rely on it, and the add-service form always offers it.
            if (!category.isOther)
              IconButton(
                tooltip: 'حذف التصنيف',
                icon: const Icon(
                  Icons.delete_outline,
                  color: AdminColors.redSoft,
                ),
                onPressed: () => _delete(category),
              ),
          ],
        ),
      ),
    );
  }
}
