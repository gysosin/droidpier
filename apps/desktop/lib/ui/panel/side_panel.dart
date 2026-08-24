import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';

import '../theme/dex_colors.dart';
import '../theme/dex_tokens.dart';
import 'clipboard_card.dart';
import 'device_controls.dart';
import 'notifications_list.dart';
import 'now_playing.dart';

/// The side panel — everything the phone is doing, in one column.
///
/// Clipboard, media, notifications and device controls are one surface rather
/// than four screens: they answer a single question, "what is my phone up to",
/// and splitting them would make the person navigate to find out.
///
/// Order is by how often it changes: what is playing and what the radios are
/// doing move constantly and sit at the top; the clipboard and the notification
/// backlog are read on demand and sit below.
class SidePanel extends StatelessWidget {
  const SidePanel({
    required this.snapshot,
    required this.now,
    required this.onMediaAction,
    required this.onToggleControl,
    required this.onToggleClipboardSync,
    super.key,
  });

  final OpenDexSnapshot snapshot;
  final DateTime now;
  final ValueChanged<MediaAction> onMediaAction;
  final void Function(DeviceControl control, bool enabled) onToggleControl;
  final ValueChanged<bool> onToggleClipboardSync;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;

    return Container(
      width: 320,
      decoration: BoxDecoration(
        color: c.surface.withValues(alpha: 0.72),
        border: Border(
          left: BorderSide(color: c.line, width: DexStroke.hairline),
        ),
      ),
      child: ListView(
        padding: EdgeInsets.zero,
        children: <Widget>[
          NowPlaying(media: snapshot.media, onAction: onMediaAction),
          DeviceControls(
            telemetry: snapshot.telemetry,
            onToggle: onToggleControl,
          ),
          ClipboardCard(
            clipboard: snapshot.clipboard,
            onToggleSync: onToggleClipboardSync,
          ),
          NotificationsList(
            status: snapshot.notificationStatus,
            notifications: snapshot.notifications,
            now: now,
          ),
        ],
      ),
    );
  }
}
