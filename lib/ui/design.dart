import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class Colorset {
  static const canvas = Color(0xff111114);
  static const rail = Color(0xff16161a);
  static const surface = Color(0xff1a1a20);
  static const raised = Color(0xff222229);
  static const stroke = Color(0xff2c2b33);
  static const ink = Color(0xfff4f0f0);
  static const secondary = Color(0xffaaa6b3);
  static const muted = Color(0xff8d8997);
  static const accent = Color(0xffffa978);
  static const amberPanel = Color(0xff342722);
  static const green = Color(0xff84d6b0);
  static const blue = Color(0xff98b8ff);
  static const purple = Color(0xffc1a8fa);
  static const danger = Color(0xffff9799);
  static const mono = 'JetBrains Mono';
  static const fallback = ['Noto Sans SC'];
}

ThemeData workspaceTheme() {
  const scheme = ColorScheme.dark(
    primary: Colorset.accent,
    onPrimary: Color(0xff211510),
    surface: Colorset.surface,
    onSurface: Colorset.ink,
    error: Colorset.danger,
    outline: Colorset.stroke,
    outlineVariant: Colorset.stroke,
  );
  final borders = OutlineInputBorder(
    borderRadius: BorderRadius.circular(9),
    borderSide: const BorderSide(color: Colorset.stroke),
  );
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: Colorset.canvas,
    colorScheme: scheme,
    fontFamily: 'Inter',
    fontFamilyFallback: Colorset.fallback,
    visualDensity: VisualDensity.standard,
    dividerColor: Colorset.stroke,
    dividerTheme: const DividerThemeData(color: Colorset.stroke, thickness: 1),
    splashFactory: NoSplash.splashFactory,
    textSelectionTheme: TextSelectionThemeData(
      selectionColor: Colorset.accent.withValues(alpha: .28),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colorset.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: const BorderSide(color: Colorset.stroke),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      filled: true,
      fillColor: Colorset.canvas,
      hintStyle: const TextStyle(color: Colorset.muted, fontSize: 13),
      labelStyle: const TextStyle(color: Colorset.secondary, fontSize: 13),
      border: borders,
      enabledBorder: borders,
      focusedBorder: borders.copyWith(
        borderSide: const BorderSide(color: Colorset.accent),
      ),
      isDense: true,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: Colorset.raised,
        borderRadius: BorderRadius.circular(7),
      ),
      textStyle: const TextStyle(
        fontSize: 12,
        color: Colorset.ink,
        fontFamilyFallback: Colorset.fallback,
      ),
      waitDuration: const Duration(milliseconds: 350),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Colorset.raised,
      contentTextStyle: const TextStyle(
        color: Colorset.ink,
        fontFamilyFallback: Colorset.fallback,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  );
}

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding,
    this.color = Colorset.surface,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color color;

  @override
  Widget build(BuildContext context) => Material(
    color: color,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: Colorset.stroke),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Padding(
      padding: const EdgeInsets.all(1).add(padding ?? EdgeInsets.zero),
      child: child,
    ),
  );
}

class GlyphTile extends StatelessWidget {
  const GlyphTile(
    this.icon, {
    super.key,
    this.color = Colorset.accent,
    this.size = 42,
  });

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color.withValues(alpha: .105),
      border: Border.all(color: color.withValues(alpha: .16)),
      borderRadius: BorderRadius.circular(size > 36 ? 11 : 8),
    ),
    alignment: Alignment.center,
    child: Icon(icon, size: size > 36 ? 20 : 16, color: color),
  );
}

enum ButtonStyleKind { primary, outlined, text }

