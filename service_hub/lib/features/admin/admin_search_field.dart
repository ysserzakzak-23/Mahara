import 'package:flutter/material.dart';

import '../../core/theme/admin_theme.dart';
import '../../core/utils/arabic_text.dart';

/// The search box above the console's lists — one widget so «المستخدمون»,
/// «الخدمات» and «التصنيفات» all look and behave the same.
class AdminSearchField extends StatelessWidget {
  const AdminSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: TextField(
        key: const Key('admin-search'),
        controller: controller,
        textInputAction: TextInputAction.search,
        onChanged: onChanged,
        style: const TextStyle(fontSize: 14, color: AdminColors.text),
        decoration: InputDecoration(
          isDense: true,
          hintText: hint,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 12,
          ),
          prefixIcon: const Icon(Icons.search, size: 20),
          prefixIconConstraints: const BoxConstraints(minWidth: 40),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'مسح',
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                ),
        ),
      ),
    );
  }
}

/// True when every word typed appears somewhere in [haystack].
///
/// Spelling-insensitive the same way the rest of the app searches (أ/ا,
/// ة/ه, ى/ي …), so «احمد» finds «أحمد».
bool matchesSearch(String haystack, String query) {
  final words = normalizeArabicForSearch(query)
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty);
  if (words.isEmpty) return true;
  final text = normalizeArabicForSearch(haystack);
  return words.every(text.contains);
}
