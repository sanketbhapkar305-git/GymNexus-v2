// Shared widgets reproducing the mockup components.
import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repository.dart';
import '../../logic/calc.dart';
import '../theme.dart';
import '../format.dart';

/// White rounded card (radius 18).
class GxCard extends StatelessWidget {
  const GxCard({super.key, required this.child, this.padding, this.color, this.gradient, this.onTap, this.leftBorder});
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final List<Color>? gradient;
  final VoidCallback? onTap;
  final Color? leftBorder;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    Widget inner = Padding(padding: padding ?? const EdgeInsets.fromLTRB(14, 12, 14, 12), child: child);
    if (leftBorder != null) {
      inner = Container(
          decoration: BoxDecoration(border: Border(left: BorderSide(color: leftBorder!, width: 5))),
          child: inner);
    }
    return Container(
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? pal.card) : null,
        gradient: gradient == null ? null : GX.grad(gradient!),
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [BoxShadow(color: Color(0x14281E50), blurRadius: 3, offset: Offset(0, 1))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(onTap: onTap, child: inner),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, required this.bg, required this.fg, this.icon});
  final String text;
  final Color bg, fg;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 14, color: fg), const SizedBox(width: 3)],
          Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
        ]),
      );
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key, this.partPaid = false, this.label});
  final MemberStatus status;
  final bool partPaid;
  final String? label;
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = statusColors(status, partPaid: partPaid, dark: context.isDark);
    final text = label ??
        (partPaid && status != MemberStatus.frozen && status != MemberStatus.noPlan
            ? 'Part paid'
            : statusLabel(status));
    return Pill(text, bg: bg, fg: fg);
  }
}

/// Avatar: photo or initials on gradient.
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.photoPath, this.size = 40, this.border = false});
  final String name;
  final String? photoPath;
  final double size;
  final bool border;
  @override
  Widget build(BuildContext context) {
    final hasPhoto = photoPath != null && photoPath!.isNotEmpty && File(photoPath!).existsSync();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: hasPhoto ? null : GX.grad(GX.gradientFor(name)),
        border: border ? Border.all(color: Colors.white.withValues(alpha: 0.3), width: 3) : null,
        image: hasPhoto ? DecorationImage(image: FileImage(File(photoPath!)), fit: BoxFit.cover) : null,
      ),
      alignment: Alignment.center,
      child: hasPhoto
          ? null
          : Text(initials(name),
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: size * 0.35)),
    );
  }
}

/// Small rounded icon box with soft background (mockup .ib).
class IconBox extends StatelessWidget {
  const IconBox(this.icon, {super.key, required this.bg, required this.fg, this.onTap, this.size = 34, this.tooltip});
  final IconData icon;
  final Color bg, fg;
  final VoidCallback? onTap;
  final double size;
  final String? tooltip;
  @override
  Widget build(BuildContext context) {
    final w = Material(
      color: bg,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: onTap,
        child: SizedBox(width: size, height: size, child: Icon(icon, size: 19, color: fg)),
      ),
    );
    return tooltip == null ? w : Tooltip(message: tooltip!, child: w);
  }
}

/// Pairs of soft background / strong foreground for icon boxes.
class Soft {
  static (Color, Color) mint(BuildContext c) =>
      c.isDark ? (const Color(0xFF1F4A3B), const Color(0xFF9FE3C4)) : (GX.mintS, const Color(0xFF1E6A4B));
  static (Color, Color) peach(BuildContext c) =>
      c.isDark ? (const Color(0xFF57361F), const Color(0xFFFFC9A3)) : (GX.peachS, const Color(0xFF8A4316));
  static (Color, Color) coral(BuildContext c) =>
      c.isDark ? (const Color(0xFF5A262C), const Color(0xFFFFB4B9)) : (GX.coralS, const Color(0xFF8C2830));
  static (Color, Color) sky(BuildContext c) =>
      c.isDark ? (const Color(0xFF1F3A57), const Color(0xFFB8D8F5)) : (GX.skyS, const Color(0xFF1E5786));
  static (Color, Color) lav(BuildContext c) => (c.pal.primaryS, c.pal.primaryD);
  static (Color, Color) butter(BuildContext c) =>
      c.isDark ? (const Color(0xFF574A1F), const Color(0xFFF5E5B3)) : (GX.butterS, const Color(0xFF6B5012));
}

IconBox softIcon(BuildContext c, IconData i, (Color, Color) col, {VoidCallback? onTap, String? tooltip}) =>
    IconBox(i, bg: col.$1, fg: col.$2, onTap: onTap, tooltip: tooltip);

