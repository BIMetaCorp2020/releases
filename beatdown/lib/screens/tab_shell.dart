import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/genre_widgets.dart';
import 'battle_launcher.dart';

/// Index of the visible tab branch (0 lobby, 1 beats, 2 ranks, 3 cups, 4 me).
class TabIndex extends Notifier<int> {
  @override
  int build() => 0;
  void set(int i) => state = i;
}

final tabIndexProvider = NotifierProvider<TabIndex, int>(TabIndex.new);

const _barHeight = 62.0;
const _raise = 20.0;

/// Hosts the five tab branches under the custom tab bar.
class TabShell extends ConsumerWidget {
  const TabShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keep the provider in step with the router (deep links, redirects).
    if (ref.read(tabIndexProvider) != shell.currentIndex) {
      Future.microtask(() => ref.read(tabIndexProvider.notifier).set(shell.currentIndex));
    }
    return Scaffold(
      extendBody: true,
      body: shell,
      bottomNavigationBar: _BdTabBar(
        index: shell.currentIndex,
        onTab: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
        onBattle: () => quickBattle(context, ref),
      ),
    );
  }
}

class _BdTabBar extends StatelessWidget {
  const _BdTabBar({required this.index, required this.onTab, required this.onBattle});
  final int index;
  final ValueChanged<int> onTab;
  final VoidCallback onBattle;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    final safe = MediaQuery.paddingOf(context).bottom;
    Widget tab(int i, BdIcons icon, String label) => Expanded(
      child: _TabItem(icon: icon, label: label, selected: index == i, onTap: () => onTab(i)),
    );

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: SizedBox(
        height: _barHeight + _raise + safe,
        child: Stack(
          children: [
            Positioned.fill(
              top: _raise,
              child: RepaintBoundary(
                child: BeatBuilder(builder: (context, beat, _) => CustomPaint(painter: t.decor.tabBar(c, beat))),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: _raise,
              height: _barHeight,
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: Row(children: [tab(0, BdIcons.home, 'Lobby'), tab(1, BdIcons.disc, t.vocab('tabTracks'))]),
                  ),
                  const SizedBox(width: 84),
                  Expanded(
                    flex: 3,
                    child: Row(
                      children: [
                        tab(2, BdIcons.ranks, 'Ranks'),
                        tab(3, BdIcons.cup, 'Cups'),
                        tab(4, BdIcons.user, 'Me'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Raised centre button. Sits at 2/5 of the width so it lines up
            // between the two left tabs and the three right ones.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Row(
                children: [
                  const Spacer(flex: 2),
                  SizedBox(
                    width: 84,
                    child: Center(child: _BattleButton(onTap: onBattle)),
                  ),
                  const Spacer(flex: 3),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({required this.icon, required this.label, required this.selected, required this.onTap});
  final BdIcons icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final color = selected ? t.colors.accentText : t.colors.textMuted;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: '$label tab',
      excludeSemantics: true,
      child: InkResponse(
        onTap: () {
          Fx.tap(context);
          onTap();
        },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              scale: selected ? 1.15 : 1,
              duration: t.motion.medium,
              curve: t.motion.emphasis,
              child: BdIcon(icon, size: 22, color: color),
            ),
            const SizedBox(height: 4),
            Text(label.toUpperCase(), maxLines: 1, style: t.label(11, color: color)),
          ],
        ),
      ),
    );
  }
}

class _BattleButton extends StatelessWidget {
  const _BattleButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    final ShapeBorder shape = t.radius >= 12 ? const CircleBorder() : t.button.shape;
    return Semantics(
      container: true,
      button: true,
      label: t.vocab('quick'),
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          BeatBuilder(
            builder: (context, beat, child) => Container(
              width: 58,
              height: 58,
              decoration: ShapeDecoration(
                shape: shape,
                color: c.accent,
                shadows: [
                  if (t.button.hardShadow != null) BoxShadow(color: c.secondary, offset: t.button.hardShadow!),
                  if (t.button.glow > 0)
                    BoxShadow(
                      color: c.accent.withValues(alpha: 0.45 + 0.4 * (1 - beat)),
                      blurRadius: t.button.glow + 8 * (1 - beat),
                    ),
                  if (t.button.hardShadow == null && t.button.glow == 0)
                    const BoxShadow(color: Color(0x88000000), blurRadius: 10, offset: Offset(0, 4)),
                ],
              ),
              child: child,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                customBorder: shape,
                onTap: () {
                  Fx.big(context);
                  onTap();
                },
                child: Center(child: BdIcon(BdIcons.bolt, size: 30, color: c.onAccent)),
              ),
            ),
          ),
          const SizedBox(height: 7),
          Text(t.vocab('battle').toUpperCase(), maxLines: 1, style: t.label(11, color: c.accentText)),
        ],
      ),
    );
  }
}
