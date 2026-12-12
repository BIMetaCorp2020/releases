import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/genre_theme.dart';
import 'bd_icons.dart';
import 'beat_clock.dart';
import 'fx.dart';
import 'tap_fx.dart';

export '../theme/genre_theme.dart';
export 'bd_icons.dart';
export 'fx.dart';

/// Strokes the outline of a [ShapeBorder].
class _ShapeStrokePainter extends CustomPainter {
  _ShapeStrokePainter(this.shape, this.side);
  final ShapeBorder shape;
  final BorderSide side;

  @override
  void paint(Canvas canvas, Size size) {
    if (side.style == BorderStyle.none || side.width == 0) return;
    final rect = (Offset.zero & size).deflate(side.width / 2);
    canvas.drawPath(
      shape.getOuterPath(rect),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = side.width
        ..strokeJoin = StrokeJoin.round
        ..color = side.color,
    );
  }

  @override
  bool shouldRepaint(_ShapeStrokePainter old) => old.side != side || old.shape != shape;
}

/// Rebuilds on every beat for pulsing genres, once otherwise.
class BeatBuilder extends StatelessWidget {
  const BeatBuilder({super.key, required this.builder, this.child});
  final Widget Function(BuildContext context, double beat, Widget? child) builder;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    if (!context.gt.motion.pulses) return builder(context, 0, child);
    final beat = BeatClock.of(context);
    return AnimatedBuilder(
      animation: beat,
      child: child,
      builder: (context, child) => builder(context, beat.value, child),
    );
  }
}

/// The genre's painted background, filling its parent.
class GenreBackdrop extends StatelessWidget {
  const GenreBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    return RepaintBoundary(
      child: BeatBuilder(
        builder: (context, beat, _) => CustomPaint(painter: t.decor.backdrop(t.colors, beat), size: Size.infinite),
      ),
    );
  }
}

/// Page frame: backdrop, the genre's top stripe, safe areas.
class GenreScaffold extends StatelessWidget {
  const GenreScaffold({super.key, required this.child, this.bottom, this.safeBottom = true});
  final Widget child;

