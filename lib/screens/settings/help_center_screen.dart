import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../config/theme.dart';

class HelpCenterScreen extends StatefulWidget {
  const HelpCenterScreen({super.key});

  @override
  State<HelpCenterScreen> createState() => _HelpCenterScreenState();
}

class _HelpCenterScreenState extends State<HelpCenterScreen> {
  String _query = '';

  static const _faqs = [
    (
      category: 'Focus Timer',
      icon: Icons.timer_rounded,
      question: 'Does the timer keep running if I lock my phone?',
      answer:
          'Yes. Rise Tomorrow tracks wall-clock target end times, so even if you lock your screen or switch apps, your remaining time updates accurately when you return.',
    ),
    (
      category: 'App Shield',
      icon: Icons.shield_rounded,
      question: 'Why does App Shield need Usage Access & Overlay permissions?',
      answer:
          'Usage Access lets Android detect when a blocked app opens in the foreground, and Overlay permission allows Rise Tomorrow to display the focus shield screen on top of it. Both are processed 100% locally on your device.',
    ),
    (
      category: 'App Shield',
      icon: Icons.lock_rounded,
      question: 'How does Strict Mode (Iron Shield) work?',
      answer:
          'When Strict Mode is enabled, the 5-minute Override button and the notification Stop button are hidden. You must enter your 4+ digit Strict Mode PIN inside the app to stop blocking early.',
    ),
    (
      category: 'App Shield',
      icon: Icons.battery_charging_full_rounded,
      question: 'What if App Shield stops in the background on Xiaomi, Oppo, Vivo, or Samsung?',
      answer:
          'Some phone brands aggressively kill background services. Open your phone Settings → Apps → Rise Tomorrow → Battery and set it to "Unrestricted" (and enable Autostart / Background Pop-ups if available).',
    ),
    (
      category: 'Analytics & XP',
      icon: Icons.emoji_events_rounded,
      question: 'How are Focus XP, Levels, and Score calculated?',
      answer:
          'You earn 1 XP per minute of completed Focus (Timer, Pomodoro, or App Shield—including Quick & Scheduled blocks) plus 10 XP per completed task. Daily Score is 50 pts from your Daily Focus Goal + 50 pts from Today’s Task Completion.',
    ),
    (
      category: 'Tasks',
      icon: Icons.task_alt_rounded,
      question: 'How do task reminders work?',
      answer:
          'When you set a due date & time on a task, Rise Tomorrow schedules a local reminder 15 minutes before it is due.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final filtered = _faqs.where((f) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return f.question.toLowerCase().contains(q) ||
          f.answer.toLowerCase().contains(q) ||
          f.category.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Help Center'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        physics: const BouncingScrollPhysics(),
        children: [
          TextField(
            decoration: InputDecoration(
              hintText: 'Search help topics...',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: isDark ? AppColors.surfaceDark : AppColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                  color: isDark ? AppColors.surfaceVariantDark : AppColors.surfaceVariant,
                ),
              ),
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 18),
          if (filtered.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  'No matching help articles found.',
                  style: TextStyle(color: Color(0xFF6B7280)),
                ),
              ),
            )
          else
            ...filtered.map(
              (item) => Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.surfaceDark : AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark
                        ? AppColors.surfaceVariantDark.withValues(alpha: 0.8)
                        : AppColors.surfaceVariant.withValues(alpha: 0.9),
                  ),
                ),
                child: Theme(
                  data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    leading: CircleAvatar(
                      radius: 17,
                      backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                      child: Icon(item.icon, color: AppColors.primary, size: 18),
                    ),
                    title: Text(
                      item.question,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      item.category,
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF6B7280)),
                    ),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    children: [
                      Text(
                        item.answer,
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
            ),
        ],
      ),
    );
  }
}
