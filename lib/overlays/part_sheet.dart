import 'package:material_ui/material_ui.dart';

import '../explorer/data.dart';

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
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Color(0xff122442),
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Close part list',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const Text(
            'Choose a part to focus the camera.',
            style: TextStyle(fontFamily: 'Roboto', color: Color(0xff536682)),
          ),
          const SizedBox(height: 10),
          for (final part in parts) ...[
            const Divider(height: 1, color: Color(0xffe4ebf5)),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              minLeadingWidth: 16,
              horizontalTitleGap: 10,
              leading: Icon(
                Icons.square_rounded,
                size: 16,
                color: Color(0xff000000 | part.color),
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
                          style: OutlinedButton.styleFrom(
                            backgroundColor: selected == part && unit == i
                                ? const Color(0xffdceaff)
                                : Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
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