  /// Pinned under the content (e.g. a mini player).
  final Widget? bottom;
  final bool safeBottom;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final stripe = t.decor.topStripe(t.colors);
    return Scaffold(
      backgroundColor: t.colors.bg,
      body: Stack(
        children: [
          const Positioned.fill(child: GenreBackdrop()),
          SafeArea(
            bottom: safeBottom,
            child: Column(
              children: [
                if (stripe != null) CustomPaint(painter: stripe, size: Size(double.infinity, t.decor.topStripeHeight)),
                Expanded(child: child),
                ?bottom,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A themed surface. All card styling (shape, sheen, grain, glass, tape,
/// drips, glow) comes from the genre's decor.
class GenrePanel extends StatelessWidget {
  const GenrePanel({
    super.key,
    required this.child,
    this.kind = PanelKind.card,
    this.padding = const EdgeInsets.all(16),
    this.seed = 0,
    this.onTap,
    this.glass = true,
    this.ornaments = true,
    this.semanticLabel,
  });

  final Widget child;
  final PanelKind kind;
  final EdgeInsetsGeometry padding;

  /// Varies hand-made details (torn edges, drips, tape) between panels.
  final int seed;
  final VoidCallback? onTap;

  /// Allow backdrop blur for frosted genres. Turn off for long lists.
  final bool glass;
  final bool ornaments;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    final decor = t.decor;
    final shape = t.panelShape(seed);
    final feature = kind == PanelKind.feature;
    final fg = feature ? c.onFeature : c.text;
    var fill = feature ? c.feature : c.card;
    if (decor.frosted) fill = fill.withValues(alpha: glass ? 0.58 : 0.82);

    Widget content = Padding(
      padding: padding,
      child: DefaultTextStyle.merge(
        style: TextStyle(color: fg),
        child: IconTheme.merge(
          data: IconThemeData(color: fg),
          child: child,
        ),
      ),
    );
    if (onTap != null) {
      content = Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: shape,
          onTap: () {
            Fx.tap(context);
            onTap!();
          },
          child: content,
        ),
      );
    }
    Widget surface = CustomPaint(painter: decor.panelOverlay(c, kind, seed), child: content);
    surface = ColoredBox(color: fill, child: surface);
    if (decor.frosted && glass) {
      surface = BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14), child: surface);
    }
    final clipped = ClipPath(
      clipper: ShapeBorderClipper(shape: shape),
      child: surface,
    );

    Widget framed = BeatBuilder(
      child: clipped,
      builder: (context, beat, child) => DecoratedBox(
        decoration: ShapeDecoration(shape: shape, shadows: decor.panelGlow(c, kind, beat)),
        child: CustomPaint(
          foregroundPainter: _ShapeStrokePainter(shape, decor.panelBorder(c, kind, beat)),
          child: child,
        ),
      ),
    );
    final ornament = ornaments ? decor.panelOrnament(c, kind, seed) : null;
    if (ornament != null) framed = CustomPaint(foregroundPainter: ornament, child: framed);
    if (t.motion.tilt != 0) {
      framed = Transform.rotate(angle: t.motion.tilt * ((seed % 3) - 1), child: framed);
    }
    if (onTap != null || semanticLabel != null) {
      framed = Semantics(container: true, button: onTap != null, label: semanticLabel, child: framed);
    }
    if (onTap != null) framed = PressSquash(child: framed);
    return Entrance(child: framed);
  }
}

enum ButtonKind { primary, secondary, danger }

/// The genre's button. Shape, case, shadow/glow and press motion come from
/// the theme's [GenreButtonSpec]; taps fire the genre's haptic.
class GenreButton extends StatefulWidget {
  const GenreButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.kind = ButtonKind.primary,
    this.expand = false,
    this.compact = false,
    this.big = false,
    this.display,
  });

  /// Accessible name, and the visible text unless [display] is set.
  final String label;

  /// Shorter visible text when the full [label] will not fit.
  final String? display;
  final VoidCallback? onPressed;
  final BdIcons? icon;
  final ButtonKind kind;
  final bool expand;
  final bool compact;

  /// Fire the "big moment" feedback instead of a plain tap.
  final bool big;

  @override
  State<GenreButton> createState() => _GenreButtonState();
}

class _GenreButtonState extends State<GenreButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    final spec = t.button;
    final enabled = widget.onPressed != null;
    final primary = widget.kind == ButtonKind.primary;
    final tone = widget.kind == ButtonKind.danger ? c.danger : c.accentText;
    final fg = primary ? c.onAccent : tone;
    final fill = primary ? c.accent : c.card.withValues(alpha: 0.85);
    final height = widget.compact ? 44.0 : spec.height;
    final shown = widget.display ?? widget.label;
    final text = spec.uppercase ? shown.toUpperCase() : shown;
    final hard = spec.hardShadow;

    final shadows = <BoxShadow>[
      if (hard != null && primary) BoxShadow(color: c.secondary, offset: _down ? Offset.zero : hard),
      if (spec.glow > 0)
        BoxShadow(
          color: (primary ? c.accent : tone).withValues(alpha: primary ? 0.55 : 0.25),
          blurRadius: spec.glow,
        ),
    ];

