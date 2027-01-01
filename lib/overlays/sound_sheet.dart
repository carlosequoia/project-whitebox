import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../audio/sound.dart';
import 'cpu_theme.dart';

class SoundButton extends StatelessWidget {
  const SoundButton(this.open, {super.key});
  final VoidCallback open;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: sound,
    builder: (_, _) => IconButton(
      tooltip: 'Sound & feedback',
      style: keyStyle(fill: lavender, minimum: const Size.square(40), inset: 5),
      onPressed: open,
      icon: Icon(
        sound.enabled && sound.master > 0
            ? Icons.volume_up_outlined
            : Icons.volume_off_outlined,
        size: 20,
      ),
    ),
  );
}

class SoundSheet extends StatefulWidget {
  const SoundSheet({super.key});
  @override
  State<SoundSheet> createState() => _SoundSheetState();
}

class _SoundSheetState extends State<SoundSheet> {
  Channel? expanded;
  Cue? last;

  @override
  void dispose() {
    sound.stop();
    super.dispose();
  }

  void _play(Cue cue) {
    setState(() => last = cue);
    sound.play(cue, preview: true);
  }

  Widget _switch(String title, bool on, ValueChanged<bool> change) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: copyStyle.copyWith(fontWeight: FontWeight.bold),
        ),
      ),
      Semantics(
        label: title,
        toggled: on,
        child: TextButton.icon(
          style: keyStyle(fill: on ? mint : panel, inset: 7),
          icon: Icon(on ? Icons.check : Icons.remove, size: 16),
          label: Text(on ? 'On' : 'Off'),
          onPressed: () {
            change(!on);
            sound.play(Cue.toggle);
          },
        ),
      ),
    ],
  );

  Widget _volume(
    String label,
    double value,
    ValueChanged<double> change,
    Cue sample,
  ) => Row(
    children: [
      Expanded(
        child: Semantics(
          label: label,
          child: Slider(
            value: value,
            divisions: 20,
            semanticFormatterCallback: (v) => '${(100 * v).round()} percent',
            onChanged: change,
            onChangeEnd: (_) {
              sound.persist();
              _play(sample);
            },
          ),
        ),
      ),
      Text('${(100 * value).round()}%'),
    ],
  );

  Widget _group(Channel channel) {
    final open = expanded == channel;
    final on = sound.audible(channel);
    final cues = Cue.values.where((c) => c.channel == channel);
    final sample = switch (channel) {
      Channel.interface => Cue.tap,
      Channel.explore => Cue.lift,
      Channel.simulation => Cue.l2,
      Channel.learning => Cue.correct,
      Channel.ambient => Cue.pulse,
    };
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: surface(panel),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _switch(
            channel.label,
            on,
            (v) => sound.change(channel: channel, on: v),
          ),
          _volume(
            '${channel.label} volume',
            sound.volume(channel),
            (v) => sound.change(channel: channel, level: v, save: false),
            sample,
          ),
          TextButton.icon(
            style: keyStyle(fill: open ? butter : sky, selected: open),
            onPressed: () => setState(() => expanded = open ? null : channel),
            icon: Icon(open ? Icons.expand_less : Icons.expand_more),
            label: Text(open ? 'Hide sounds' : 'Preview ${cues.length} sounds'),
          ),
          if (open) ...[
            if (!sound.enabled ||
                !on ||
                sound.master == 0 ||
                sound.volume(channel) == 0)
              const Text(
                'Enable sound and raise both volume levels to hear previews.',
                style: copyStyle,
              ),
            for (final cue in cues) ...[
              const Divider(),
              Row(
                children: [
                  Expanded(child: Text(cue.label, style: copyStyle)),
                  IconButton(
                    tooltip: 'Preview ${cue.label}',
                    style: keyStyle(
                      fill: last == cue ? butter : lavender,
                      selected: last == cue,
                    ),
                    onPressed:
                        sound.available(cue) &&
                            sound.enabled &&
                            on &&
                            sound.master *
                                    sound.volume(channel) *
                                    sound.trim(cue) >
                                0
                        ? () => _play(cue)
                        : null,
                    icon: const Icon(Icons.play_arrow),
                  ),
                ],
              ),
              _volume(
                '${cue.label} volume',
                sound.trim(cue),
                (v) => sound.change(cue: cue, level: v, save: false),
                cue,
              ),
            ],
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: FractionallySizedBox(
      heightFactor: .9,
      child: ListenableBuilder(
        listenable: sound,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
          children: [
            const SheetHeading(
              'Sound & feedback',
              Icons.volume_up_outlined,
              fill: lavender,
              close: 'Close sound settings',
            ),
            const SizedBox(height: 12),
            if (!sound.supported || sound.unavailable)
              const Text(
                'Sound playback is unavailable here.',
                style: copyStyle,
              )
            else if (!sound.ready)
              const Text('Loading sounds…', style: copyStyle)
            else if (sound.partial)
              const Text(
                'Some sounds could not load. Their previews are disabled.',
                style: copyStyle,
              ),
            if (kIsWeb && sound.ready)
              const Text(
                'If your browser blocks startup audio, open Interface to preview Power on.',
                style: copyStyle,
              ),
            if (sound.saveFailed)
              const Text(
                'Sound settings may only last for this session.',
                style: copyStyle,
              ),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: surface(sky),
              child: Column(
                children: [
                  _switch(
                    'Master sound',
                    sound.enabled,
                    (v) => sound.change(power: v),
                  ),
                  _volume(
                    'Master volume',
                    sound.master,
                    (v) => sound.change(level: v, save: false),
                    Cue.toggle,
                  ),
                  if (!kIsWeb && sound.supported)
                    _switch(
                      'Touch vibration',
                      sound.haptics,
                      (v) => sound.change(vibration: v),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Sounds illustrate simulated events. Each preview uses the master, group and individual volume settings.',
              style: copyStyle,
            ),
            for (final channel in Channel.values) _group(channel),
          ],
        ),
      ),
    ),
  );
}
