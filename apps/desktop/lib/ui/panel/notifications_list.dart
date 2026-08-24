import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';

import '../theme/dex_colors.dart';
import '../theme/dex_theme.dart';
import '../theme/dex_tokens.dart';
import 'panel_section.dart';

/// Notifications mirrored from the phone.
///
/// Newest first, because that is the only order anyone reads these in.
class NotificationsList extends StatelessWidget {
  const NotificationsList({
    required this.status,
    required this.notifications,
    required this.now,
    super.key,
  });

  final LoadStatus status;
  final List<NotificationItem> notifications;

  /// Injected so the rendering is deterministic under test rather than
  /// depending on the wall clock.
  final DateTime now;

  /// Relative time, in the words a person would use.
  static String age(DateTime then, DateTime now) {
    final Duration d = now.difference(then);
    if (d.inMinutes < 1) {
      return 'just now';
    }
    if (d.inMinutes < 60) {
      return '${d.inMinutes} min ago';
    }
    if (d.inHours < 24) {
      return '${d.inHours} h ago';
    }
    return '${d.inDays} d ago';
  }

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final TextTheme t = Theme.of(context).textTheme;
    final List<NotificationItem> ordered = notifications.toList()
      ..sort(
        (NotificationItem a, NotificationItem b) =>
            b.timestamp.compareTo(a.timestamp),
      );

    return PanelSection(
      title: 'Notifications',
      trailing: ordered.isEmpty
          ? null
          : Text('${ordered.length}', style: DexTheme.data(c, size: 11)),
      child: switch (status) {
        LoadStatus.unavailable => Text(
          'Allow notification access on the phone to see these here.',
          style: t.bodyMedium?.copyWith(color: c.muted),
        ),
        LoadStatus.loading => Text(
          'Loading…',
          style: t.bodyMedium?.copyWith(color: c.muted),
        ),
        _ =>
          ordered.isEmpty
              ? Text(
                  'Nothing new.',
                  style: t.bodyMedium?.copyWith(color: c.muted),
                )
              : Column(
                  children: <Widget>[
                    for (final NotificationItem n in ordered)
                      _Row(item: n, now: now, colors: c),
                  ],
                ),
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.item, required this.now, required this.colors});

  final NotificationItem item;
  final DateTime now;
  final DexColors colors;

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: DexSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.labelLarge,
                ),
              ),
              const SizedBox(width: DexSpace.sm),
              Text(
                NotificationsList.age(item.timestamp, now),
                style: DexTheme.data(colors, size: 10),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            item.body,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: t.bodyMedium?.copyWith(color: colors.muted),
          ),
        ],
      ),
    );
  }
}
