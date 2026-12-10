import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../config/constants.dart';
import '../../config/theme.dart';

class AboutUsScreen extends StatelessWidget {
  const AboutUsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('About Us'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        physics: const BouncingScrollPhysics(),
        children: [
          // ─── Brand Hero Card ──────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF6366F1), Color(0xFF4F46E5), Color(0xFF7C3AED)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.26),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              children: [
                ClipOval(
                  child: Image.asset(
                    'assets/images/app_logo.jpg',
                    width: 72,
                    height: 72,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  AppConstants.appName,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Version ${AppConstants.appVersion}',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Build a Better Version of You',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ─── Our Mission ──────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(18),
            decoration: _aboutCardDecoration(isDark),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.auto_awesome_rounded, color: AppColors.primary, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Our Mission',
                      style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Rise Tomorrow was built to help students, developers, creators, and professionals reclaim their attention. '
                  'Instead of noisy feeds or guilt-tripping alerts, we combine calm focus timers, intentional app blocking, and clear daily progress.',
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.55,
                    color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF4B5563),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ─── What's Inside (2x2 Bento) ────────────────────────────────────
          const Text(
            'Core Pillars',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.48,
            children: [
              _PillarCard(
                isDark: isDark,
                icon: Icons.timer_rounded,
                color: AppColors.primary,
                title: 'Focus Timer',
                subtitle: 'Pomodoro, Timer & Stopwatch',
              ),
              _PillarCard(
                isDark: isDark,
                icon: Icons.shield_rounded,
                color: AppColors.success,
                title: 'App Shield',
                subtitle: 'Strict Mode & Smart Schedules',
              ),
              _PillarCard(
                isDark: isDark,
                icon: Icons.task_alt_rounded,
                color: AppColors.info,
                title: 'Task Queue',
                subtitle: 'Priorities, Subtasks & Alerts',
              ),
              _PillarCard(
                isDark: isDark,
                icon: Icons.emoji_events_rounded,
                color: AppColors.warning,
                title: 'Focus Ranks',
                subtitle: 'XP, Streaks & Milestones',
              ),
            ],
          ),

          const SizedBox(height: 16),

          // ─── Contact & Transparency ───────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(18),
            decoration: _aboutCardDecoration(isDark),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Connect & Trust',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                _InfoRow(
                  icon: Icons.mail_outline_rounded,
                  label: 'Support Email',
                  value: 'support@risetomorrow.app',
                  isDark: isDark,
                ),
                const SizedBox(height: 10),
                _InfoRow(
                  icon: Icons.verified_user_outlined,
                  label: 'Privacy First',
                  value: 'App usage stays 100% on-device',
                  isDark: isDark,
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          Center(
            child: Text(
              '© ${DateTime.now().year} Rise Tomorrow • Crafted for Deep Focus',
              style: TextStyle(
                fontSize: 11.5,
                color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF6B7280),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

BoxDecoration _aboutCardDecoration(bool isDark) {
  return BoxDecoration(
    color: isDark ? AppColors.surfaceDark : AppColors.surface,
    borderRadius: BorderRadius.circular(18),
    border: Border.all(
      color: isDark
          ? AppColors.surfaceVariantDark.withValues(alpha: 0.8)
          : AppColors.surfaceVariant.withValues(alpha: 0.9),
    ),
    boxShadow: isDark
        ? null
        : [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
  );
}

class _PillarCard extends StatelessWidget {
  final bool isDark;
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  const _PillarCard({
    required this.isDark,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _aboutCardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 8),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF6B7280),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool isDark;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(width: 10),
        Text(
          '$label: ',
          style: TextStyle(
            fontSize: 13,
            color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF6B7280),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
