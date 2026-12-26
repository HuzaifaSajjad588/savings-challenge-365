import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/providers/challenge_provider.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/have_amount_sheet.dart';
import '../../widgets/saving_sheets.dart';

enum _TileFilter { all, pending, done }

class TilesScreen extends ConsumerStatefulWidget {
  const TilesScreen({super.key});

  @override
  ConsumerState<TilesScreen> createState() => _TilesScreenState();
}

class _TilesScreenState extends ConsumerState<TilesScreen> {
  _TileFilter _filter = _TileFilter.all;
  String _searchQuery = '';
  bool _multiSelect = false;
  final Set<int> _selected = {};
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggleSelection(int amount) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_selected.contains(amount)) {
        _selected.remove(amount);
      } else {
        _selected.add(amount);
      }
    });
  }

  void _exitMultiSelect() {
    setState(() {
      _multiSelect = false;
      _selected.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(challengeProvider);
    final colors = context.appColors;

    // Build filtered list of tile amounts 1..maxAmount.
    final amounts = <int>[];
    final query = _searchQuery.trim();
    for (int i = 1; i <= state.config.maxAmount; i++) {
      final isDone = state.isDone(i);
      if (_filter == _TileFilter.pending && isDone) continue;
      if (_filter == _TileFilter.done && !isDone) continue;
      if (query.isNotEmpty && !i.toString().contains(query)) continue;
      amounts.add(i);
    }

    final selectedSum = _selected.fold<int>(0, (s, a) => s + a);

    return Column(
      children: [
        // Search & filter header
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        hintText: 'Search amount (e.g. 150)',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        suffixIcon: query.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                      ),
                      onChanged: (v) => setState(() => _searchQuery = v),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    tooltip: 'I have Rs X',
                    onPressed: () => showHaveAmountSheet(context, ref),
                    icon: const Icon(Icons.auto_awesome_outlined, size: 20),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() {
                        _multiSelect = !_multiSelect;
                        _selected.clear();
                      });
                    },
                    icon: Icon(
                      _multiSelect
                          ? Icons.close_rounded
                          : Icons.checklist_rounded,
                      size: 18,
                    ),
                    label: Text(_multiSelect ? 'Cancel' : 'Select'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _FilterChip(
                    label: 'All (${state.config.maxAmount})',
                    selected: _filter == _TileFilter.all,
                    onTap: () => setState(() => _filter = _TileFilter.all),
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label:
                        'Pending (${state.config.maxAmount - state.tilesDoneCount})',
                    selected: _filter == _TileFilter.pending,
                    onTap: () => setState(() => _filter = _TileFilter.pending),
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'Done (${state.tilesDoneCount})',
                    selected: _filter == _TileFilter.done,
                    onTap: () => setState(() => _filter = _TileFilter.done),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Grid of tiles
        Expanded(
          child: amounts.isEmpty
              ? const EmptyStateView(
                  icon: Icons.filter_list_off_rounded,
                  title: 'No matching tiles',
                  subtitle: 'Try clearing your search or switching filters.',
                )
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 82,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 1.08,
                  ),
                  itemCount: amounts.length,
                  itemBuilder: (context, index) {
                    final amount = amounts[index];
                    final entry = state.entriesByAmount[amount];
                    final isDone = entry != null;
                    final isSelected = _selected.contains(amount);

                    return _SavingTile(
                      amount: amount,
                      isDone: isDone,
                      isSelected: isSelected,
                      onTap: () {
                        if (_multiSelect) {
                          if (!isDone) _toggleSelection(amount);
                          return;
                        }
                        if (isDone) {
                          showEntryDetailSheet(context, ref, entry);
                        } else {
                          showMarkTilesSheet(
                            context,
                            ref,
                            amounts: [amount],
                          );
                        }
                      },
                      onLongPress: isDone
                          ? null
                          : () {
                              if (!_multiSelect) {
                                setState(() => _multiSelect = true);
                              }
                              _toggleSelection(amount);
                            },
                    );
                  },
                ),
        ),

        // Multi-select confirmation bar
        if (_multiSelect)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border(top: BorderSide(color: colors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${_selected.length} selected',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      Text(
                        'Total: ${AppFormatters.formatRupees(selectedSum)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                FilledButton(
                  onPressed: _selected.isEmpty
                      ? null
                      : () async {
                          final picked = _selected.toList()..sort();
                          final saved = await showMarkTilesSheet(
                            context,
                            ref,
                            amounts: picked,
                          );
                          if (saved && mounted) {
                            _exitMultiSelect();
                          }
                        },
                  child: Text('Mark ${_selected.length}'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: BoxDecoration(
            color: selected
                ? colors.accent.withValues(alpha: 0.14)
                : colors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? colors.accent : colors.border,
              width: 1,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: selected ? colors.accent : colors.mainText,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
          ),
        ),
      ),
    );
  }
}

class _SavingTile extends StatelessWidget {
  const _SavingTile({
    required this.amount,
    required this.isDone,
    required this.isSelected,
    required this.onTap,
    this.onLongPress,
  });

  final int amount;
  final bool isDone;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final bgColor = isDone
        ? colors.accent
        : isSelected
            ? colors.accent.withValues(alpha: 0.16)
            : colors.surface;
    final borderColor = isDone || isSelected ? colors.accent : colors.border;

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: borderColor,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        padding: const EdgeInsets.all(6),
        child: Stack(
          children: [
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$amount',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: isDone ? Colors.white : colors.mainText,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ),
            if (isDone)
              const Positioned(
                top: 0,
                right: 0,
                child: Icon(
                  Icons.check_rounded,
                  size: 13,
                  color: Colors.white,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