    Widget button = AnimatedContainer(
      duration: t.motion.fast,
      curve: t.motion.curve,
      transform: hard != null && _down ? Matrix4.translationValues(hard.dx, hard.dy, 0) : Matrix4.identity(),
      constraints: BoxConstraints(minHeight: height, minWidth: 44),
      decoration: ShapeDecoration(shape: spec.shape, color: fill, shadows: shadows),
      child: CustomPaint(
        foregroundPainter: primary
            ? null
            : _ShapeStrokePainter(spec.shape, BorderSide(color: tone, width: spec.outlineWidth)),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: spec.shape,
            onTap: enabled
                ? () {
                    widget.big ? Fx.big(context) : Fx.tap(context);
                    widget.onPressed!();
                  }
                : null,
            onHighlightChanged: (v) => setState(() => _down = v),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: widget.compact ? 14 : 20, vertical: 8),
              child: Row(
                mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.icon != null) ...[
                    BdIcon(widget.icon!, size: widget.compact ? 18 : 20, color: fg),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        text,
                        maxLines: 1,
                        style: t.label(widget.compact ? spec.fontSize - 2 : spec.fontSize, color: fg),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    button = AnimatedScale(
      scale: _down && hard == null ? 0.96 : 1,
      duration: t.motion.fast,
      curve: t.motion.curve,
      child: button,
    );
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      child: Opacity(opacity: enabled ? 1 : 0.45, child: button),
    );
  }
}

/// Round/square icon button with a 44pt minimum target.
class GenreIconButton extends StatelessWidget {
  const GenreIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.filled = false,
    this.size = 44,
    this.color,
  });

  final BdIcons icon;

  /// Accessibility label.
  final String label;
  final VoidCallback? onPressed;
  final bool filled;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    final shape = t.radius >= 12 ? const CircleBorder() : t.chipShape;
    final fg = filled ? c.onAccent : (color ?? c.text);
    return Semantics(
      container: true,
      button: true,
      label: label,
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size,
        child: Material(
          color: filled ? c.accent : c.card.withValues(alpha: 0.8),
          shape: shape is OutlinedBorder
              ? shape.copyWith(side: filled ? BorderSide.none : BorderSide(color: c.border))
              : shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed == null
                ? null
                : () {
                    Fx.tap(context);
                    onPressed!();
                  },
            child: Center(
              child: BdIcon(icon, size: size * 0.48, color: fg),
            ),
          ),
        ),
      ),
    );
  }
}

