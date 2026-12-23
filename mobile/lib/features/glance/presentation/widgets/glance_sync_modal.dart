import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/notee_card.dart';
import '../../../tasks/data/models/task_model.dart';
import '../providers/glance_connection_provider.dart';
import 'pocketpal_oled_preview.dart';

Future<void> showGlanceSyncModal(
  BuildContext context, {
  TaskModel? task,
  List<TaskModel>? allTasks,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _GlanceSyncSheet(
      task: task,
      allTasks: allTasks,
    ),
  );
}

class _GlanceSyncSheet extends StatefulWidget {
  const _GlanceSyncSheet({
    this.task,
    this.allTasks,
  });

  final TaskModel? task;
  final List<TaskModel>? allTasks;

  @override
  State<_GlanceSyncSheet> createState() => _GlanceSyncSheetState();
}

class _GlanceSyncSheetState extends State<_GlanceSyncSheet> {
  int _cardIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final glance = context.read<GlanceConnectionProvider>();
      if (widget.task != null) {
        glance.focusTask(widget.task!);
      } else if (widget.allTasks != null) {
        glance.syncFromTasks(widget.allTasks!);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    final glance = context.watch<GlanceConnectionProvider>();
    final subtitleParts = [
      ?glance.focusTaskTitle,
      ?glance.urgencyReason,
    ];
    final subtitle = subtitleParts.isNotEmpty
        ? subtitleParts.join(' • ')
        : 'Live Companion Display';

    return Container(
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadii.dialog),
        ),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenHorizontal,
          AppSpacing.s12,
          AppSpacing.screenHorizontal,
          AppSpacing.s24,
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
                    LucideIcons.cpu,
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
                        'Notee Glance',
                        style: context.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: colors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.s8),
                _ConnectionStatusPill(
                  isSupported: glance.isSupported,
                  isConnected: glance.isConnected,
                  isSyncing: glance.isSyncing,
                  onConnect: glance.connectDevice,
                  onDisconnect: glance.disconnectDevice,
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: 'Close',
                  icon: const Icon(LucideIcons.x, size: 18),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s20),
            PocketPalOledPreview(
              cards: glance.currentCards,
              headerTitle: glance.headerTitle,
              cardIndex: _cardIndex,
              onTap: () => setState(() => _cardIndex = (_cardIndex + 1) % 3),
            ),
            if (!glance.isSupported && glance.unsupportedReason != null) ...[
              const SizedBox(height: AppSpacing.s16),
              NoteeCard(
                padding: const EdgeInsets.all(AppSpacing.s12),
                backgroundColor: colors.secondarySurface,
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.info,
                      size: 16,
                      color: colors.secondaryAccent,
                    ),
                    const SizedBox(width: AppSpacing.s8),
                    Expanded(
                      child: Text(
                        glance.unsupportedReason!,
                        style: context.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (glance.isError && glance.statusMessage != null) ...[
              const SizedBox(height: AppSpacing.s12),
              NoteeCard(
                padding: const EdgeInsets.all(AppSpacing.s12),
                backgroundColor: colors.error.withValues(alpha: 0.12),
                borderColor: colors.error,
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.triangleAlert,
                      size: 16,
                      color: colors.error,
                    ),
                    const SizedBox(width: AppSpacing.s8),
                    Expanded(
                      child: Text(
                        glance.statusMessage!,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: colors.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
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

class _ConnectionStatusPill extends StatelessWidget {
  const _ConnectionStatusPill({
    required this.isSupported,
    required this.isConnected,
    required this.isSyncing,
    required this.onConnect,
    required this.onDisconnect,
  });

  final bool isSupported;
  final bool isConnected;
  final bool isSyncing;
  final VoidCallback onConnect;
  final VoidCallback onDisconnect;

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;

    if (!isSupported) {
      return const SizedBox.shrink();
    }

    if (isConnected) {
      return InkWell(
        onTap: onDisconnect,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: colors.success.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(AppRadii.pill),
            border: Border.all(color: colors.success.withValues(alpha: 0.4)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: colors.success,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                isSyncing ? 'Syncing' : 'Connected',
                style: context.textTheme.labelSmall?.copyWith(
                  color: colors.success,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return FilledButton.icon(
      onPressed: onConnect,
      icon: const Icon(LucideIcons.usb, size: 14),
      label: const Text('Connect'),
      style: FilledButton.styleFrom(
        backgroundColor: colors.primaryAccent,
        foregroundColor: colors.onPrimaryAccent,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: context.textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
