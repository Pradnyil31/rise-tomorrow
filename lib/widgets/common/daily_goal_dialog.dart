import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../config/theme.dart';
import '../../providers/settings_provider.dart';

Future<void> showDailyFocusGoalDialog(
  BuildContext context,
  WidgetRef ref,
  int currentGoalMinutes,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _DailyGoalDialog(
      ref: ref,
      currentGoalMinutes: currentGoalMinutes,
    ),
  );
}

class _DailyGoalDialog extends StatefulWidget {
  final WidgetRef ref;
  final int currentGoalMinutes;

  const _DailyGoalDialog({
    required this.ref,
    required this.currentGoalMinutes,
  });

  @override
  State<_DailyGoalDialog> createState() => _DailyGoalDialogState();
}

class _DailyGoalDialogState extends State<_DailyGoalDialog> {
  late final TextEditingController _ctrl;
  bool _isHours = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.currentGoalMinutes.toString());
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final raw = int.tryParse(_ctrl.text.trim()) ?? 0;
    final totalMins = _isHours ? raw * 60 : raw;

    return AlertDialog(
      title: const Text('Daily Focus Goal'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter how much total focus time you want to aim for each day.',
              style: TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _ctrl,
              keyboardType: TextInputType.number,
              autofocus: true,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (_) => setState(() => _errorText = null),
              decoration: InputDecoration(
                labelText: _isHours ? 'Hours' : 'Minutes',
                hintText: _isHours ? 'e.g. 5' : 'e.g. 60',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                errorText: _errorText,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                ChoiceChip(
                  label: const Text('Minutes'),
                  selected: !_isHours,
                  selectedColor: AppColors.primary,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: !_isHours ? Colors.white : null,
                  ),
                  onSelected: (_) {
                    HapticFeedback.selectionClick();
                    setState(() {
                      if (_isHours) {
                        final v = int.tryParse(_ctrl.text.trim());
                        if (v != null && v > 0) _ctrl.text = (v * 60).toString();
                        _isHours = false;
                        _errorText = null;
                      }
                    });
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Hours'),
                  selected: _isHours,
                  selectedColor: AppColors.primary,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: _isHours ? Colors.white : null,
                  ),
                  onSelected: (_) {
                    HapticFeedback.selectionClick();
                    setState(() {
                      if (!_isHours) {
                        final v = int.tryParse(_ctrl.text.trim());
                        if (v != null && v >= 60) {
                          _ctrl.text = (v ~/ 60).toString();
                        } else {
                          _ctrl.text = '1';
                        }
                        _isHours = true;
                        _errorText = null;
                      }
                    });
                  },
                ),
              ],
            ),
            if (totalMins > 0 && totalMins <= 1440) ...[
              const SizedBox(height: 10),
              Text(
                'Goal: $totalMins minutes / day',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            final val = int.tryParse(_ctrl.text.trim());
            if (val == null || val <= 0) {
              setState(() => _errorText = 'Enter a valid number');
              return;
            }
            final mins = _isHours ? val * 60 : val;
            if (mins > 1440) {
              setState(() => _errorText = 'Max 24 hours (1440 min)');
              return;
            }
            HapticFeedback.lightImpact();
            widget.ref.read(settingsProvider.notifier).setDailyFocusGoal(mins);
            Navigator.pop(context);
          },
          child: const Text('Save Goal'),
        ),
      ],
    );
  }
}
