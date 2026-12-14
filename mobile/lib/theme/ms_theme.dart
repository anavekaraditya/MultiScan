import 'package:flutter/material.dart';

/// MultiScan design tokens, in the Portfolio 2027 language (neutral greys, one
/// indigo accent, framed cards). Mirrors DESIGN.md and the CSS custom
/// properties in the laptop dashboard so both surfaces look like one product.
abstract final class MS {
  // Color
  static const ink = Color(0xff1b1b1d);
  static const ink2 = Color(0xff6b6b70);
  static const ink3 = Color(0xff9a9aa0);
  static const canvas = Color(0xffffffff);
  static const surface = Color(0xffffffff);
  static const sunken = Color(0xfff6f6f7);
  static const line = Color(0xffececee);
  static const lineStrong = Color(0xffdcdce0);
  static const primary = Color(0xff4f5bff);
  static const primaryPress = Color(0xff3f4ae6);
  static const primarySoft = Color(0xffeeefff);
  static const success = Color(0xff15803d);
  static const successSoft = Color(0xffeaf7ef);
  static const available = Color(0xff22c55e);
  static const warning = Color(0xffb45309);
  static const warningSoft = Color(0xfffef3e2);
  static const danger = Color(0xffc8322f);
  static const dangerSoft = Color(0xfffdecec);

  // Radius
  static const rXs = 6.0;
  static const rSm = 10.0;
  static const rMd = 16.0;
  static const rLg = 26.0;

  // Shadow
  // "A print on a board": a hairline ring plus a soft, long drop.
  static const shadow1 = [BoxShadow(color: Color(0x0d000000), blurRadius: 2, offset: Offset(0, 1)), BoxShadow(color: Color(0x33000000), blurRadius: 40, spreadRadius: -16, offset: Offset(0, 16))];
  static const shadow2 = [BoxShadow(color: Color(0x0d000000), blurRadius: 2, offset: Offset(0, 1)), BoxShadow(color: Color(0x47000000), blurRadius: 56, spreadRadius: -20, offset: Offset(0, 24))];

  // Motion: fast start, long soft settle (the portfolio's ease.out).
  static const ease = Cubic(0.22, 1, 0.36, 1);
  static const durFast = Duration(milliseconds: 400);
  static const durBase = Duration(milliseconds: 800);

  // Type
  static const mono = 'Menlo';
  static const _tab = [FontFeature.tabularFigures()];
  static const display = TextStyle(fontSize: 34, fontWeight: FontWeight.w600, letterSpacing: -1.0, color: ink, height: 1.15);
  static const title = TextStyle(fontSize: 22, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: ink, height: 1.2);
  static const headline = TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: ink);
  static const body = TextStyle(fontSize: 15, color: ink, height: 1.45);
  static const bodyMuted = TextStyle(fontSize: 15, color: ink2, height: 1.45);
  static const label = TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: ink2);
  static const caption = TextStyle(fontSize: 12, color: ink3, height: 1.35);
  static const metric = TextStyle(fontSize: 40, fontWeight: FontWeight.w600, letterSpacing: -0.8, color: ink, fontFeatures: _tab, height: 1.05);
  static const imei = TextStyle(fontFamily: mono, fontSize: 12, fontWeight: FontWeight.w600, color: ink, fontFeatures: _tab, letterSpacing: 0.2);

  static BoxDecoration card({Color color = surface}) => BoxDecoration(color: color, borderRadius: BorderRadius.circular(rLg), border: Border.all(color: line), boxShadow: shadow1);

  static ThemeData theme() {
    final scheme = ColorScheme.fromSeed(seedColor: primary, brightness: Brightness.light).copyWith(
      primary: primary,
      onPrimary: Colors.white,
      primaryContainer: primarySoft,
      onPrimaryContainer: primary,
      secondaryContainer: primarySoft,
      onSecondaryContainer: primary,
      surface: surface,
      onSurface: ink,
      onSurfaceVariant: ink2,
      outline: lineStrong,
      outlineVariant: line,
      error: danger,
    );
    const controlShape = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(rSm)));
    const buttonText = TextStyle(fontSize: 15, fontWeight: FontWeight.w600);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: canvas,
      splashFactory: InkSparkle.splashFactory,
      textTheme: const TextTheme(
        displaySmall: display,
        titleLarge: title,
        titleMedium: headline,
        bodyLarge: body,
        bodyMedium: body,
        labelLarge: buttonText,
        bodySmall: caption,
      ),
      appBarTheme: const AppBarTheme(backgroundColor: canvas, surfaceTintColor: Colors.transparent, foregroundColor: ink, elevation: 0, scrolledUnderElevation: 0, centerTitle: true, titleTextStyle: headline),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white, minimumSize: const Size(44, 48), padding: const EdgeInsets.symmetric(horizontal: 20), shape: controlShape, textStyle: buttonText, elevation: 0)),
      outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(foregroundColor: ink, minimumSize: const Size(44, 48), padding: const EdgeInsets.symmetric(horizontal: 20), shape: controlShape, side: const BorderSide(color: lineStrong), textStyle: buttonText)),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: primary, minimumSize: const Size(44, 44), shape: controlShape, textStyle: buttonText)),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: sunken,
        labelStyle: label,
        hintStyle: const TextStyle(color: ink3),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(rSm), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(rSm), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(rSm), borderSide: const BorderSide(color: primary, width: 1.5)),
      ),
      dialogTheme: DialogThemeData(backgroundColor: surface, surfaceTintColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(rLg)), titleTextStyle: title, contentTextStyle: bodyMuted),
      bottomSheetTheme: const BottomSheetThemeData(backgroundColor: surface, surfaceTintColor: Colors.transparent, dragHandleColor: lineStrong, shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(rLg)))),
      snackBarTheme: SnackBarThemeData(backgroundColor: ink, contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500), behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(rMd))),
      dividerTheme: const DividerThemeData(color: line, thickness: 1, space: 1),
    );
  }
}

