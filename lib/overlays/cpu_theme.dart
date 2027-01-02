import 'package:material_ui/material_ui.dart';

import '../explorer/palette.dart';
import '../audio/press.dart';
import '../audio/sound.dart';

export '../explorer/palette.dart';

const corners = BorderRadius.all(Radius.circular(6));
const outline = BorderSide(color: ink, width: 2);
const rule = BorderSide(color: ink);
const offset = Offset(3, 3);
const _shadow = [BoxShadow(color: ink, offset: offset)];
const _shape = RoundedRectangleBorder(borderRadius: corners, side: outline);
const _field = OutlineInputBorder(borderRadius: corners, borderSide: outline);
const titleStyle = TextStyle(
  fontSize: 19,
  fontWeight: FontWeight.w700,
  color: ink,
  height: 1.24,
);
const copyStyle = TextStyle(
  fontFamily: mono,
  fontSize: 14,
  color: ink,
  height: 1.4,
);

BoxDecoration surface([Color fill = panel, bool raised = false]) =>
    BoxDecoration(
      color: fill,
      border: Border.fromBorderSide(outline),
      borderRadius: corners,
      boxShadow: raised ? _shadow : null,
    );

/// Keep the device preference separate so the lighting panel can turn a
/// manual override off, while always honoring a system request for less motion.
class ExplorerMotion extends InheritedWidget {
  const ExplorerMotion({
    required this.systemReduced,
    required this.onChanged,
    required super.child,
    super.key,
  });
  final bool systemReduced;
  final ValueChanged<bool> onChanged;

  static ExplorerMotion? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ExplorerMotion>();
  @override
  bool updateShouldNotify(ExplorerMotion oldWidget) =>
      oldWidget.systemReduced != systemReduced ||
      oldWidget.onChanged != onChanged;
}

/// The offset lives inside the hit area. Pressing never changes constraints,
/// including when a button is inside a row fitted to a compact viewport.
ButtonStyle keyStyle({
  Color fill = panel,
  bool raised = true,
  bool selected = false,
  double inset = 10,
  Size minimum = const Size(40, 42),
  double fontSize = 14,
}) => ButtonStyle(
  minimumSize: WidgetStatePropertyAll(minimum),
  visualDensity: VisualDensity.standard,
  textStyle: WidgetStatePropertyAll(
    TextStyle(
      fontFamily: mono,
      fontWeight: FontWeight.w700,
      fontSize: fontSize,
      height: 1.25,
    ),
  ),
  foregroundColor: const WidgetStatePropertyAll(ink),
  iconColor: const WidgetStatePropertyAll(ink),
  iconSize: const WidgetStatePropertyAll(19),
  backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
  shadowColor: const WidgetStatePropertyAll(Colors.transparent),
  overlayColor: const WidgetStatePropertyAll(Colors.transparent),
  elevation: const WidgetStatePropertyAll(0),
  padding: WidgetStatePropertyAll(
    EdgeInsets.symmetric(horizontal: inset, vertical: 5),
  ),
  shape: const WidgetStatePropertyAll(RoundedRectangleBorder()),
  side: const WidgetStatePropertyAll(BorderSide.none),
  animationDuration: Duration.zero,
  enableFeedback: false,
  splashFactory: const PressFeedback(),
  backgroundBuilder: (context, states, child) {
    final disabled = states.contains(WidgetState.disabled);
    final focus = states.contains(WidgetState.focused);
    final pressed = states.contains(WidgetState.pressed);
    final down = pressed && raised && !MediaQuery.disableAnimationsOf(context);
    final flat = !raised || disabled;
    final face = disabled
        ? panel
        : selected
        ? butter
        : fill;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 2, 5, 5),
      child: Transform.translate(
        offset: down ? offset : Offset.zero,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: corners,
            color: face,
            border: Border.all(
              color: ink,
              width: disabled
                  ? 1
                  : focus || pressed
                  ? 3
                  : 2,
            ),
            boxShadow: flat || down ? null : _shadow,
          ),
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              if (child != null)
                if (disabled) Opacity(opacity: .55, child: child) else child,
              if (!disabled &&
                  (selected ||
                      focus ||
                      pressed ||
                      states.contains(WidgetState.hovered)))
                const Positioned(
                  left: 6,
                  right: 6,
                  bottom: 3,
                  height: 2,
                  child: ColoredBox(color: ink),
                ),
            ],
          ),
        ),
      ),
    );
  },
);

