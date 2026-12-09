import 'package:flutter/material.dart';

import '../../core/theme/theme_controller.dart';
import '../../shared/widgets/day_night_switch.dart';
import '../auth/logout_flow.dart';

/// The two controls at the top-left (RTL) of «حسابي», side by side:
///  * the day/night switch, wired to [ThemeController] (the app's one theme
///    mechanism: it switches [MaterialApp.themeMode] for the whole app at
///    once and saves the choice in SharedPreferences);
///  * the logout icon, in the corner, which only calls [onLogout] — the
///    screen asks for confirmation before anything is cleared.
class ProfileHeaderActions extends StatelessWidget {
  const ProfileHeaderActions({super.key, required this.onLogout});

  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ValueListenableBuilder<ThemeMode>(
          valueListenable: ThemeController.mode,
          builder: (context, mode, _) => Tooltip(
            message: 'الوضع الداكن',
            child: DayNightSwitch(
              key: const Key('dark-mode-switch'),
              value: mode == ThemeMode.dark,
              semanticLabel: 'الوضع الداكن',
              onChanged: ThemeController.setDark,
            ),
          ),
        ),
        const SizedBox(width: 4),
        IconButton(
          key: const Key('profile-logout'),
          tooltip: 'تسجيل الخروج',
          // Mirrored on request: the arrow points left (out of the page in
          // this RTL layout) instead of right.
          icon: Transform.flip(
            key: const Key('profile-logout-icon'),
            flipX: true,
            child: Icon(Icons.logout_rounded, color: logoutColor(context)),
          ),
          onPressed: onLogout,
        ),
      ],
    );
  }
}
