import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:societyplay/core/theme/app_theme.dart';
import 'package:societyplay/core/widgets/app_widgets.dart';
import 'package:societyplay/data/models/app_notification.dart';
import 'package:societyplay/data/repositories/providers.dart';

class NotificationInboxScreen extends ConsumerWidget {
  const NotificationInboxScreen({super.key});

  IconData _iconForType(String type) {
    final lower = type.toLowerCase();
    if (lower.startsWith('equipment')) return Icons.sports_handball_rounded;
    if (lower.contains('match')) return Icons.emoji_events_rounded;
    if (lower.contains('purchase')) return Icons.shopping_bag_outlined;
    if (lower.contains('join')) return Icons.group_add_outlined;
    return Icons.notifications_outlined;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final notificationsAsync = ref.watch(notificationsProvider);
    final unreadCount = ref.watch(unreadNotificationCountProvider);

    if (uid == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final list = notificationsAsync.valueOrNull ?? const <AppNotification>[];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (unreadCount > 0)
            TextButton(
              onPressed: () => ref
                  .read(notificationRepositoryProvider)
                  .markAllAsRead(userId: uid, notifications: list),
              child: const Text('Mark all read'),
            ),
        ],
      ),
      body: AsyncValueWidget<List<AppNotification>>(
        value: notificationsAsync,
        onRetry: () => ref.invalidate(notificationsProvider),
        data: (items) {
          if (items.isEmpty) {
            return const EmptyStateWidget(
              icon: Icons.notifications_none_rounded,
              title: 'No Notifications Yet',
              subtitle:
                  'Match reminders, equipment deadlines, and community updates will appear here.',
            );
          }

          final theme = Theme.of(context);
          final palette = context.palette;

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (ctx, i) {
              final n = items[i];
              final timeLabel = n.createdAt != null
                  ? DateFormat('dd MMM, hh:mm a').format(n.createdAt!.toLocal())
                  : 'Just now';

              return Dismissible(
                key: ValueKey(n.notificationId),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20),
                  decoration: BoxDecoration(
                    color: palette.dangerPastel,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(Icons.delete_outline, color: palette.dangerText),
                ),
                onDismissed: (_) => ref
                    .read(notificationRepositoryProvider)
                    .deleteNotification(
                      userId: uid,
                      notificationId: n.notificationId,
                    ),
                child: SoftCard(
                  backgroundColor: n.isRead
                      ? null
                      : palette.bluePastel.withValues(alpha: 0.35),
                  onTap: () async {
                    if (!n.isRead) {
                      await ref.read(notificationRepositoryProvider).markAsRead(
                            userId: uid,
                            notificationId: n.notificationId,
                          );
                    }
                    if (ctx.mounted &&
                        n.route.isNotEmpty &&
                        n.route != '/notifications') {
                      ctx.push(n.route);
                    }
                  },
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TintedIconBadge(
                        icon: _iconForType(n.type),
                        color: n.isRead
                            ? theme.colorScheme.onSurfaceVariant
                            : palette.blueText,
                        backgroundColor: n.isRead
                            ? theme.colorScheme.surfaceContainerHigh
                            : palette.bluePastel,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    n.title,
                                    style:
                                        theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: n.isRead
                                          ? FontWeight.w600
                                          : FontWeight.w800,
                                    ),
                                  ),
                                ),
                                if (!n.isRead)
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: palette.blue,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                              ],
                            ),
                            if (n.body.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                n.body,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                            const SizedBox(height: 6),
                            Text(
                              timeLabel,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