class ActionButton extends StatelessWidget {
  const ActionButton(
    this.label, {
    super.key,
    this.icon,
    this.onPressed,
    this.kind = ButtonStyleKind.outlined,
    this.small = false,
    this.color,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final ButtonStyleKind kind;
  final bool small;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final primary = kind == ButtonStyleKind.primary;
    final outlined = kind == ButtonStyleKind.outlined;
    final fore = color ?? (primary ? const Color(0xff211510) : Colorset.ink);
    final style = TextButton.styleFrom(
      foregroundColor: fore,
      backgroundColor: primary ? Colorset.accent : Colors.transparent,
      disabledForegroundColor: Colorset.muted.withValues(alpha: .62),
      disabledBackgroundColor: primary ? Colorset.raised : Colors.transparent,
      overlayColor: primary ? const Color(0xff623820) : Colorset.secondary,
      side: outlined
          ? const BorderSide(color: Color(0xff423b42))
          : BorderSide.none,
      textStyle: TextStyle(
        fontSize: small ? 12 : 13,
        fontWeight: FontWeight.w600,
        fontFamily: 'Inter',
        fontFamilyFallback: Colorset.fallback,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: small ? 10 : 14,
        vertical: small ? 6 : 10,
      ),
      minimumSize: Size(0, small ? 31 : 40),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );
    final glyph = icon;
    return TextButton(
      onPressed: onPressed,
      style: style,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (glyph != null) ...[
            Icon(glyph, size: small ? 14 : 16),
            const SizedBox(width: 7),
          ],
          Flexible(
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }
}

class IconAction extends StatelessWidget {
  const IconAction(
    this.icon,
    this.label,
    this.onPressed, {
    super.key,
    this.color,
    this.size = 33,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    tooltip: label,
    color: color ?? Colorset.secondary,
    iconSize: 16,
    padding: EdgeInsets.zero,
    constraints: BoxConstraints.tightFor(width: size, height: size),
    style: IconButton.styleFrom(
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
    ),
    icon: Icon(icon),
  );
}

class Pill extends StatelessWidget {
  const Pill(
    this.label, {
    super.key,
    this.color = Colorset.secondary,
    this.dot = false,
  });

  final String label;
  final Color color;
  final bool dot;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(5),
      color: color.withValues(alpha: .09),
      border: Border.all(color: color.withValues(alpha: .13)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dot) ...[StatusDot(color), const SizedBox(width: 6)],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    ),
  );
}

class StatusDot extends StatelessWidget {
  const StatusDot(this.color, {super.key, this.size = 6});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
  );
}

class PageTitle extends StatelessWidget {
  const PageTitle(
    this.title,
    this.subtitle, {
    super.key,
    this.actions = const [],
  });

  final String title;
  final String subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final text = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            subtitle,
            style: const TextStyle(
              color: Colorset.secondary,
              fontSize: 13,
              height: 1.6,
            ),
          ),
        ],
      );
      if (actions.isEmpty) return text;
      final buttons = Wrap(spacing: 8, runSpacing: 8, children: actions);
      if (constraints.maxWidth < 570) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [text, const SizedBox(height: 14), buttons],
        );
      }
      return Row(
        children: [
          Expanded(child: text),
          const SizedBox(width: 14),
          buttons,
        ],
      );
    },
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.icon, this.trailing});
  final String title;
  final IconData? icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (icon case final glyph?) ...[
        Icon(glyph, size: 18, color: Colorset.accent),
        const SizedBox(width: 9),
      ],
      Expanded(
        child: Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ),
      ?trailing,
    ],
  );
}

class EmptyPanel extends StatelessWidget {
  const EmptyPanel(
    this.icon,
    this.title,
    this.detail, {
    super.key,
    this.action,
  });

  final IconData icon;
  final String title;
  final String detail;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlyphTile(icon, size: 46),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          ),
          const SizedBox(height: 5),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colorset.secondary,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          if (action case final widget?) ...[
            const SizedBox(height: 14),
            widget,
          ],
        ],
      ),
    ),
  );
}

class SearchBox extends StatelessWidget {
  const SearchBox({
    super.key,
    required this.hint,
    required this.onChanged,
    this.autofocus = false,
  });

  final String hint;
  final ValueChanged<String> onChanged;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => TextField(
    autofocus: autofocus,
    onChanged: onChanged,
    style: const TextStyle(fontSize: 13),
    decoration: InputDecoration(
      hintText: hint,
      prefixIcon: const Icon(
        LucideIcons.search,
        color: Colorset.muted,
        size: 16,
      ),
    ),
  );
}

void feedback(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      width: MediaQuery.sizeOf(context).width > 600 ? 430 : null,
    ),
  );
}

Future<bool> confirmAction(
  BuildContext context,
  String title,
  String message,
  String action, {
  bool destructive = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          ActionButton(
            '取消',
            kind: ButtonStyleKind.text,
            onPressed: () => Navigator.pop(context, false),
          ),
          ActionButton(
            action,
            kind: ButtonStyleKind.primary,
            color: destructive ? const Color(0xff651c22) : null,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    ) ??
    false;

class FormDialog extends StatelessWidget {
  const FormDialog({
    super.key,
    required this.title,
    required this.child,
    required this.actions,
    this.icon,
  });

  final String title;
  final Widget child;
  final List<Widget> actions;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
    title: Row(
      children: [
        if (icon case final value?) ...[
          GlyphTile(value, size: 33),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
    content: SizedBox(width: 450, child: child),
    actions: actions,
  );
}
