import 'package:flutter/material.dart';

import 'data/auth_service.dart';
import 'login_screen.dart';

/// The calm red used for «تسجيل الخروج» everywhere (icon and confirm button).
Color logoutColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? Colors.red.shade300
    : Colors.red.shade400;

/// Asks for confirmation in Arabic and, only on «تسجيل الخروج», clears the
/// session with [AuthService.logout] (the app's one logout path) and
/// replaces the whole stack with the login screen.
///
/// Shared by «حسابي» and the admin console so both behave identically:
/// nothing is cleared until the user confirms, and afterwards there is no
/// way back into the signed-in screens.
Future<void> confirmAndLogout(
  BuildContext context, {
  required AuthService authService,
  WidgetBuilder? loginBuilder,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        "تسجيل الخروج",
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      content: const Text("هل أنت متأكد أنك تريد تسجيل الخروج؟"),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text("إلغاء"),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(
            "تسجيل الخروج",
            style: TextStyle(
              color: logoutColor(dialogContext),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;

  await authService.logout();
  if (!context.mounted) return;
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: loginBuilder ?? ((_) => const LoginScreen())),
    (route) => false,
  );
}
