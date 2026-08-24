import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';

import '../motion/dex_motion.dart';
import '../theme/dex_colors.dart';
import '../theme/dex_theme.dart';
import '../theme/dex_tokens.dart';

/// Control centre.
///
/// Every control that changes the phone rather than the desk lives here, opened
/// from the menu bar — the place a desktop user already reaches for radios and
/// volume. It exists because the desk widgets report state and do not change
/// it: a widget you can accidentally toggle while glancing at it is worse than
/// one that stays still.
class ControlCenter extends StatelessWidget {
  const ControlCenter({
    required this.telemetry,
    required this.clipboard,
    required this.onToggleControl,
    required this.onToggleClipboardSync,
    required this.onSetVolume,
    this.onManagePhones,
    this.onOpenPermissions,
    this.onOpenSettings,
    this.connectionKind,
    super.key,
  });

  final DeviceTelemetry telemetry;
  final ClipboardState clipboard;

  /// How the selected phone is attached, or null when none is selected.
  ///
  /// It is here because one control depends on it: turning Wi-Fi off over a
  /// Wi-Fi transport cuts the link that carried the command. The backend
  /// rejects that action on its own — this is the UI half, so the person is
  /// told before they press rather than after it fails.
  final DeviceConnectionKind? connectionKind;
  final void Function(DeviceControl control, bool enabled) onToggleControl;
  final ValueChanged<bool> onToggleClipboardSync;
  final void Function(String stream, int value) onSetVolume;

  /// Opens the phone list. Null hides the row.
  final VoidCallback? onManagePhones;

  /// Opens the capability list. Null hides the row.
  final VoidCallback? onOpenPermissions;

  /// Opens the desk's own settings. Null hides the row.
  final VoidCallback? onOpenSettings;

  bool? _valueOf(DeviceControl c) => switch (c) {
    DeviceControl.wifi => telemetry.wifiEnabled,
    DeviceControl.bluetooth => telemetry.bluetoothEnabled,
    DeviceControl.airplaneMode => telemetry.airplaneMode,
    DeviceControl.rotationLock => telemetry.rotationLocked,
    DeviceControl.torch => telemetry.torchEnabled,
  };

  /// Why a control that the phone *does* support still cannot be used.
  ///
  /// Distinct from an unreported capability: this one exists and works, and is
  /// held back by the transport the person chose.
  String? _lockedReason(DeviceControl c) {
    if (c == DeviceControl.wifi &&
        connectionKind == DeviceConnectionKind.wifi) {
      return 'Wi-Fi must stay on for wireless debugging';
    }
    return null;
  }

  static (String, IconData) _describe(DeviceControl c) => switch (c) {
    DeviceControl.wifi => ('Wi-Fi', Icons.wifi),
    DeviceControl.bluetooth => ('Bluetooth', Icons.bluetooth),
    DeviceControl.airplaneMode => ('Airplane mode', Icons.airplanemode_active),
    DeviceControl.rotationLock => ('Rotation lock', Icons.screen_lock_rotation),
    DeviceControl.torch => ('Torch', Icons.flashlight_on),
  };

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final TextTheme t = Theme.of(context).textTheme;
    final List<MapEntry<String, VolumeLevel>> volumes =
        telemetry.volume.entries.toList()..sort(
          (MapEntry<String, VolumeLevel> a, MapEntry<String, VolumeLevel> b) =>
              a.key.compareTo(b.key),
        );

