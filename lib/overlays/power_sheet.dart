import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../explorer/power_study.dart';
import '../explorer/workload.dart';
import 'cpu_theme.dart';
import '../audio/sound.dart';

const _body = TextStyle(fontFamily: mono, color: ink, height: 1.4);

class PowerSheet extends StatefulWidget {
  const PowerSheet(this.run, this.initial, {super.key});
  final WorkloadRun run;
  final int initial;
  @override
  State<PowerSheet> createState() => _PowerSheetState();
}

class _PowerSheetState extends State<PowerSheet> {
  double budget = .65, cooling = .5;
  late int tick = widget.initial;
  PowerStudy calculate() =>
      PowerStudy(widget.run, budget: budget, cooling: cooling);
  late PowerStudy study = calculate();

  Widget _setting(String title, double value, ValueChanged<double> change) =>
      Row(
        children: [
          SizedBox(width: 82, child: Text(title)),
          Expanded(
            child: Slider(
              value: value,
              min: .1,
              max: 1,
              divisions: 18,
              onChangeEnd: (_) => sound.play(Cue.toggle),
              semanticFormatterCallback: (v) => '${(v * 100).round()} percent',
              onChanged: (v) => setState(() {
                change(v);
                study = calculate();
              }),
            ),
          ),
          Text('${(100 * value).round()}%'),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final sample = study.samples[tick];
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHeading(
              'Power and boost',
              Icons.show_chart,
              fill: lavender,
              close: 'Close power study',
            ),
            const SizedBox(height: 8),
            Text('${widget.run.title} · Relative simulation', style: _body),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                for (final series in _Series.values)
                  Semantics(
                    label:
                        '${series.title}, ${series.pattern}, ${(100 * series.value(sample, study)).round()} percent',
                    excludeSemantics: true,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 34,
                          height: 16,
                          child: CustomPaint(painter: _Swatch(series)),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${series.title} ${(100 * series.value(sample, study)).round()}%',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              height: 154,
              padding: const EdgeInsets.all(10),
              decoration: surface(),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(child: CustomPaint(painter: _History(study))),
                  CustomPaint(painter: _Cursor(tick, study)),
                ],
              ),
            ),
            Slider(
              value: tick.toDouble(),
              max: (study.samples.length - 1).toDouble(),
              divisions: study.samples.length - 1,
              semanticFormatterCallback: (v) => 'Tick ${v.round() + 1}',
              onChanged: (v) => setState(() => tick = v.round()),
              onChangeEnd: (_) => sound.play(
                study.samples[tick].limit == ClockLimit.heat &&
                        sound.audible(Channel.ambient)
                    ? Cue.heat
                    : Cue.select,
              ),
            ),
            Text(
              'Tick ${tick + 1} · ${sample.limit.label}',
              style: const TextStyle(color: ink, fontWeight: FontWeight.bold),
            ),
            Text(
              'Demand ${(100 * sample.demand).round()}% · ${switch (sample.limit) {
                ClockLimit.idle => 'No threads need work.',
                ClockLimit.boost => 'There is room for the highest modeled clock.',
                ClockLimit.power => 'Active work shares the available power. Raise the budget to test the limit.',
                ClockLimit.heat => 'Accumulated heat reduces clock headroom. Try stronger cooling.',
              }}',
              style: _body,
            ),
            _setting('Budget', budget, (v) => budget = v),
            _setting('Cooling', cooling, (v) => cooling = v),
            OutlinedButton(
              onPressed: () => setState(() {
                budget = .65;
                sound.play(Cue.reset);
                cooling = .5;
                tick = widget.initial;
                study = calculate();
              }),
              child: const Text('Reset experiment'),
            ),
            const SizedBox(height: 10),
            const Text(
              'Each change replays one workload from a cool start. Clock speed uses a solid line, power uses long dashes and relative heat uses short dashes. Dots mark the budget. Heat uses the map’s blue-to-yellow colors. This experiment calculates heat separately. In this model power rises with demand and the square of clock speed. Cooling removes stored heat.',
              style: _body,
            ),
            const Divider(height: 24),
            const Text(
              'Illustrative percentages only. This experiment keeps instruction timing fixed and does not read sensors or change device settings.',
              style: _body,
            ),
          ],
        ),
      ),
    );
  }
}