final cpuTheme = _theme();

ThemeData _theme() {
  const scheme = ColorScheme.light(
    primary: ink,
    onPrimary: panel,
    primaryContainer: sky,
    onPrimaryContainer: ink,
    secondary: ink,
    onSecondary: panel,
    secondaryContainer: butter,
    onSecondaryContainer: ink,
    tertiary: ink,
    onTertiary: panel,
    tertiaryContainer: lavender,
    onTertiaryContainer: ink,
    surface: panel,
    onSurface: ink,
    onSurfaceVariant: ink,
    surfaceContainer: panel,
    surfaceContainerHigh: panel,
    surfaceContainerHighest: sky,
    surfaceTint: Colors.transparent,
    outline: ink,
    outlineVariant: ink,
    shadow: ink,
    scrim: ink,
    error: ink,
    onError: pink,
    errorContainer: pink,
    onErrorContainer: ink,
  );
  final base = ThemeData(
    colorScheme: scheme,
    fontFamily: mono,
    scaffoldBackgroundColor: panel,
    canvasColor: panel,
    splashFactory: const PressFeedback(),
    visualDensity: VisualDensity.standard,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: mono,
      bodyColor: ink,
      displayColor: ink,
    ),
    highlightColor: butter,
    iconTheme: const IconThemeData(color: ink, size: 21),
    appBarTheme: const AppBarThemeData(
      backgroundColor: panel,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      shape: Border(bottom: outline),
      titleSpacing: 6,
      titleTextStyle: TextStyle(
        fontFamily: mono,
        fontWeight: FontWeight.w700,
        fontSize: 19,
        color: ink,
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: keyStyle()),
    filledButtonTheme: FilledButtonThemeData(
      style: keyStyle(fill: sky, inset: 13),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(style: keyStyle(fill: sky)),
    iconButtonTheme: IconButtonThemeData(
      style: keyStyle(minimum: const Size.square(40), inset: 5),
    ),
    chipTheme: const ChipThemeData(
      backgroundColor: panel,
      selectedColor: butter,
      secondarySelectedColor: butter,
      labelStyle: TextStyle(
        fontFamily: mono,
        fontWeight: FontWeight.w600,
        color: ink,
        fontSize: 13,
      ),
      secondaryLabelStyle: TextStyle(
        fontFamily: mono,
        fontWeight: FontWeight.w700,
        color: ink,
        fontSize: 13,
      ),
      side: outline,
      shape: RoundedRectangleBorder(borderRadius: corners),
      showCheckmark: true,
      checkmarkColor: ink,
      elevation: 0,
      pressElevation: 0,
      surfaceTintColor: Colors.transparent,
      padding: EdgeInsets.symmetric(vertical: 3, horizontal: 4),
    ),
    dividerTheme: const DividerThemeData(color: ink, thickness: 1, space: 1),
    listTileTheme: const ListTileThemeData(
      enableFeedback: false,
      textColor: ink,
      iconColor: ink,
      selectedColor: ink,
      selectedTileColor: butter,
      titleTextStyle: TextStyle(
        color: ink,
        fontFamily: mono,
        fontWeight: FontWeight.w600,
        fontSize: 15,
      ),
      subtitleTextStyle: copyStyle,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: surface(butter, true),
      textStyle: const TextStyle(
        fontFamily: mono,
        color: ink,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: panel,
      modalBackgroundColor: panel,
      elevation: 0,
      modalElevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: _shape,
      clipBehavior: Clip.antiAlias,
      dragHandleColor: ink,
      dragHandleSize: Size(38, 4),
    ),
    popupMenuTheme: const PopupMenuThemeData(
      enableFeedback: false,
      shape: _shape,
      color: panel,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      textStyle: TextStyle(fontFamily: mono, color: ink, fontSize: 14),
    ),
    tabBarTheme: TabBarThemeData(
      indicator: surface(butter),
      indicatorSize: TabBarIndicatorSize.tab,
      dividerColor: Colors.transparent,
      labelColor: ink,
      unselectedLabelColor: ink,
      labelStyle: const TextStyle(
        fontFamily: mono,
        fontSize: 14,
        fontWeight: FontWeight.w700,
        decoration: TextDecoration.underline,
      ),
      unselectedLabelStyle: const TextStyle(
        fontFamily: mono,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: ink,
      inactiveTrackColor: sky,
      thumbColor: ink,
      activeTickMarkColor: panel,
      inactiveTickMarkColor: ink,
      trackHeight: 5,
      valueIndicatorColor: butter,
      valueIndicatorTextStyle: TextStyle(fontFamily: mono, color: ink),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: ink,
      linearTrackColor: sky,
      linearMinHeight: 5,
      borderRadius: BorderRadius.zero,
    ),
    inputDecorationTheme: const InputDecorationThemeData(
      labelStyle: TextStyle(color: ink, fontFamily: mono),
      hintStyle: TextStyle(color: ink, fontFamily: mono),
      filled: true,
      fillColor: panel,
      focusColor: butter,
      border: _field,
      enabledBorder: _field,
      focusedBorder: OutlineInputBorder(
        borderRadius: corners,
        borderSide: BorderSide(color: ink, width: 3),
      ),
    ),
  );
}

/// A fixed panel can overflow when text is enlarged. Give the panel its own
/// scroll position so the thumb stays independent of the enclosing page.
class ReadoutScroll extends StatefulWidget {
  const ReadoutScroll({required this.child, super.key});
  final Widget child;

  @override
  State<ReadoutScroll> createState() => _ReadoutScrollState();
}

class _ReadoutScrollState extends State<ReadoutScroll> {
  final _controller = ScrollController(keepScrollOffset: false);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScrollConfiguration(
    behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
    child: RawScrollbar(
      controller: _controller,
      thumbVisibility: true,
      thumbColor: ink,
      crossAxisMargin: 2,
      mainAxisMargin: 3,
      thickness: 3,
      child: SingleChildScrollView(
        controller: _controller,
        padding: const EdgeInsets.only(right: 6),
        child: widget.child,
      ),
    ),
  );
}

/// A quantity with a known range. Cover the unused end of the full gradient
/// so a half-filled bar ends at the midpoint of its scale.
class MetricBar extends StatelessWidget {
  const MetricBar({
    required this.scale,
    required this.value,
    this.height = 8,
    this.label,
    super.key,
  });

  final MetricScale? scale;
  final double value, height;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final fraction = value.isFinite ? value.clamp(0.0, 1.0) : 0.0;
    final bar = Container(
      width: double.infinity,
      height: height,
      decoration: BoxDecoration(
        border: Border.all(color: ink),
        color: scale == null ? ink : null,
        gradient: scale == null ? null : LinearGradient(colors: scale!.colors),
      ),
      child: FractionallySizedBox(
        alignment: Alignment.centerRight,
        widthFactor: 1 - fraction,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: panel,
            border: fraction > 0 && fraction < 1
                ? const Border(left: rule)
                : null,
          ),
        ),
      ),
    );
    return label == null ? bar : Semantics(label: label, child: bar);
  }
}