/// Selectable chip (sub-genres, tabs, formats).
class GenreChip extends StatelessWidget {
  const GenreChip({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    final shape = t.chipShape;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        customBorder: shape,
        onTap: () {
          Fx.tap(context);
          onTap();
        },
        // 44pt tall target around a slimmer visual chip.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Center(
            widthFactor: 1,
            child: AnimatedContainer(
              duration: t.motion.medium,
              curve: t.motion.curve,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: ShapeDecoration(
                color: selected ? c.accent : c.card.withValues(alpha: 0.85),
                shape: shape is OutlinedBorder
                    ? shape.copyWith(side: BorderSide(color: selected ? c.accent : c.border))
                    : shape,
              ),
              child: Text(
                t.button.uppercase ? label.toUpperCase() : label,
                style: t.label(13, color: selected ? c.onAccent : c.text),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A competitor's initials in the genre's avatar shape.
class GenreAvatar extends StatelessWidget {
  const GenreAvatar({super.key, required this.initials, this.size = 44, this.ring, this.seed = 0});
  final String initials;
  final double size;

  /// Outline colour; defaults to the border colour.
  final Color? ring;
  final int seed;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    final ShapeBorder shape = t.radius >= 12 ? const CircleBorder() : t.panelShape(seed + 3);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        foregroundPainter: _ShapeStrokePainter(shape, BorderSide(color: ring ?? c.border, width: ring == null ? 1 : 2)),
        child: ClipPath(
          clipper: ShapeBorderClipper(shape: shape),
          child: ColoredBox(
            color: c.cardAlt,
            child: Center(
              child: Text(
                initials,
                textScaler: TextScaler.noScaling,
                style: t.label(size * 0.36, color: c.text),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A tagline in the genre's hand, tilted if the genre tilts.
class Tagline extends StatelessWidget {
  const Tagline(this.text, {super.key, this.size = 16, this.color});
  final String text;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    return Transform.rotate(
      angle: t.fonts.taglineTilt,
      alignment: Alignment.centerLeft,
      child: Text(text, style: t.tagline(size, color: color)),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 10),
      child: Row(
        children: [
          Container(width: 4, height: 18, color: t.colors.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                t.button.uppercase ? title.toUpperCase() : title,
                style: t.label(17),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Blinking LIVE tag.
class LiveTag extends StatelessWidget {
  const LiveTag({super.key, this.label = 'LIVE'});
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: ShapeDecoration(shape: t.chipShape, color: c.accent),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: c.onAccent, shape: BoxShape.circle),
          ).animate(onPlay: (a) => a.repeat(reverse: true)).fade(begin: 1, end: 0.2, duration: 600.ms),
          const SizedBox(width: 5),
          Text(label, style: t.label(11, color: c.onAccent)),
        ],
      ),
    );
  }
}

/// Head-to-head split bar: A's share in the accent colour, B's in the secondary.
class VoteBar extends StatelessWidget {
  const VoteBar({super.key, required this.shareA, this.height = 8, this.colorA, this.colorB});

  /// 0..1.
  final double shareA;
  final double height;
  final Color? colorA;
  final Color? colorB;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.5, end: shareA.clamp(0.0, 1.0)),
      duration: t.motion.slow,
      curve: t.motion.curve,
      builder: (context, v, _) => ClipPath(
        clipper: ShapeBorderClipper(shape: t.chipShape),
        child: SizedBox(
          height: height,
          child: Row(
            children: [
              Expanded(
                flex: (v * 1000).round() + 1,
                child: ColoredBox(color: colorA ?? c.accent),
              ),
              const SizedBox(width: 2),
              Expanded(
                flex: ((1 - v) * 1000).round() + 1,
                child: ColoredBox(color: colorB ?? c.secondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Single-value meter (skills, spots filled, hype).
class GenreMeter extends StatelessWidget {
  const GenreMeter({super.key, required this.value, this.height = 8, this.color});
  final double value;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
      duration: t.motion.slow,
      curve: t.motion.curve,
      builder: (context, v, _) => ClipPath(
        clipper: ShapeBorderClipper(shape: t.chipShape),
        child: Container(
          height: height,
          color: c.cardAlt,
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: v,
            child: ColoredBox(color: color ?? c.accent, child: const SizedBox.expand()),
          ),
        ),
      ),
    );
  }
}

/// Small label/value pair.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.color});
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final inherited = DefaultTextStyle.of(context).style.color ?? t.colors.text;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value, style: t.number(22, color: color ?? inherited)),
        ),
        const SizedBox(height: 2),
        Text(
          label.toUpperCase(),
          style: t.body(11, color: inherited.withValues(alpha: 0.82), bold: true),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

OverlayEntry? _toastEntry;
Timer? _toastTimer;

/// Shows a short themed message at the top of the screen (clear of the tab
/// bar and bottom buttons). A new toast replaces the current one.
void showToast(BuildContext context, String message) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  _toastTimer?.cancel();
  _toastEntry?.remove();
  final entry = OverlayEntry(
    builder: (context) {
      final t = context.gt;
      return Positioned(
        top: MediaQuery.paddingOf(context).top + t.decor.topStripeHeight + 8,
        left: 16,
        right: 16,
        child: IgnorePointer(
          child: Semantics(
            liveRegion: true,
            child: GenrePanel(
              kind: PanelKind.feature,
              seed: 8,
              ornaments: false,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Text(message, style: t.body(15, color: t.colors.onFeature, bold: true)),
            ),
          ).animate().fadeIn(duration: t.motion.fast).slideY(begin: -0.4, end: 0, curve: t.motion.curve),
        ),
      );
    },
  );
  _toastEntry = entry;
  overlay.insert(entry);
  _toastTimer = Timer(const Duration(milliseconds: 1900), () {
    entry.remove();
    if (identical(_toastEntry, entry)) _toastEntry = null;
  });
}