/// Gradient stat tile with count-up animation.
class StatTile extends StatelessWidget {
  const StatTile(
      {super.key, required this.icon, required this.value, required this.label, required this.gradient, this.onTap});
  final IconData icon;
  final num value;
  final String label;
  final List<Color> gradient;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(gradient: GX.grad(gradient), borderRadius: BorderRadius.circular(18)),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Stack(children: [
            Positioned(
              right: -18,
              top: -18,
              child: Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.14))),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(icon, color: Colors.white.withValues(alpha: 0.9), size: 22),
                const SizedBox(height: 4),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: value.toDouble()),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => Text('${v.round()}',
                      style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700)),
                ),
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 11.5)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Simple vertical bar chart (CustomPainter).
class BarChart extends StatelessWidget {
  const BarChart(
      {super.key, required this.values, required this.labels, this.height = 90, this.color, this.highlightLast = true});
  final List<double> values;
  final List<String> labels;
  final double height;
  final Color? color;
  final bool highlightLast;
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Column(children: [
      SizedBox(
        height: height,
        width: double.infinity,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeOutCubic,
          builder: (_, t, _) => CustomPaint(
            painter: _BarPainter(values, t, color ?? (context.isDark ? const Color(0xFF4B4390) : const Color(0xFFB9B0EE)),
                highlightLast ? pal.primary : null),
          ),
        ),
      ),
      const SizedBox(height: 4),
      Row(
          children: labels
              .map((l) => Expanded(
                  child: Text(l, textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: pal.muted))))
              .toList()),
    ]);
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter(this.values, this.t, this.color, this.last);
  final List<double> values;
  final double t;
  final Color color;
  final Color? last;
  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final maxV = values.fold<double>(0, math.max);
    final slot = size.width / values.length;
    final w = math.min(slot * 0.62, 44.0);
    for (var i = 0; i < values.length; i++) {
      final h = maxV <= 0 ? 3.0 : math.max(3.0, values[i] / maxV * size.height * t);
      final x = slot * i + (slot - w) / 2;
      final paint = Paint()..color = (last != null && i == values.length - 1) ? last! : color;
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x, size.height - h, w, h), const Radius.circular(8)), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _BarPainter old) => old.values != values || old.t != t;
}

const donutColors = [
  Color(0xFF6C5DD3),
  Color(0xFF3A9F78),
  Color(0xFFDD7F45),
  Color(0xFF3C8BCB),
  Color(0xFFC9982A),
  Color(0xFFD2525A),
  Color(0xFF8A8FA8),
];

class Donut extends StatelessWidget {
  const Donut({super.key, required this.values, this.size = 118, this.center});
  final List<double> values;
  final double size;
  final Widget? center;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 900),
          builder: (_, t, child) =>
              CustomPaint(painter: _DonutPainter(values, t, context.pal.soft), child: child),
          child: Center(child: center),
        ),
      );
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.values, this.t, this.empty);
  final List<double> values;
  final double t;
  final Color empty;
  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<double>(0, (a, b) => a + b);
    final stroke = size.width * 0.19;
    final rect = Offset(stroke / 2, stroke / 2) & Size(size.width - stroke, size.height - stroke);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    if (total <= 0) {
      canvas.drawArc(rect, 0, math.pi * 2, false, p..color = empty);
      return;
    }
    var start = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweep = values[i] / total * math.pi * 2 * t;
      canvas.drawArc(rect, start, sweep, false, p..color = donutColors[i % donutColors.length]);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => old.t != t || old.values != values;
}

/// Thin progress bar (mockup .bar).
class ProgressBar extends StatelessWidget {
  const ProgressBar({super.key, required this.value, required this.gradient});
  final double value;
  final List<Color> gradient;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: Container(
          height: 7,
          color: context.pal.soft,
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: value.clamp(0.0, 1.0),
            child: Container(decoration: BoxDecoration(gradient: GX.grad(gradient), borderRadius: BorderRadius.circular(5))),
          ),
        ),
      );
}

/// The always-enabled, bold, pinned primary save button.
class SaveBar extends StatelessWidget {
  const SaveBar({super.key, required this.label, required this.onPressed, this.icon = Icons.check_rounded});
  final String label;
  final VoidCallback onPressed;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Container(
      decoration: BoxDecoration(color: pal.card, border: Border(top: BorderSide(color: pal.line))),
      padding: EdgeInsets.fromLTRB(14, 10, 14, 14 + MediaQuery.of(context).viewPadding.bottom),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          boxShadow: [BoxShadow(color: GX.primaryD.withValues(alpha: 0.42), blurRadius: 16, offset: const Offset(0, 6))],
        ),
        child: SizedBox(
          height: 48,
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: pal.primary,
              foregroundColor: context.isDark ? const Color(0xFF15122E) : Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              textStyle: const TextStyle(fontFamily: 'IBMPlexSans', fontWeight: FontWeight.w700, fontSize: 15),
            ),
            onPressed: onPressed,
            icon: Icon(icon),
            label: Text(label),
          ),
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 8, 2, 6),
        child: Row(children: [
          Expanded(
              child: Text(text.toUpperCase(),
                  style: TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1, color: context.pal.muted))),
          ?trailing,
        ]),
      );
}

