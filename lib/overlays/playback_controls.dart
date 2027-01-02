import 'package:material_ui/material_ui.dart';

import 'cpu_theme.dart';

/// Keep the same targets while playback, speed and text size change. Only
/// the button contents may scale down, never the row or its hit regions.
class PlaybackControls extends StatelessWidget {
  const PlaybackControls({
    super.key,
    required this.playing,
    required this.ended,
    required this.speed,
    required this.onFirst,
    required this.onPrevious,
    required this.onPlay,
    required this.onNext,
    required this.onSpeed,
    this.cycles = false,
  });

  final bool playing, ended, cycles;
  final double speed;
  final VoidCallback onFirst, onPlay, onSpeed;
  final VoidCallback? onPrevious, onNext;

  Widget _step(String hint, IconData icon, VoidCallback? action) =>
      SizedBox.square(
        dimension: 48,
        child: IconButton(tooltip: hint, onPressed: action, icon: Icon(icon)),
      );

  @override
  Widget build(BuildContext context) {
    final label = playing
        ? 'Pause'
        : ended
        ? 'Replay'
        : 'Play';
    final rate = speed == .5 ? '0.5' : speed.toInt().toString();
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 344),
        child: SizedBox(
          height: 48,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _step(
                cycles ? 'Rewind to start' : 'First tick',
                Icons.first_page,
                onFirst,
              ),
              _step(
                cycles ? 'Previous cycle' : 'Previous tick',
                Icons.skip_previous,
                onPrevious,
              ),
              Expanded(
                child: FilledButton(
                  style: keyStyle(fill: playing ? mint : panel, inset: 4),
                  onPressed: onPlay,
                  child: LayoutBuilder(
                    builder: (context, box) => KeyLabel(
                      label,
                      icon:
                          box.maxWidth <
                              MediaQuery.textScalerOf(context).scale(14) * 5.5
                          ? null
                          : playing
                          ? Icons.pause
                          : ended
                          ? Icons.replay
                          : Icons.play_arrow,
                    ),
                  ),
                ),
              ),
              _step(
                cycles ? 'Next cycle' : 'Next tick',
                Icons.skip_next,
                onNext,
              ),
              SizedBox(
                width: 56,
                child: Tooltip(
                  message: 'Change playback speed',
                  child: TextButton(
                    style: keyStyle(inset: 3),
                    onPressed: onSpeed,
                    child: KeyLabel('$rate×'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
