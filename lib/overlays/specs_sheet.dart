import 'package:material_ui/material_ui.dart';

import '../explorer/data.dart';

const _noteStyle = TextStyle(
  fontFamily: 'Roboto',
  fontSize: 14,
  height: 1.4,
  color: Color(0xff536682),
);

class SpecsSheet extends StatelessWidget {
  const SpecsSheet({super.key});
  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  processor,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                tooltip: 'Close specs',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          for (final entry in specs.entries) ...[
            const Divider(color: Color(0xffe4ebf5)),
            _SpecRow(entry),
            if (specNotes[entry.key] case final note?) ...[
              Text(note, style: _noteStyle),
              const SizedBox(height: 6),
            ],
          ],
          const Divider(color: Color(0xffe4ebf5)),
          const Text(
            'The diagrams use illustrative positions and sizes. The labs simulate timing and activity. They do not read processor sensors.',
            style: _noteStyle,
          ),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            title: const Text('Sources'),
            children: [
              for (final (name, scope, url) in specSources) ...[
                Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(scope, style: _noteStyle),
                SelectableText(
                  url,
                  style: _noteStyle.copyWith(color: const Color(0xff165be3)),
                ),
                const SizedBox(height: 16),
              ],
            ],
          ),
        ],
      ),
    ),
  );
}

class _SpecRow extends StatelessWidget {
  const _SpecRow(this.entry);
  final MapEntry<String, String> entry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: LayoutBuilder(
      builder: (context, bounds) {
        final stacked =
            bounds.maxWidth < 20 * MediaQuery.textScalerOf(context).scale(14);
        final label = Text(
          entry.key,
          style: const TextStyle(color: Color(0xff536682)),
        );
        final value = Text(
          entry.value,
          textAlign: stacked ? TextAlign.start : TextAlign.end,
          style: const TextStyle(fontWeight: FontWeight.w600),
        );
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [label, value],
          );
        }
        return Row(
          children: [
            Expanded(flex: 4, child: label),
            Expanded(flex: 6, child: value),
          ],
        );
      },
    ),
  );
}