/// Tappable read-only date field using showDatePicker.
class DateField extends StatelessWidget {
  const DateField(
      {super.key,
      required this.label,
      required this.value,
      required this.onChanged,
      this.firstDate,
      this.lastDate,
      this.helpText,
      this.clearable = false});
  final String label;
  final int? value;
  final ValueChanged<int?> onChanged;
  final DateTime? firstDate, lastDate;
  final String? helpText;
  final bool clearable;
  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final init = value == null ? DateTime.now() : fromEpochDay(value!);
        final first = firstDate ?? DateTime(2000);
        final last = lastDate ?? DateTime(DateTime.now().year + 5);
        final d = await showDatePicker(
          context: context,
          initialDate: init.isBefore(first) ? first : (init.isAfter(last) ? last : init),
          firstDate: first,
          lastDate: last,
          helpText: helpText ?? label,
        );
        if (d != null) onChanged(epochDay(d));
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: clearable && value != null
              ? IconButton(icon: const Icon(Icons.close_rounded, size: 18), onPressed: () => onChanged(null))
              : const Icon(Icons.calendar_month_rounded, size: 20),
        ),
        child: Text(value == null ? 'Select' : fmtDay(value!),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
      ),
    );
  }
}

/// Location switcher pill for headers / app bars.
class LocationSwitcher extends StatelessWidget {
  const LocationSwitcher({super.key, this.dark = false, this.allowAll = false});
  final bool dark;
  final bool allowAll;
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final label = allowAll && app.allLocations ? 'All locations' : app.locationName;
    final fg = dark ? Colors.white : context.pal.ink;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => pickLocation(context, allowAll: allowAll),
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
        decoration: BoxDecoration(
            color: dark ? Colors.white.withValues(alpha: 0.12) : context.pal.soft,
            borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.location_on_rounded, size: 16, color: fg),
          const SizedBox(width: 3),
          Flexible(
              child: Text(label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg))),
          Icon(Icons.expand_more_rounded, size: 16, color: fg),
        ]),
      ),
    );
  }
}

Future<void> pickLocation(BuildContext context, {bool allowAll = false}) async {
  final app = context.read<AppState>();
  await showModalBottomSheet<void>(
    context: context,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text('Select location', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
        if (allowAll)
          ListTile(
            leading: const Icon(Icons.public_rounded),
            title: const Text('All locations'),
            trailing: app.allLocations ? const Icon(Icons.check_rounded) : null,
            onTap: () {
              app.selectLocation(null);
              Navigator.pop(c);
            },
          ),
        for (final l in app.locations)
          ListTile(
            leading: const Icon(Icons.location_on_rounded),
            title: Text(l.name),
            subtitle: l.address.isEmpty ? null : Text(l.address),
            trailing: (!app.allLocations || !allowAll) && l.id == app.locationId ? const Icon(Icons.check_rounded) : null,
            onTap: () {
              app.selectLocation(l.id);
              Navigator.pop(c);
            },
          ),
        const SizedBox(height: 8),
      ]),
    ),
  );
}

/// Title with muted location suffix (e.g. "Members · Baner").
class ScopedTitle extends StatelessWidget {
  const ScopedTitle(this.title, {super.key});
  final String title;
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return GestureDetector(
      onTap: app.locations.length > 1 ? () => pickLocation(context) : null,
      child: Text.rich(TextSpan(text: title, children: [
        TextSpan(
            text: '  · ${app.locationName}${app.locations.length > 1 ? ' ▾' : ''}',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.pal.muted)),
      ])),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.text, this.action});
  final IconData icon;
  final String text;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
        child: Column(children: [
          Icon(icon, size: 48, color: context.pal.muted),
          const SizedBox(height: 10),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: context.pal.muted)),
          if (action != null) ...[const SizedBox(height: 12), action!],
        ]),
      );
}

/// Gym logo: picked logo or the bundled GymNexus icon.
class GymLogo extends StatelessWidget {
  const GymLogo({super.key, this.size = 38});
  final double size;
  @override
  Widget build(BuildContext context) {
    final path = context.watch<AppState>().profile?.logoPath;
    final has = path != null && File(path).existsSync();
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.29),
      child: SizedBox(
        width: size,
        height: size,
        child: has
            ? Image.file(File(path), fit: BoxFit.cover)
            : Image.asset('assets/images/gymnexus_icon.png', fit: BoxFit.cover),
      ),
    );
  }
}

void snack(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), backgroundColor: error ? GX.coral : null));
}

Future<bool> confirm(BuildContext context, String title, String body,
    {String ok = 'Confirm', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: GX.coral, foregroundColor: Colors.white) : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// Hides amounts when "hide revenue" is enabled.
String maskMoney(BuildContext context, num v) {
  final app = context.read<AppState>();
  return app.hideRevenue ? '${app.profile?.currency ?? '₹'} •••••' : app.money(v);
}
