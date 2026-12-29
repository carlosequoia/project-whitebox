import 'package:material_ui/material_ui.dart';

import '../explorer/power_study.dart';
import '../explorer/workload.dart';

const _ink = Color(0xff122442),
    _blue = Color(0xff165be3),
    _teal = Color(0xff00786f),
    _red = Color(0xffc34229);
const _body = TextStyle(fontFamily: 'Roboto', color: _ink, height: 1.4);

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
            const Text(
              'Power and boost',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: _ink,
              ),
            ),
            Text('${widget.run.title} · Relative simulation', style: _body),
            const SizedBox(height: 12),
            Wrap(
              spacing: 14,
              children: [
                for (final metric in [
                  ('Clock', sample.clock, _blue),
                  ('Power', sample.power, _teal),
                  ('Heat', sample.heat, _red),
                ])
                  Text(
                    '${metric.$1} ${(100 * metric.$2).round()}%',
                    style: TextStyle(
                      color: metric.$3,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 134,
              child: CustomPaint(painter: _History(study, tick)),
            ),
            Slider(
              value: tick.toDouble(),
              max: (study.samples.length - 1).toDouble(),
              divisions: study.samples.length - 1,
              semanticFormatterCallback: (v) => 'Tick ${v.round() + 1}',
              onChanged: (v) => setState(() => tick = v.round()),
            ),
            Text(
              'Tick ${tick + 1} · ${sample.limit.label}',
              style: const TextStyle(color: _blue, fontWeight: FontWeight.bold),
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
                cooling = .5;
                tick = widget.initial;
                study = calculate();
              }),
              child: const Text('Reset experiment'),
            ),
            const SizedBox(height: 10),
            const Text(
              'Each change replays one workload from a cool start. The blue line shows clock speed, green shows power and orange shows relative heat. The dashed line marks the budget. In this model power rises with demand and the square of clock speed. Cooling removes stored heat.',
              style: _body,
            ),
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

class _History extends CustomPainter {
  _History(this.study, this.tick);
  final PowerStudy study;
  final int tick;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xffeff5fe);
    canvas.drawRect(Offset.zero & size, paint);
    final dx = size.width / (study.samples.length - 1);
    final y = size.height * (1 - study.budget);
    paint
      ..color = _teal
      ..strokeWidth = 1;
    for (double x = 0; x < size.width - 6; x += 10) {
      canvas.drawLine(Offset(x, y), Offset(x + 6, y), paint);
    }
    paint.color = _ink;
    canvas.drawLine(
      Offset(dx * tick, 0),
      Offset(dx * tick, size.height),
      paint,
    );
    final path = Path();
    for (int line = 0; line < 3; line++) {
      path.reset();
      for (final (i, s) in study.samples.indexed) {
        final value = switch (line) {
          0 => s.clock,
          1 => s.power,
          _ => s.heat,
        };
        final h = size.height * (1 - value);
        if (i == 0) {
          path.moveTo(0, h);
        } else {
          path.lineTo(dx * i, h);
        }
      }
      canvas.drawPath(
        path,
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..color = const [_blue, _teal, _red][line],
      );
    }
  }

  @override
  bool shouldRepaint(_History old) => old.study != study || old.tick != tick;
}
