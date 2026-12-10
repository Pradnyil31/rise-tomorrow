import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../config/theme.dart';
import '../../providers/tasks_provider.dart';
import '../../models/task.dart';
import '../../utils/extensions.dart';
import '../../utils/validators.dart';

class AddTaskScreen extends ConsumerStatefulWidget {
  const AddTaskScreen({super.key});

  @override
  ConsumerState<AddTaskScreen> createState() => _AddTaskScreenState();
}

class _AddTaskScreenState extends ConsumerState<AddTaskScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _tagCtrl = TextEditingController();
  Priority _priority = Priority.medium;
  DateTime? _dueDate;
  final List<String> _tags = [];
  final List<_SubtaskInput> _subtasks = [];
  bool _loading = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _tagCtrl.dispose();
    for (final s in _subtasks) {
      s.ctrl.dispose();
    }
    super.dispose();
  }

  void _addTag() {
    final tag = _tagCtrl.text.trim();
    if (tag.isNotEmpty && !_tags.contains(tag)) {
      HapticFeedback.selectionClick();
      setState(() {
        _tags.add(tag);
        _tagCtrl.clear();
      });
    }
  }

  void _addSubtask() {
    HapticFeedback.selectionClick();
    setState(() => _subtasks.add(_SubtaskInput(TextEditingController())));
  }

  void _setQuickDue(DateTime dt) {
    HapticFeedback.selectionClick();
    setState(() => _dueDate = dt);
  }

  Future<void> _pickDate() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (pickedDate != null) {
      if (!mounted) return;
      final pickedTime = await showTimePicker(
        context: context,
        initialTime: const TimeOfDay(hour: 9, minute: 0),
      );
      if (pickedTime != null) {
        setState(() {
          _dueDate = DateTime(
            pickedDate.year,
            pickedDate.month,
            pickedDate.day,
            pickedTime.hour,
            pickedTime.minute,
          );
        });
      }
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    HapticFeedback.lightImpact();
    setState(() => _loading = true);

    final subtasks = _subtasks
        .where((s) => s.ctrl.text.trim().isNotEmpty)
        .map((s) => Subtask(title: s.ctrl.text.trim()))
        .toList();

    await ref.read(tasksProvider.notifier).addTask(
          title: _titleCtrl.text.trim(),
          description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
          dueDate: _dueDate,
          priority: _priority,
          tags: _tags,
          subtasks: subtasks,
        );

    if (mounted) {
      context.go('/tasks');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Task created! ✅'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final now = DateTime.now();
    final todayEvening = DateTime(now.year, now.month, now.day, 18, 0);
    final tomorrowMorning = DateTime(now.year, now.month, now.day + 1, 9, 0);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // ─── Header ───────────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 16, 6),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => context.go('/tasks'),
                  ),
                  const SizedBox(width: 4),
                  const Text(
                    'New Task',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: _loading ? null : _save,
                    child: _loading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text(
                            'Save',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: AppColors.primary,
                            ),
                          ),
                  ),
                ],
              ),
            ),

            // ─── Form Body ────────────────────────────────────────────────────
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                  physics: const BouncingScrollPhysics(),
                  children: [
                    // Card 1: Title & Description
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: _formCardDecoration(isDark),
                      child: Column(
                        children: [
                          TextFormField(
                            controller: _titleCtrl,
                            maxLength: 100,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: InputDecoration(
                              labelText: 'Task Title *',
                              hintText: 'What do you want to accomplish?',
                              prefixIcon: const Icon(Icons.task_alt_rounded),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            validator: Validators.taskTitle,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _descCtrl,
                            maxLines: 3,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: InputDecoration(
                              labelText: 'Notes (optional)',
                              hintText: 'Add context or links...',
                              alignLabelWithHint: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Card 2: Priority & Due Date
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: _formCardDecoration(isDark),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Priority',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: Priority.values.map((p) {
                              final selected = _priority == p;
                              return Expanded(
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    right: p == Priority.values.last ? 0 : 8,
                                  ),
                                  child: GestureDetector(
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      setState(() => _priority = p);
                                    },
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 180),
                                      padding: const EdgeInsets.symmetric(vertical: 10),
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? p.color.withValues(alpha: 0.14)
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: selected
                                              ? p.color
                                              : (isDark
                                                  ? AppColors.surfaceVariantDark
                                                  : AppColors.surfaceVariant),
                                          width: selected ? 1.8 : 1,
                                        ),
                                      ),
                                      child: Column(
                                        children: [
                                          Icon(p.icon, color: p.color, size: 19),
                                          const SizedBox(height: 4),
                                          Text(
                                            p.label,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: p.color,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),

                          const SizedBox(height: 18),

                          const Text(
                            'Due Date',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (todayEvening.isAfter(now))
                                _DueQuickChip(
                                  label: 'Today 6 PM',
                                  selected: _dueDate == todayEvening,
                                  onTap: () => _setQuickDue(todayEvening),
                                ),
                              _DueQuickChip(
                                label: 'Tomorrow 9 AM',
                                selected: _dueDate == tomorrowMorning,
                                onTap: () => _setQuickDue(tomorrowMorning),
                              ),
                              _DueQuickChip(
                                label: _dueDate == null
                                    ? 'Pick Date'
                                    : DateFormat('MMM d, h:mm a').format(_dueDate!),
                                selected: _dueDate != null &&
                                    _dueDate != todayEvening &&
                                    _dueDate != tomorrowMorning,
                                onTap: _pickDate,
                              ),
                              if (_dueDate != null)
                                ActionChip(
                                  label: const Text('Clear', style: TextStyle(fontSize: 12)),
                                  onPressed: () => setState(() => _dueDate = null),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Card 3: Tags & Subtasks
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: _formCardDecoration(isDark),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Tags',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _tagCtrl,
                                  decoration: InputDecoration(
                                    hintText: 'Add a tag (e.g. Study, Work)',
                                    isDense: true,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  onFieldSubmitted: (_) => _addTag(),
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton(
                                icon: const Icon(Icons.add_circle_rounded,
                                    color: AppColors.primary, size: 28),
                                onPressed: _addTag,
                              ),
                            ],
                          ),
                          if (_tags.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              children: _tags
                                  .map((t) => Chip(
                                        label: Text(t, style: const TextStyle(fontSize: 12)),
                                        onDeleted: () => setState(() => _tags.remove(t)),
                                        deleteIconColor: AppColors.primary,
                                      ))
                                  .toList(),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Subtasks',
                                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                              ),
                              TextButton.icon(
                                onPressed: _addSubtask,
                                icon: const Icon(Icons.add_rounded, size: 18),
                                label: const Text('Add'),
                              ),
                            ],
                          ),
                          ..._subtasks.asMap().entries.map(
                                (e) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: TextFormField(
                                          controller: e.value.ctrl,
                                          decoration: InputDecoration(
                                            hintText: 'Subtask ${e.key + 1}',
                                            isDense: true,
                                            border: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.remove_circle_outline_rounded,
                                            color: AppColors.error, size: 20),
                                        onPressed: () {
                                          e.value.ctrl.dispose();
                                          setState(() => _subtasks.removeAt(e.key));
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 22),

                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _loading ? null : _save,
                        child: _loading
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Create Task',
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

BoxDecoration _formCardDecoration(bool isDark) {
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

class _DueQuickChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _DueQuickChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? Colors.white : null,
        ),
      ),
      selected: selected,
      selectedColor: AppColors.primary,
      onSelected: (_) => onTap(),
    );
  }
}

class _SubtaskInput {
  final TextEditingController ctrl;
  _SubtaskInput(this.ctrl);
}