/// Keep the entire caption and glyph together on narrow toolbars.
class KeyLabel extends StatelessWidget {
  const KeyLabel(this.label, {this.icon, super.key});
  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 17), const SizedBox(width: 5)],
        Text(label),
      ],
    ),
  );
}

/// Break long timelines into equal groups. Keep both SMT lanes together
/// so each column still represents the same step on a narrow phone.
class StepTable extends StatelessWidget {
  const StepTable({
    super.key,
    required this.steps,
    required this.cell,
    this.lanes = const [],
  }) : assert(steps > 0);

  final int steps;
  final Widget Function(int step, int lane) cell;
  final List<String> lanes;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, constraints) {
      final leading = lanes.isEmpty ? 0.0 : 20.0;
      final capacity =
          ((constraints.maxWidth - leading) / kMinInteractiveDimension)
              .floor()
              .clamp(1, steps);
      final groups = (steps / capacity).ceil();
      final columns = (steps / groups).ceil();
      final rows = lanes.isEmpty ? 1 : lanes.length;
      return Column(
        children: [
          for (var start = 0; start < steps; start += columns) ...[
            if (start > 0 && rows > 1) const SizedBox(height: 6),
            for (var lane = 0; lane < rows; lane++)
              Row(
                children: [
                  if (lanes.isNotEmpty)
                    SizedBox(
                      width: leading,
                      child: Text(
                        lanes[lane],
                        style: const TextStyle(
                          color: ink,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  for (var i = start; i < start + columns; i++)
                    Expanded(
                      child: i < steps
                          ? cell(i, lane)
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
          ],
        ],
      );
    },
  );
}

/// A flat, compact lab control. History stays neutral. The cursor is
/// double-weight and underlined even when a hit/miss fills the cell.
class StepCell extends StatelessWidget {
  const StepCell(
    this.text, {
    required this.current,
    required this.label,
    required this.onTap,
    this.hit,
    this.height = 42,
    super.key,
  });
  final String text, label;
  final bool current;
  final bool? hit;
  final VoidCallback onTap;
  final double height;
  @override
  Widget build(BuildContext context) => Semantics(
    selected: current,
    button: true,
    label: label,
    child: InkWell(
      enableFeedback: false,
      borderRadius: corners,
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 1, vertical: 3),
        alignment: Alignment.center,
        height: height,
        decoration: BoxDecoration(
          borderRadius: corners,
          color: !current
              ? panel
              : switch (hit) {
                  true => mint,
                  false => pink,
                  null => butter,
                },
          border: Border.all(color: ink, width: current ? 2 : 1),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            text,
            style: TextStyle(
              color: ink,
              fontWeight: FontWeight.bold,
              decoration: current ? TextDecoration.underline : null,
              decorationThickness: 2,
            ),
          ),
        ),
      ),
    ),
  );
}

/// A noninteractive label. The icon and text carry the meaning without color.
class StatusTag extends StatelessWidget {
  const StatusTag(this.label, {required this.icon, this.fill = sky, super.key});
  final String label;
  final IconData icon;
  final Color fill;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: surface(fill),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: ink),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: ink,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class SheetHeading extends StatelessWidget {
  const SheetHeading(
    this.title,
    this.icon, {
    this.fill = sky,
    this.close,
    super.key,
  });
  final String title;
  final IconData icon;
  final Color fill;
  final String? close;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: surface(fill),
          child: Icon(icon, color: ink, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(title, style: titleStyle)),
        if (close != null)
          IconButton(
            tooltip: close,
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
      ],
    ),
  );
}

