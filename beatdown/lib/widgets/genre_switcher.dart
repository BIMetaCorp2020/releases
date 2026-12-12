import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/core_providers.dart';
import '../theme/themes.dart';
import 'genre_widgets.dart';

/// A poster for one genre, always drawn in that genre's own theme regardless
/// of the theme around it.
class GenreCard extends StatelessWidget {
  const GenreCard({
    super.key,
    required this.genre,
    required this.onTap,
    this.selected = false,
    this.compact = false,
    this.footer,
  });

  final Genre genre;
  final VoidCallback onTap;
  final bool selected;
  final bool compact;

  /// Shown under the blurb (e.g. an Enter button on the selected card).
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: themeDataFor(genre),
      child: Builder(
        builder: (context) {
          final t = context.gt;
          final c = t.colors;
          final shape = t.panelShape(genre.index + 1);
          final stripe = t.decor.topStripe(c);
          return Semantics(
            container: true,
            button: true,
            selected: selected,
            label: '${t.title}. ${t.blurb}',
            onTap: onTap,
            child: AnimatedContainer(
              duration: t.motion.medium,
              decoration: ShapeDecoration(
                shape: shape,
                shadows: [
                  if (selected)
                    BoxShadow(
                      color: c.accent.withValues(alpha: 0.5),
                      blurRadius: t.button.glow > 0 ? 22 : 0,
                      spreadRadius: 2,
                    ),
                ],
              ),
              child: ClipPath(
                clipper: ShapeBorderClipper(shape: shape),
                child: Stack(
                  children: [
                    Positioned.fill(child: CustomPaint(painter: t.decor.backdrop(c, 0.35))),
                    if (stripe != null)
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: t.decor.topStripeHeight,
                        child: CustomPaint(painter: stripe),
                      ),
                    Positioned.fill(
                      child: CustomPaint(
                        foregroundPainter: _Outline(
                          shape,
                          selected ? c.accent : c.border.withValues(alpha: 0.6),
                          selected ? 3 : 1,
                        ),
                      ),
                    ),
                    Material(
                      type: MaterialType.transparency,
                      child: InkWell(
                        excludeFromSemantics: true,
                        onTap: () {
                          Fx.tap(context);
                          onTap();
                        },
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(18, compact ? 14 : 20, 18, compact ? 12 : 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
                            children: [
                              ExcludeSemantics(
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(t.title, style: t.headline(compact ? 30 : 46, color: c.accentText)),
                                      ),
                                    ),
                                    if (selected) BdIcon(BdIcons.check, color: c.accentText, size: 24),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 2),
                              ExcludeSemantics(
                                child: Tagline(t.blurb.toLowerCase(), size: compact ? 14 : 16, color: c.text),
                              ),
                              if (!compact) ...[
                                const SizedBox(height: 6),
                                ExcludeSemantics(
                                  child: Text(
                                    '${t.vocab('competitors')}  /  ${t.vocab('units')}  /  ${t.vocab('battles')}',
                                    style: t.label(12, color: c.textMuted),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                              if (footer != null) ...[const SizedBox(height: 10), footer!],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Outline extends CustomPainter {
  _Outline(this.shape, this.color, this.width);
  final ShapeBorder shape;
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    shape.getOuterPath((Offset.zero & size).deflate(width / 2)),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = color,
  );

  @override
  bool shouldRepaint(_Outline old) => old.color != color || old.width != width;
}

/// Opens the genre switcher sheet. Picking a genre swaps the whole app.
Future<void> showGenreSwitcher(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: false,
    builder: (context) => const _SwitcherSheet(),
  );
}

class _SwitcherSheet extends ConsumerWidget {
  const _SwitcherSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.gt;
    final current = ref.watch(activeGenreProvider);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('SWITCH ARENA', style: t.headline(26)),
            const SizedBox(height: 4),
            Text('Each arena keeps its own ranks, history and cups.', style: t.body(14, color: t.colors.textMuted)),
            const SizedBox(height: 14),
            for (final g in Genre.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GenreCard(
                  genre: g,
                  compact: true,
                  selected: g == current,
                  onTap: () {
                    ref.read(genreProvider.notifier).select(g);
                    Navigator.of(context).pop();
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Top-bar button showing the current genre; opens the switcher.
class GenreSwitchButton extends StatelessWidget {
  const GenreSwitchButton({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    return Semantics(
      container: true,
      button: true,
      label: 'Switch arena. Current: ${t.title}',
      excludeSemantics: true,
      child: InkWell(
        customBorder: t.chipShape,
        onTap: () {
          Fx.tap(context);
          showGenreSwitcher(context);
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: ShapeDecoration(
            color: c.card.withValues(alpha: 0.85),
            shape: t.chipShape is OutlinedBorder
                ? (t.chipShape as OutlinedBorder).copyWith(side: BorderSide(color: c.accentText))
                : t.chipShape,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(t.title, style: t.label(13, color: c.accentText)),
              const SizedBox(width: 6),
              BdIcon(BdIcons.swap, size: 16, color: c.accentText),
            ],
          ),
        ),
      ),
    );
  }
}

/// Screen header: optional back button, title, optional LIVE tag, genre switcher.
class GenreTopBar extends StatelessWidget {
  const GenreTopBar({
    super.key,
    required this.title,
    this.live = false,
    this.onBack,
    this.switcher = true,
    this.logo = false,
  });
  final String title;
  final bool live;
  final VoidCallback? onBack;
  final bool switcher;

  /// Show the mic mark before the title.
  final bool logo;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Row(
        children: [
          if (onBack != null) ...[
            GenreIconButton(icon: BdIcons.back, label: 'Back', onPressed: onBack),
            const SizedBox(width: 10),
          ],
          if (logo) ...[BdIcon(BdIcons.mic, size: 26, color: t.colors.accentText), const SizedBox(width: 6)],
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Semantics(header: true, child: Text(title, maxLines: 1, style: t.headline(28))),
            ),
          ),
          if (live) ...[const SizedBox(width: 10), const LiveTag()],
          const Spacer(),
          if (switcher) const GenreSwitchButton(),
        ],
      ),
    );
  }
}

/// A quick full-screen wipe in the new genre's colour whenever the genre
/// changes, on top of the cross-fading theme.
class GenreSwapFlash extends ConsumerStatefulWidget {
  const GenreSwapFlash({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<GenreSwapFlash> createState() => _GenreSwapFlashState();
}

class _GenreSwapFlashState extends ConsumerState<GenreSwapFlash> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  Genre? _to;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(genreProvider, (prev, next) {
      if (prev != null && next != null && prev != next) {
        _to = next;
        _c.forward(from: 0);
      }
    });
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) {
                final to = _to;
                if (to == null || !_c.isAnimating) return const SizedBox.shrink();
                final theme = themeFor(to);
                // Band sweeps down the screen: in during the first half, out during the second.
                final v = _c.value;
                final top = Curves.easeInCubic.transform(((v - 0.45) / 0.55).clamp(0.0, 1.0));
                final bottom = Curves.easeOutCubic.transform((v / 0.55).clamp(0.0, 1.0));
                return LayoutBuilder(
                  builder: (context, box) {
                    final h = box.maxHeight;
                    return Stack(
                      children: [
                        Positioned(
                          left: 0,
                          right: 0,
                          top: h * top,
                          height: h * (bottom - top),
                          child: ColoredBox(
                            color: theme.colors.accent,
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  theme.title,
                                  maxLines: 1,
                                  style: theme.headline(72, color: theme.colors.onAccent),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
