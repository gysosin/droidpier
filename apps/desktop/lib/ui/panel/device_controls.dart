import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';

import '../motion/dex_motion.dart';
import '../theme/dex_colors.dart';
import '../theme/dex_theme.dart';
import '../theme/dex_tokens.dart';
import 'panel_section.dart';

/// Device controls and battery.
///
/// A capability the phone did not report is `null`, not `false`. That
/// distinction is the whole point of this widget: an unknown toggle shows as
/// unavailable and cannot be pressed, rather than lying that the radio is off.
class DeviceControls extends StatelessWidget {
  const DeviceControls({
    required this.telemetry,
    required this.onToggle,
    super.key,
  });

  final DeviceTelemetry telemetry;
  final void Function(DeviceControl control, bool enabled) onToggle;

  bool? _valueOf(DeviceControl c) => switch (c) {
    DeviceControl.wifi => telemetry.wifiEnabled,
    DeviceControl.bluetooth => telemetry.bluetoothEnabled,
    DeviceControl.airplaneMode => telemetry.airplaneMode,
    DeviceControl.rotationLock => telemetry.rotationLocked,
    DeviceControl.torch => telemetry.torchEnabled,
  };

  static (String, IconData) _describe(DeviceControl c) => switch (c) {
    DeviceControl.wifi => ('Wi-Fi', Icons.wifi),
    DeviceControl.bluetooth => ('Bluetooth', Icons.bluetooth),
    DeviceControl.airplaneMode => ('Airplane mode', Icons.airplanemode_active),
    DeviceControl.rotationLock => ('Rotation lock', Icons.screen_lock_rotation),
    DeviceControl.torch => ('Torch', Icons.flashlight_on),
  };

  @override
  Widget build(BuildContext context) {
    return PanelSection(
      title: 'Phone',
      trailing: _Battery(telemetry: telemetry),
      child: Wrap(
        spacing: DexSpace.sm,
        runSpacing: DexSpace.sm,
        children: <Widget>[
          for (final DeviceControl control in DeviceControl.values)
            _ControlChip(
              control: control,
              value: _valueOf(control),
              onToggle: onToggle,
            ),
        ],
      ),
    );
  }
}

class _ControlChip extends StatelessWidget {
  const _ControlChip({
    required this.control,
    required this.value,
    required this.onToggle,
  });

  final DeviceControl control;
  final bool? value;
  final void Function(DeviceControl control, bool enabled) onToggle;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final TextTheme t = Theme.of(context).textTheme;
    final (String label, IconData icon) = DeviceControls._describe(control);

    // Null means the phone did not report this capability.
    final bool known = value != null;
    final bool on = value ?? false;

    return Semantics(
      toggled: on,
      enabled: known,
      button: true,
      label: known ? label : '$label, not available on this phone',
      child: Tooltip(
        message: known ? label : '$label is not available on this phone',
        child: HoverLift(
          enabled: known,
          builder: (BuildContext context, bool hovered) => InkWell(
            onTap: known ? () => onToggle(control, !on) : null,
            borderRadius: BorderRadius.circular(DexRadius.control),
            child: AnimatedContainer(
              duration: DexDuration.micro,
              curve: DexMotion.arrive,
              height: DexHit.comfortable + 4,
              padding: const EdgeInsets.symmetric(horizontal: DexSpace.md),
              decoration: BoxDecoration(
                color: on
                    ? c.signal.withValues(alpha: 0.14)
                    : hovered
                    ? c.raised
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(DexRadius.control),
                border: Border.all(
                  color: on
                      ? c.signal
                      : hovered
                      ? c.muted
                      : c.line,
                  width: DexStroke.hairline,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    icon,
                    size: 15,
                    color: !known
                        ? c.muted.withValues(alpha: 0.5)
                        : on
                        ? c.signal
                        : c.muted,
                  ),
                  const SizedBox(width: DexSpace.sm),
                  Text(
                    label,
                    style: t.labelLarge?.copyWith(
                      color: !known
                          ? c.muted.withValues(alpha: 0.5)
                          : on
                          ? c.text
                          : c.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Battery extends StatelessWidget {
  const _Battery({required this.telemetry});

  final DeviceTelemetry telemetry;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final int? pct = telemetry.batteryPercentage;
    if (pct == null) {
      return const SizedBox.shrink();
    }
    // Low and not charging is the only battery state worth colouring.
    final bool low = pct <= 15 && !telemetry.charging;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (telemetry.charging) Icon(Icons.bolt, size: 13, color: c.signal),
        Text(
          '$pct%',
          style: DexTheme.data(c, size: 11, color: low ? c.fault : c.muted),
        ),
      ],
    );
  }
}