/// Original die-and-pins mark for the title, kept separate from the model.
class PackageMark extends StatelessWidget {
  const PackageMark({this.size = 32, super.key});
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: ListenableBuilder(
      listenable: sound,
      builder: (context, _) {
        final remaining = sound.startupRemaining;
        if (remaining == 0 || MediaQuery.disableAnimationsOf(context)) {
          return const CustomPaint(painter: _MarkPainter());
        }
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: 1 - remaining / 1500, end: 1),
          duration: Duration(milliseconds: remaining),
          builder: (_, value, _) => CustomPaint(painter: _MarkPainter(value)),
        );
      },
    ),
  );
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter([this.progress = 1]);
  final double progress;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 32);
    final paint = Paint()
      ..color = ink
      ..strokeWidth = 2;
    for (double p = 10; p <= 22; p += 6) {
      canvas.drawLine(Offset(p, 0), Offset(p, 32), paint);
      canvas.drawLine(Offset(0, p), Offset(32, p), paint);
    }
    final board = RRect.fromRectAndRadius(
      const Rect.fromLTWH(4, 4, 24, 24),
      const Radius.circular(4),
    );
    canvas.drawRRect(board, paint..color = lavender);
    canvas.drawRRect(
      board,
      paint
        ..color = ink
        ..style = PaintingStyle.stroke,
    );
    paint.style = PaintingStyle.fill;
    var index = 0;
    for (final die in const [
      Rect.fromLTWH(9, 9, 6, 6),
      Rect.fromLTWH(17, 9, 6, 6),
      Rect.fromLTWH(9, 17, 14, 6),
    ]) {
      if (progress < 1) {
        final phase = (progress - index * .11).clamp(0.0, .48) / .48;
        paint.color = Color.lerp(ink, butter, 1 - (phase * 2 - 1).abs())!;
      }
      canvas.drawRect(die, paint);
      index++;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) =>
      progress != oldDelegate.progress;
}