/// Verified / Review / Retake pill, identical to `.status` on the dashboard.
class MSStatusChip extends StatelessWidget {
  const MSStatusChip.verified({super.key}) : label = 'Verified', fg = MS.success, bg = MS.successSoft;
  const MSStatusChip.review({super.key}) : label = 'Review', fg = MS.warning, bg = MS.warningSoft;
  const MSStatusChip.retake({super.key}) : label = 'Retake', fg = MS.danger, bg = MS.dangerSoft;
  final String label;
  final Color fg;
  final Color bg;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(label, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w600)),
      );
}

/// Sunken stat tile: big tabular number with a label underneath.
class MSStatTile extends StatelessWidget {
  const MSStatTile({required this.value, required this.label, this.tone, super.key});
  final String value;
  final String label;
  final Color? tone;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(color: MS.sunken, borderRadius: BorderRadius.circular(MS.rMd)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: MS.metric.copyWith(fontSize: 28, color: tone ?? MS.ink)),
          const SizedBox(height: 2),
          Text(label, style: MS.label),
        ]),
      );
}

/// Fades and lifts its child in on first build, on the shared ease. Same
/// motion as `.reveal` on the dashboard; skipped when reduce-motion is on.
class MSReveal extends StatelessWidget {
  const MSReveal({required this.child, this.index = 0, super.key});
  final Widget child;
  final int index;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return child;
    final delay = index * 60;
    final total = MS.durBase.inMilliseconds + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      builder: (_, t, c) {
        final p = MS.ease.transform(((t * total - delay) / MS.durBase.inMilliseconds).clamp(0.0, 1.0));
        return Opacity(opacity: p, child: Transform.translate(offset: Offset(0, 24 * (1 - p)), child: c));
      },
      child: child,
    );
  }
}

/// The portfolio's availability dot: a solid green dot with a soft ping.
class MSLiveDot extends StatefulWidget {
  const MSLiveDot({super.key});
  @override
  State<MSLiveDot> createState() => _MSLiveDotState();
}

class _MSLiveDotState extends State<MSLiveDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 14,
        height: 14,
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) {
            final p = MediaQuery.of(context).disableAnimations ? 0.0 : MS.ease.transform(_c.value);
            return Stack(alignment: Alignment.center, children: [
              Container(width: 8 + 6 * p, height: 8 + 6 * p, decoration: BoxDecoration(shape: BoxShape.circle, color: MS.available.withValues(alpha: .5 * (1 - p)))),
              Container(width: 8, height: 8, decoration: const BoxDecoration(shape: BoxShape.circle, color: MS.available)),
            ]);
          },
        ),
      );
}
