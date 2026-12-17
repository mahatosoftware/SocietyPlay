import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:societyplay/core/theme/app_theme.dart';
import 'package:societyplay/core/widgets/app_widgets.dart';
import 'package:societyplay/data/models/equipment_circulation_models.dart';
import 'package:societyplay/data/services/equipment_circulation_engine.dart';

String formatCirculationDateTime(DateTime? dt) {
  if (dt == null) return '—';
  return DateFormat('dd MMM yyyy, hh:mm a').format(dt.toLocal());
}

String formatCirculationDate(DateTime? dt) {
  if (dt == null) return '—';
  return DateFormat('dd MMM yyyy').format(dt.toLocal());
}

({Color color, Color bg, Color text}) statusColors(
  BuildContext context,
  TrackedEquipmentStatus status, {
  bool isOverdue = false,
}) {
  final palette = context.palette;
  if (isOverdue) {
    return (
      color: palette.danger,
      bg: palette.dangerPastel,
      text: palette.dangerText,
    );
  }
  switch (status) {
    case TrackedEquipmentStatus.available:
      return (
        color: palette.green,
        bg: palette.greenPastel,
        text: palette.greenText,
      );
    case TrackedEquipmentStatus.issued:
    case TrackedEquipmentStatus.inUse:
      return (
        color: palette.blue,
        bg: palette.bluePastel,
        text: palette.blueText,
      );
    case TrackedEquipmentStatus.keptOvernight:
      return (
        color: palette.purple,
        bg: palette.purplePastel,
        text: palette.purpleText,
      );
    case TrackedEquipmentStatus.pendingTransfer:
    case TrackedEquipmentStatus.maintenance:
      return (
        color: palette.orange,
        bg: palette.orangePastel,
        text: palette.orangeText,
      );
    case TrackedEquipmentStatus.missing:
      return (
        color: palette.danger,
        bg: palette.dangerPastel,
        text: palette.dangerText,
      );
    case TrackedEquipmentStatus.retired:
      return (
        color: Theme.of(context).colorScheme.outline,
        bg: Theme.of(context).colorScheme.surfaceContainerHighest,
        text: Theme.of(context).colorScheme.onSurfaceVariant,
      );
  }
}

class TrackedEquipmentStatusBadge extends StatelessWidget {
  const TrackedEquipmentStatusBadge({
    super.key,
    required this.item,
  });

  final TrackedEquipmentItem item;

  @override
  Widget build(BuildContext context) {
    final overdue = EquipmentCirculationEngine.isItemOverdue(item);
    final colors = statusColors(context, item.status, isOverdue: overdue);
    final label = overdue ? 'OVERDUE' : item.status.label.toUpperCase();
    return StatusChip(
      label: label,
      color: colors.color,
      backgroundColor: colors.bg,
      textColor: colors.text,
    );
  }
}

class TrackedEquipmentItemCard extends StatelessWidget {
  const TrackedEquipmentItemCard({
    super.key,
    required this.item,
    required this.onTap,
    this.trailing,
  });

  final TrackedEquipmentItem item;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final overdue = EquipmentCirculationEngine.isItemOverdue(item);
    final custodianText = item.currentCustodianName != null &&
            item.currentCustodianName!.isNotEmpty
        ? 'Custodian: ${item.currentCustodianName}'
        : item.currentLocationType.label;

    return SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      onTap: onTap,
      child: Row(
        children: [
          TintedIconBadge(
            icon: item.isRetired
                ? Icons.archive_outlined
                : Icons.sports_tennis_rounded,
            color: overdue
                ? palette.dangerText
                : (item.isRetired ? Theme.of(context).colorScheme.onSurfaceVariant : palette.tealText),
            backgroundColor: overdue
                ? palette.dangerPastel
                : (item.isRetired
                    ? Theme.of(context).colorScheme.surfaceContainerHighest
                    : palette.tealPastel),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${item.itemNumber} • ${item.name}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${item.categoryName.isNotEmpty ? item.categoryName : "Uncategorized"} • $custodianText',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                if (item.expectedReturnAt != null && !item.isRetired) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Due: ${formatCirculationDateTime(item.expectedReturnAt)}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: overdue ? FontWeight.w700 : FontWeight.w500,
                      color: overdue
                          ? palette.dangerText
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (item.pendingTransferToUserName != null &&
                    item.pendingTransferToUserName!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Pending transfer → ${item.pendingTransferToUserName}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: palette.orangeText,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing ?? TrackedEquipmentStatusBadge(item: item),
        ],
      ),
    );
  }
}

void showCirculationMessage(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
    ),
  );
}