    return Container(
      width: 300,
      padding: const EdgeInsets.all(DexSpace.md),
      decoration: BoxDecoration(
        color: c.surface.withValues(alpha: isDark ? 0.96 : 0.98),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.06),
          width: DexStroke.hairline,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: DexSpace.sm,
            runSpacing: DexSpace.sm,
            children: <Widget>[
              for (final DeviceControl control in DeviceControl.values)
                _Toggle(
                  control: control,
                  value: _valueOf(control),
                  lockedReason: _lockedReason(control),
                  onToggle: onToggleControl,
                ),
            ],
          ),
          if (volumes.isNotEmpty) ...<Widget>[
            const SizedBox(height: DexSpace.md),
            for (final MapEntry<String, VolumeLevel> v in volumes)
              _Volume(
                stream: v.key,
                level: v.value,
                onChanged: (int value) => onSetVolume(v.key, value),
                colors: c,
              ),
          ],
          const SizedBox(height: DexSpace.md),
          Divider(color: c.line, height: DexStroke.hairline),
          const SizedBox(height: DexSpace.md),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Shared clipboard', style: t.labelLarge),
                    Text(
                      switch (clipboard.kind) {
                        ClipboardKind.empty => 'Nothing copied yet',
                        ClipboardKind.text => clipboard.text ?? '',
                        ClipboardKind.image => 'An image is ready to paste',
                      },
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DexTheme.data(c, size: 11),
                    ),
                  ],
                ),
              ),
              Semantics(
                toggled: clipboard.syncEnabled,
                label: 'Share clipboard between phone and desk',
                child: Switch(
                  value: clipboard.syncEnabled,
                  onChanged: onToggleClipboardSync,
                  activeThumbColor: c.signal,
                ),
              ),
            ],
          ),
          if (onManagePhones != null ||
              onOpenPermissions != null ||
              onOpenSettings != null) ...<Widget>[
            const SizedBox(height: DexSpace.sm),
            Divider(color: c.line, height: DexStroke.hairline),
            const SizedBox(height: DexSpace.sm),
            // Without this the phone list is reachable only from the boot
            // screen, so adding a second phone means disconnecting the first.
            if (onManagePhones != null)
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: onManagePhones,
                  style: TextButton.styleFrom(
                    foregroundColor: c.text,
                    alignment: Alignment.centerLeft,
                    minimumSize: const Size(0, DexHit.comfortable),
                  ),
                  child: const Text('Phones…'),
                ),
              ),
            if (onOpenSettings != null)
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: onOpenSettings,
                  style: TextButton.styleFrom(
                    foregroundColor: c.text,
                    alignment: Alignment.centerLeft,
                    minimumSize: const Size(0, DexHit.comfortable),
                  ),
                  child: const Text('Settings…'),
                ),
              ),
            if (onOpenPermissions != null)
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: onOpenPermissions,
                  style: TextButton.styleFrom(
                    foregroundColor: c.text,
                    alignment: Alignment.centerLeft,
                    minimumSize: const Size(0, DexHit.comfortable),
                  ),
                  child: const Text('What the desk can use…'),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.control,
    required this.value,
    required this.lockedReason,
    required this.onToggle,
  });

  final DeviceControl control;
  final bool? value;
  final String? lockedReason;
  final void Function(DeviceControl control, bool enabled) onToggle;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final (String label, IconData icon) = ControlCenter._describe(control);
    // Null means the phone never reported this capability; a locked reason
    // means it did, but using it would break the link. Those are two different
    // things to tell someone, so they stay separate.
    final bool known = value != null;
    final bool on = value ?? false;
    final String? locked = lockedReason;
    final bool usable = known && locked == null;

    // A locked control keeps reporting its real state — Wi-Fi is on, and
    // saying otherwise to grey it out would be a lie about the phone.
    return Semantics(
      toggled: on,
      enabled: usable,
      button: true,
      label: switch ((known, locked)) {
        (false, _) => '$label, not available on this phone',
        (true, final String reason?) => '$label, unavailable: $reason',
        (true, null) => label,
      },
      child: Tooltip(
        message: switch ((known, locked)) {
          (false, _) => '$label is not available on this phone',
          (true, final String reason?) =>
            '$reason. This phone is connected over Wi-Fi, so turning it off '
                'would cut the link.',
          (true, null) => label,
        },
        child: InkWell(
          onTap: usable ? () => onToggle(control, !on) : null,
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: DexDuration.micro,
            curve: DexMotion.arrive,
            width: 84,
            height: 62,
            padding: const EdgeInsets.all(DexSpace.sm),
            decoration: BoxDecoration(
              color: on ? c.signal.withValues(alpha: 0.16) : c.raised,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: on ? c.signal : c.line,
                width: DexStroke.hairline,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      icon,
                      size: 17,
                      color: !known
                          ? c.muted.withValues(alpha: 0.4)
                          : on
                          ? c.signal
                          : c.muted,
                    ),
                    const Spacer(),
                    if (locked != null)
                      Icon(Icons.lock_outline, size: 12, color: c.muted),
                  ],
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: !known
                        ? c.muted.withValues(alpha: 0.4)
                        : usable && on
                        ? c.text
                        : c.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Volume extends StatelessWidget {
  const _Volume({
    required this.stream,
    required this.level,
    required this.onChanged,
    required this.colors,
  });

  final String stream;
  final VolumeLevel level;
  final ValueChanged<int> onChanged;
  final DexColors colors;

  @override
  Widget build(BuildContext context) {
    final double max = level.maximum <= 0 ? 1 : level.maximum.toDouble();
    return Padding(
      padding: const EdgeInsets.only(bottom: DexSpace.xs),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 58,
            child: Text(stream, style: DexTheme.data(colors, size: 11)),
          ),
          Expanded(
            child: Semantics(
              label: '$stream volume',
              child: Slider(
                value: level.current.clamp(0, level.maximum).toDouble(),
                max: max,
                divisions: level.maximum > 0 ? level.maximum : null,
                activeColor: colors.signal,
                inactiveColor: colors.line,
                onChanged: (double v) => onChanged(v.round()),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
