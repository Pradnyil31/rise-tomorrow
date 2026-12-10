import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../config/theme.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  static const _sections = [
    (
      icon: Icons.person_outline_rounded,
      title: '1. Information We Collect',
      body:
          'When you create an account, Rise Tomorrow stores your name, email address, selected profile type, tasks, focus session logs, and app preferences in Google Firebase so your progress syncs across sessions.',
    ),
    (
      icon: Icons.shield_outlined,
      title: '2. App Usage & Overlay Permissions',
      body:
          'App Shield uses Android Usage Access and Display Over Other Apps permissions solely to detect when a blocked app opens and show your focus overlay. Your app usage history is processed 100% locally on your device and is never uploaded or sold.',
    ),
    (
      icon: Icons.lock_outline_rounded,
      title: '3. Strict Mode PIN Security',
      body:
          'Your Strict Mode PIN is encrypted locally on your device using Android Keystore (FlutterSecureStorage) and is never transmitted off your device.',
    ),
    (
      icon: Icons.download_rounded,
      title: '4. Your Data Control & Export',
      body:
          'You can export your tasks and focus history anytime in CSV or PDF format from the Analytics screen. To request account or data deletion, contact support@risetomorrow.app.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Privacy Policy'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        physics: const BouncingScrollPhysics(),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
            ),
            child: const Row(
              children: [
                Icon(Icons.verified_user_rounded, color: AppColors.primary),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your Privacy Comes First',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Last updated: December 2026 • No ads, no third-party data selling.',
                        style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ..._sections.map(
            (s) => Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? AppColors.surfaceDark : AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark
                      ? AppColors.surfaceVariantDark.withValues(alpha: 0.8)
                      : AppColors.surfaceVariant.withValues(alpha: 0.9),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(s.icon, color: AppColors.primary, size: 19),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.title,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    s.body,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.5,
                      color: Color(0xFF6B7280),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
