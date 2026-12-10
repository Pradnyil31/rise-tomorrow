import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../config/theme.dart';
import '../../providers/tasks_provider.dart';
import '../../widgets/tasks/task_card.dart';

class TasksScreen extends ConsumerWidget {
  const TasksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasksAsync = ref.watch(tasksProvider);
    final filter = ref.watch(taskFilterProvider);
    final notifier = ref.read(tasksProvider.notifier);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final allTasks = tasksAsync.valueOrNull ?? [];
    final pendingCount = allTasks.where((t) => !t.isCompleted).length;
    final doneCount = allTasks.where((t) => t.isCompleted).length;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // ─── Header ───────────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Tasks',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$pendingCount pending • $doneCount done',
                        style: const TextStyle(color: Color(0xFF6B7280), fontSize: 13),
                      ),
                    ],
                  ),
                  const Spacer(),
                  ElevatedButton.icon(
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      context.go('/tasks/add');
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('New Task',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),

            // ─── Tactile Filter Pills ─────────────────────────────────────────
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Row(
                children: TaskFilter.values.map((f) {
                  final labels = {
                    TaskFilter.all: 'All',
                    TaskFilter.today: 'Today',
                    TaskFilter.highPriority: 'High',
                    TaskFilter.overdue: 'Overdue',
                    TaskFilter.completed: 'Done',
                  };
                  final isSelected = filter == f;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref.read(taskFilterProvider.notifier).state = f;
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primary
                              : (isDark ? AppColors.surfaceDark : AppColors.surface),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : (isDark
                                    ? AppColors.surfaceVariantDark
                                    : AppColors.surfaceVariant),
                          ),
                        ),
                        child: Text(
                          labels[f]!,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected
                                ? Colors.white
                                : const Color(0xFF6B7280),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),

            // ─── Task List ────────────────────────────────────────────────────
            Expanded(
              child: tasksAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error: $e')),
                data: (_) {
                  final tasks = notifier.filtered;
                  if (tasks.isEmpty) {
                    return _EmptyTasks(
                      filter: filter,
                      isDark: isDark,
                      onAdd: () => context.go('/tasks/add'),
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.only(top: 4, bottom: 24),
                    physics: const BouncingScrollPhysics(),
                    itemCount: tasks.length,
                    itemBuilder: (ctx, i) => TaskCard(
                      task: tasks[i],
                      onComplete: () {
                        HapticFeedback.lightImpact();
                        notifier.completeTask(tasks[i].id);
                      },
                      onDelete: () {
                        HapticFeedback.mediumImpact();
                        notifier.deleteTask(tasks[i].id);
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyTasks extends StatelessWidget {
  final TaskFilter filter;
  final bool isDark;
  final VoidCallback onAdd;

  const _EmptyTasks({
    required this.filter,
    required this.isDark,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final messages = {
      TaskFilter.all: ('No tasks yet', 'Create your first task to start organizing your day.'),
      TaskFilter.today: ('Nothing due today', 'Enjoy your day or add a focus task.'),
      TaskFilter.highPriority: ('No high-priority tasks', 'Your urgent queue is clear.'),
      TaskFilter.overdue: ('No overdue tasks', 'You are right on schedule.'),
      TaskFilter.completed: ('No completed tasks yet', 'Finish a task to see it here.'),
    };
    final (title, subtitle) = messages[filter]!;

    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 28),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceDark : AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isDark
                ? AppColors.surfaceVariantDark.withValues(alpha: 0.8)
                : AppColors.surfaceVariant.withValues(alpha: 0.9),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: AppColors.primary.withValues(alpha: 0.12),
              child: const Icon(Icons.task_alt_rounded, color: AppColors.primary, size: 28),
            ),
            const SizedBox(height: 14),
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF6B7280), fontSize: 13, height: 1.4),
            ),
            if (filter == TaskFilter.all || filter == TaskFilter.today) ...[
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: onAdd,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add Task'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