enum _Series {
  clock('Clock', 'solid', 0, 0, MetricScale.clock),
  power('Power', 'long dashes', 10, 5, MetricScale.power),
  heat('Heat', 'short dashes', 4, 4, MetricScale.heat),
  budget('Budget', 'dotted', 1, 5, null);

  const _Series(this.title, this.pattern, this.mark, this.gap, this.scale);
  final MetricScale? scale;
  final String title, pattern;
  final double mark, gap;

  double value(PowerSample s, PowerStudy study) => switch (this) {
    clock => s.clock,
    power => s.power,
    heat => s.heat,
    budget => study.budget,
  };

  // Maintain the dash phase across samples. Starting a fresh dash for
  // every segment would turn a dense or resized trace into a solid line.
  void paint(
    Canvas canvas,
    Size size,
    Paint brush,
    Path path, [
    PowerStudy? study,
  ]) {
    brush
      ..shader = null
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = this == budget ? 1.6 : 4.2
      ..strokeCap = this == budget ? StrokeCap.round : StrokeCap.butt
      ..strokeJoin = StrokeJoin.round;
    path.reset();
    final count = study?.samples.length ?? 2;
    double y(int i) => study == null
        ? size.height / 2
        : size.height * (1 - value(study.samples[i], study));
    final dx = size.width / max(count - 1, 1);
    var visible = true, left = mark;
    double previous = y(0);
    path.moveTo(0, previous);
    for (int i = 1; i < count; i++) {
      final next = y(i);
      if (this == clock) {
        path.lineTo(dx * i, next);
      } else {
        final dy = next - previous;
        final length = sqrt(dx * dx + dy * dy);
        double pos = 0;
        while (pos < length) {
          final span = min(left, length - pos);
          pos += span;
          left -= span;
          final t = pos / length;
          final x = dx * (i - 1 + t), h = previous + dy * t;
          if (visible) {
            path.lineTo(x, h);
          } else {
            path.moveTo(x, h);
          }
          if (left < 1e-7) {
            visible = !visible;
            left = visible ? mark : gap;
          }
        }
      }
      previous = next;
    }
    // Keep an ink edge on light segments. In the plot color follows the
    // vertical value at every point, including between sampled ticks.
    canvas.drawPath(path, brush);
    final palette = scale;
    if (palette == null || size.isEmpty) return;
    final gradient = LinearGradient(
      colors: palette.colors,
      begin: study == null ? Alignment.centerLeft : Alignment.bottomCenter,
      end: study == null ? Alignment.centerRight : Alignment.topCenter,
    ).createShader(Offset.zero & size);
    canvas.drawPath(
      path,
      brush
        ..strokeWidth = 2.4
        ..shader = gradient,
    );
    brush.shader = null;
    gradient.dispose();
  }
}

class _Swatch extends CustomPainter {
  const _Swatch(this.series);
  final _Series series;
  @override
  void paint(Canvas canvas, Size size) =>
      series.paint(canvas, size, Paint(), Path());
  @override
  bool shouldRepaint(_Swatch old) => series != old.series;
}

class _History extends CustomPainter {
  const _History(this.study);
  final PowerStudy study;
  @override
  void paint(Canvas canvas, Size size) {
    final brush = Paint();
    final path = Path();
    for (final curve in _Series.values) {
      curve.paint(canvas, size, brush, path, study);
    }
  }

  @override
  bool shouldRepaint(_History old) => old.study != study;
}

class _Cursor extends CustomPainter {
  const _Cursor(this.tick, this.study);
  final int tick;
  final PowerStudy study;
  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width * tick / max(study.samples.length - 1, 1);
    final p = Paint()
      ..color = ink
      ..strokeWidth = 1.5;
    final top = Offset(x, 0);
    canvas.drawLine(top, Offset(x, size.height), p);
    for (final series in _Series.values) {
      final scale = series.scale;
      if (scale == null) continue;
      final value = series.value(study.samples[tick], study);
      final point = Offset(x, size.height * (1 - value));
      canvas.drawCircle(point, 4.4, p..color = ink);
      canvas.drawCircle(point, 3, p..color = scale.at(value));
    }
  }

  @override
  bool shouldRepaint(_Cursor old) => old.tick != tick || old.study != study;
}
