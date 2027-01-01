import 'package:material_ui/material_ui.dart';

import '../explorer/data.dart';
import 'cpu_theme.dart';

class SpecsSheet extends StatelessWidget {
  const SpecsSheet({super.key});
  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetHeading(
            processor,
            Icons.list_alt_rounded,
            close: 'Close specs',
          ),
          const SizedBox(height: 12),
          for (final entry in specs.entries) ...[
            const Divider(),
            _SpecRow(entry),
            if (specNotes[entry.key] case final note?) ...[
              Text(note, style: copyStyle),
              const SizedBox(height: 6),
            ],
          ],
          const Divider(),
          const SizedBox(height: 10),
          const Text(
            'The diagrams use illustrative positions and sizes. The labs simulate timing and activity. They do not read processor sensors.',
            style: copyStyle,
          ),
          ExpansionTile(
            enableFeedback: false,
            tilePadding: EdgeInsets.zero,
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            title: const Text('Sources'),
            children: [
              for (final (name, scope, url) in specSources) ...[
                Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(scope, style: copyStyle),
                SelectableText(
                  url,
                  style: copyStyle.copyWith(
                    decoration: TextDecoration.underline,
                  ),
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
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: LayoutBuilder(
      builder: (context, bounds) {
        final stacked =
            bounds.maxWidth < 20 * MediaQuery.textScalerOf(context).scale(14);
        final label = Text(entry.key, style: const TextStyle(color: ink));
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
