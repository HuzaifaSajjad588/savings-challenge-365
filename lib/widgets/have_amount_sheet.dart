import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/formatters.dart';
import '../core/utils/tile_matcher.dart';
import '../data/providers/challenge_provider.dart';
import 'saving_sheets.dart';

/// Opens the "I have Rs X" sheet that suggests the fewest unmarked tiles
/// summing to X (or closest below X), lets the user edit the selection, and marks them together.
Future<void> showHaveAmountSheet(BuildContext context, WidgetRef ref) async {
  final selectedAmounts = await showModalBottomSheet<List<int>>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _HaveAmountSheetContent(),
  );

  if (selectedAmounts != null && selectedAmounts.isNotEmpty && context.mounted) {
    await showMarkTilesSheet(context, ref, amounts: selectedAmounts);
  }
}

class _HaveAmountSheetContent extends ConsumerStatefulWidget {
  const _HaveAmountSheetContent();

  @override
  ConsumerState<_HaveAmountSheetContent> createState() =>
      _HaveAmountSheetContentState();
}

class _HaveAmountSheetContentState
    extends ConsumerState<_HaveAmountSheetContent> {
  final TextEditingController _amountController = TextEditingController();
  Timer? _debounce;
  int _targetAmount = 0;
  List<int> _selected = [];

  @override
  void dispose() {
    _debounce?.cancel();
    _amountController.dispose();
    super.dispose();
  }

  void _onAmountChanged(String raw) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      final parsed = int.tryParse(raw.trim()) ?? 0;
      final pending = ref.read(challengeProvider).pendingAmounts;
      final suggested = TileMatcher.suggestTiles(
        pendingAmounts: pending,
        targetAmount: parsed,
      );
      setState(() {
        _targetAmount = parsed;
        _selected = suggested;
      });
    });
  }

  Future<void> _addManualTile(List<int> pending) async {
    final available = pending.where((a) => !_selected.contains(a)).toList();
    if (available.isEmpty) return;

    final controller = TextEditingController();
    String? errorText;
    final state = ref.read(challengeProvider);

    final picked = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Add tile to selection'),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Pending tile (1–${state.config.maxAmount})',
              prefixText: 'Rs ',
              errorText: errorText,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final val = int.tryParse(controller.text.trim());
                if (val == null || val < 1 || val > state.config.maxAmount) {
                  setDialogState(() {
                    errorText = 'Enter 1 to ${state.config.maxAmount}';
                  });
                  return;
                }
                if (state.isDone(val)) {
                  setDialogState(() => errorText = 'Rs $val is already saved');
                  return;
                }
                if (_selected.contains(val)) {
                  setDialogState(() => errorText = 'Rs $val is already selected');
                  return;
                }
                Navigator.of(dialogContext).pop(val);
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();

    if (picked != null && mounted) {
      setState(() {
        _selected = [..._selected, picked]..sort();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(challengeProvider);
    final colors = context.appColors;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final currentSum = _selected.fold<int>(0, (s, a) => s + a);
    final diff = _targetAmount - currentSum;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'I have Rs X',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Enter what you have on hand and we\'ll pick the fewest unmarked tiles.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Amount you have',
                prefixText: 'Rs ',
                hintText: 'e.g. 500',
              ),
              onChanged: _onAmountChanged,
            ),
            const SizedBox(height: 16),
            if (_targetAmount > 0) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _selected.isEmpty
                          ? 'No matching pending tiles'
                          : 'Suggested (${_selected.length} ${_selected.length == 1 ? 'tile' : 'tiles'}) • ${AppFormatters.formatRupees(currentSum)}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _addManualTile(state.pendingAmounts),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add tile'),
                  ),
                ],
              ),
              if (_selected.isNotEmpty) ...[
                Text(
                  diff == 0
                      ? 'Exact match'
                      : diff > 0
                          ? '${AppFormatters.formatRupees(diff)} below Rs $_targetAmount'
                          : '${AppFormatters.formatRupees(diff.abs())} above Rs $_targetAmount',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: diff == 0 ? colors.accent : colors.mutedText,
                      ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _selected.map((tile) {
                    return InputChip(
                      label: Text('Rs $tile'),
                      onDeleted: () {
                        setState(() {
                          _selected =
                              _selected.where((t) => t != tile).toList();
                        });
                      },
                      deleteIconColor: colors.mutedText,
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 18),
            ],
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: _selected.isEmpty
                        ? null
                        : () => Navigator.of(context).pop(_selected),
                    child: Text(
                      _selected.isEmpty
                          ? 'Mark tiles'
                          : 'Continue (${AppFormatters.formatRupees(currentSum)})',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
