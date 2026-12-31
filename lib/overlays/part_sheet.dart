import 'package:material_ui/material_ui.dart';

import '../explorer/data.dart';
import 'cpu_theme.dart';

typedef PartChoice = ({Part part, int? unit});

/// A keyboard and screen reader alternative to picking a projected surface.
class PartSheet extends StatelessWidget {
  const PartSheet({
    super.key,
    required this.title,
    required this.parts,
    this.selected,
    this.unit,
  });

  final String title;
  final List<Part> parts;
  final Part? selected;
  final int? unit;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeading(
            title,
            Icons.center_focus_strong_outlined,
            close: 'Close part list',
          ),
          const SizedBox(height: 8),
          const Text('Choose a part to focus the camera.', style: copyStyle),
          const SizedBox(height: 10),
          for (final part in parts) ...[
            const Divider(),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              minLeadingWidth: 16,
              horizontalTitleGap: 10,
              leading: Icon(
                part.color == gray
                    ? Icons.block
                    : part.inside != null
                    ? Icons.layers_outlined
                    : Icons.memory,
                size: 19,
                color: ink,
              ),
              title: Text(part.name),
              subtitle: part.inside == Level.core
                  ? const Text('Enabled Zen 5 core')
                  : part.color == gray
                  ? const Text('Disabled site')
                  : null,
              selected: selected == part && unit == null,
              trailing: selected == part && unit == null
                  ? const Icon(Icons.check)
                  : const Icon(Icons.center_focus_strong_outlined, size: 18),
              onTap: () =>
                  Navigator.pop<PartChoice>(context, (part: part, unit: null)),
            ),
            if (part.repeat > 1)
              Padding(
                padding: const EdgeInsets.only(left: 8, bottom: 10),
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (int i = 0; i < part.repeat; i++)
                      Semantics(
                        selected: selected == part && unit == i,
                        child: OutlinedButton(
                          style: keyStyle(
                            selected: selected == part && unit == i,
                            raised: false,
                            inset: 14,
                          ),
                          onPressed: () => Navigator.pop<PartChoice>(context, (
                            part: part,
                            unit: i,
                          )),
                          child: Text(part.unitName(i)),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ],
      ),
    ),
  );
}
