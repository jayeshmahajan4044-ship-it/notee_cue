import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/notee_card.dart';
import '../../data/services/cue_deck_store.dart';
import '../providers/glance_connection_provider.dart';

Future<void> showCueDeckModal(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const _CueDeckSheet(),
  );
}

class _CueDeckSheet extends StatefulWidget {
  const _CueDeckSheet();

  @override
  State<_CueDeckSheet> createState() => _CueDeckSheetState();
}

class _CueDeckSheetState extends State<_CueDeckSheet> {
  final _store = CueDeckStore();
  final _titleController = TextEditingController();
  final _itemController = TextEditingController();

  Timer? _titleDebounce;
  CueDeckData _deck = const CueDeckData();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _titleDebounce?.cancel();
    _titleController.dispose();
    _itemController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final loaded = await _store.load();
    if (!mounted) return;
    _titleController.text = loaded.title;
    setState(() {
      _deck = loaded;
      _loading = false;
    });
    final glance = context.read<GlanceConnectionProvider>();
    await glance.pushCueDeck(
      title: loaded.title,
      items: loaded.toGlanceCards(),
    );
  }

  Future<void> _persistAndSync(CueDeckData next) async {
    setState(() => _deck = next);
    await _store.save(next);
    if (!mounted) return;
    final glance = context.read<GlanceConnectionProvider>();
    await glance.pushCueDeck(
      title: next.title,
      items: next.toGlanceCards(),
    );
  }

  void _addItem() {
    final raw = _itemController.text.trim();
    if (raw.isEmpty) return;

    // Support adding multiple items separated by commas or newlines at once
    final parts = raw
        .split(RegExp(r'[\n,]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) return;

    final nowMs = DateTime.now().microsecondsSinceEpoch;
    final added = List.generate(
      parts.length,
      (i) => CueDeckItem(id: '${nowMs}_$i', text: parts[i]),
    );

    _itemController.clear();
    _persistAndSync(
      CueDeckData(
        title: _titleController.text.trim(),
        items: [..._deck.items, ...added],
      ),
    );
  }

  void _toggleItem(String id) {
    final updated = _deck.items
        .map((item) => item.id == id ? item.copyWith(done: !item.done) : item)
        .toList();
    _persistAndSync(CueDeckData(title: _deck.title, items: updated));
  }

  void _removeItem(String id) {
    final updated = _deck.items.where((item) => item.id != id).toList();
    _persistAndSync(CueDeckData(title: _deck.title, items: updated));
  }

  void _clearCompleted() {
    final updated = _deck.items.where((item) => !item.done).toList();
    _persistAndSync(CueDeckData(title: _deck.title, items: updated));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    final glance = context.watch<GlanceConnectionProvider>();
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final hasDone = _deck.items.any((i) => i.done);

    return Container(
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadii.dialog),
        ),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screenHorizontal,
          AppSpacing.s12,
          AppSpacing.screenHorizontal,
          AppSpacing.s24 + bottomInset,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.border,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s16),
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: colors.primaryAccent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    LucideIcons.layers,
                    size: 18,
                    color: colors.onPrimaryAccent,
                  ),
                ),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cue Deck',
                        style: context.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        glance.isConnected
                            ? 'Synced live to your device'
                            : 'Checklists & steps for your device',
                        style: context.textTheme.bodySmall?.copyWith(
                          color: glance.isConnected
                              ? colors.success
                              : colors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
                if (glance.isSupported && !glance.isConnected)
                  FilledButton.icon(
                    onPressed: () async {
                      final ok = await glance.connectDevice();
                      if (ok && mounted) {
                        await glance.pushCueDeck(
                          title: _deck.title,
                          items: _deck.toGlanceCards(),
                        );
                      }
                    },
                    icon: const Icon(LucideIcons.bluetooth, size: 14),
                    label: const Text('Connect'),
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.primaryAccent,
                      foregroundColor: colors.onPrimaryAccent,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      textStyle: context.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: 'Close',
                  icon: const Icon(LucideIcons.x, size: 18),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s16),
            TextField(
              controller: _titleController,
              textCapitalization: TextCapitalization.words,
              style: context.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              decoration: const InputDecoration(
                labelText: 'Deck name (optional)',
                hintText: 'Groceries, Steps, Packing...',
              ),
              onChanged: (val) {
                final trimmed = val.trim();
                _titleDebounce?.cancel();
                _titleDebounce = Timer(
                  const Duration(milliseconds: 350),
                  () {
                    if (!mounted) return;
                    _persistAndSync(
                      CueDeckData(title: trimmed, items: _deck.items),
                    );
                  },
                );
              },
            ),
            const SizedBox(height: AppSpacing.s12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _itemController,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _addItem(),
                    decoration: const InputDecoration(
                      hintText: 'Add a step or item (e.g. Milk, Bread)...',
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.s8),
                IconButton.filled(
                  onPressed: _addItem,
                  tooltip: 'Add item',
                  style: IconButton.styleFrom(
                    backgroundColor: colors.primaryAccent,
                    foregroundColor: colors.onPrimaryAccent,
                    minimumSize: const Size(48, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.input),
                    ),
                  ),
                  icon: const Icon(LucideIcons.plus, size: 20),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s16),
            if (_loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.s24),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_deck.items.isEmpty)
              NoteeCard(
                padding: const EdgeInsets.all(AppSpacing.s20),
                backgroundColor: colors.secondarySurface,
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.listChecks,
                      size: 20,
                      color: colors.secondaryText,
                    ),
                    const SizedBox(width: AppSpacing.s12),
                    Expanded(
                      child: Text(
                        'Add steps or shopping items above. Your top 3 unchecked items stay ready on your device without your phone.',
                        style: context.textTheme.bodySmall?.copyWith(
                          color: colors.secondaryText,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Items (${_deck.items.where((i) => !i.done).length} left)',
                    style: context.textTheme.labelLarge?.copyWith(
                      color: colors.secondaryText,
                    ),
                  ),
                  if (hasDone)
                    TextButton(
                      onPressed: _clearCompleted,
                      child: const Text('Clear checked'),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.s8),
              NoteeCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < _deck.items.length; i++) ...[
                      _CueDeckItemRow(
                        item: _deck.items[i],
                        onToggle: () => _toggleItem(_deck.items[i].id),
                        onDelete: () => _removeItem(_deck.items[i].id),
                      ),
                      if (i < _deck.items.length - 1) const Divider(height: 1),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CueDeckItemRow extends StatelessWidget {
  const _CueDeckItemRow({
    required this.item,
    required this.onToggle,
    required this.onDelete,
  });

  final CueDeckItem item;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;

    return InkWell(
      onTap: onToggle,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s16,
          vertical: AppSpacing.s12,
        ),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: item.done ? colors.primaryAccent : Colors.transparent,
                border: Border.all(
                  color: item.done ? colors.primaryAccent : colors.secondaryText,
                  width: 1.7,
                ),
              ),
              child: item.done
                  ? Icon(
                      LucideIcons.check,
                      size: 13,
                      color: colors.onPrimaryAccent,
                    )
                  : null,
            ),
            const SizedBox(width: AppSpacing.s12),
            Expanded(
              child: Text(
                item.text,
                style: context.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: item.done ? colors.secondaryText : colors.primaryText,
                  decoration: item.done ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
            IconButton(
              onPressed: onDelete,
              tooltip: 'Remove',
              icon: Icon(
                LucideIcons.x,
                size: 16,
                color: colors.secondaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
