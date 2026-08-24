import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';

import '../motion/dex_motion.dart';
import '../theme/dex_colors.dart';
import '../theme/dex_tokens.dart';
import 'panel_section.dart';

/// Now playing.
///
/// The transport is always present so its position never moves; when nothing
/// is playing the controls are disabled rather than removed, because a control
/// that appears and disappears is harder to aim at than one that greys out.
class NowPlaying extends StatelessWidget {
  const NowPlaying({required this.media, required this.onAction, super.key});

  final MediaState media;
  final ValueChanged<MediaAction> onAction;

  bool get _available => media.playback != PlaybackState.unavailable;
  bool get _playing => media.playback == PlaybackState.playing;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final TextTheme t = Theme.of(context).textTheme;

    return PanelSection(
      title: 'Now playing',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              _Artwork(media: media, colors: c),
              const SizedBox(width: DexSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SwapText(
                      media.title ?? 'Nothing playing',
                      style: (t.bodyLarge ?? const TextStyle()).copyWith(
                        color: _available ? c.text : c.muted,
                      ),
                    ),
                    if (media.artist != null) ...<Widget>[
                      const SizedBox(height: 2),
                      SwapText(
                        media.artist!,
                        style: (t.bodyMedium ?? const TextStyle()).copyWith(
                          color: c.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: DexSpace.md),
          Row(
            children: <Widget>[
              _TransportButton(
                icon: Icons.skip_previous,
                label: 'Previous track',
                enabled: _available,
                onPressed: () => onAction(MediaAction.previous),
                colors: c,
              ),
              const SizedBox(width: DexSpace.sm),
              _TransportButton(
                icon: _playing ? Icons.pause : Icons.play_arrow,
                // The name matches what pressing it does, right now.
                label: _playing ? 'Pause' : 'Play',
                enabled: _available,
                primary: true,
                onPressed: () => onAction(MediaAction.playPause),
                colors: c,
              ),
              const SizedBox(width: DexSpace.sm),
              _TransportButton(
                icon: Icons.skip_next,
                label: 'Next track',
                enabled: _available,
                onPressed: () => onAction(MediaAction.next),
                colors: c,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Artwork extends StatelessWidget {
  const _Artwork({required this.media, required this.colors});

  final MediaState media;
  final DexColors colors;

  @override
  Widget build(BuildContext context) {
    const double size = 48;
    final List<int>? art = media.artwork;
    final Widget placeholder = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.raised,
        borderRadius: BorderRadius.circular(DexRadius.control),
        border: Border.all(color: colors.line, width: DexStroke.hairline),
      ),
      child: Icon(Icons.music_note, size: 18, color: colors.muted),
    );

    if (art == null || art.isEmpty) {
      return placeholder;
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(DexRadius.control),
      child: Image.memory(
        Uint8List.fromList(art),
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => placeholder,
      ),
    );
  }
}

class _TransportButton extends StatelessWidget {
  const _TransportButton({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onPressed,
    required this.colors,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onPressed;
  final DexColors colors;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        enabled: enabled,
        child: InkWell(
          onTap: enabled ? onPressed : null,
          borderRadius: BorderRadius.circular(DexRadius.control),
          child: Container(
            width: primary ? DexHit.primary : DexHit.comfortable + 4,
            height: DexHit.comfortable + 4,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: primary && enabled
                  ? colors.signal.withValues(alpha: 0.14)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(DexRadius.control),
              border: Border.all(
                color: primary && enabled ? colors.signal : colors.line,
                width: DexStroke.hairline,
              ),
            ),
            child: Icon(
              icon,
              size: 18,
              color: enabled
                  ? (primary ? colors.signal : colors.text)
                  : colors.muted,
            ),
          ),
        ),
      ),
    );
  }
}
