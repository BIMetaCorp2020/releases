import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Stroke-style icon set, drawn as inline SVG so every icon shares one line
/// weight across all four genres.
enum BdIcons {
  mic('<rect x="9" y="3" width="6" height="11" rx="3"/><path d="M5 11a7 7 0 0 0 14 0M12 18v3M8 21h8"/>'),
  home('<path d="M4 11l8-7 8 7v9h-5v-6H9v6H4z"/>'),
  disc('<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="2.5"/><path d="M12 6a6 6 0 0 1 6 6"/>'),
  bolt('<path d="M13 2L4 14h7l-1 8 9-12h-7z"/>'),
  ranks('<path d="M5 20V11M12 20V5M19 20v-6M3 20h18"/>'),
  cup('<path d="M7 4h10v5a5 5 0 0 1-10 0zM7 6H4v1a3 3 0 0 0 3 3M17 6h3v1a3 3 0 0 1-3 3M12 14v4M8 20h8"/>'),
  user('<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/>'),
  play('<path d="M7 4l13 8-13 8z"/>'),
  pause('<path d="M8 5v14M16 5v14"/>'),
  volume('<path d="M4 9v6h4l5 4V5L8 9zM16 9a4 4 0 0 1 0 6M18.5 6.5a8 8 0 0 1 0 11"/>'),
  mute('<path d="M4 9v6h4l5 4V5L8 9zM16 9l5 6M21 9l-5 6"/>'),
  search('<circle cx="11" cy="11" r="6"/><path d="M20 20l-4.5-4.5"/>'),
  crown('<path d="M3 8l4 4 5-7 5 7 4-4-2 11H5z"/>'),
  swap('<path d="M4 8h14l-4-4M20 16H6l4 4"/>'),
  check('<path d="M4 12l5 5L20 6"/>'),
  close('<path d="M5 5l14 14M19 5L5 19"/>'),
  flame('<path d="M12 3c1 4 5 5 5 10a5 5 0 0 1-10 0c0-2 1-3 2-4 0 2 1 3 2 3 0-3-1-5 1-9z"/>'),
  plus('<path d="M12 5v14M5 12h14"/>'),
  chevron('<path d="M9 5l7 7-7 7"/>'),
  back('<path d="M15 5l-7 7 7 7"/>'),
  clock('<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>'),
  eye('<path d="M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/>'),
  megaphone('<path d="M4 10v4h3l8 4V6l-8 4zM18 9a4 4 0 0 1 0 6"/>'),
  refresh('<path d="M4 12a8 8 0 1 0 3-6.2M4 4v5h5"/>'),
  star('<path d="M12 3l2.7 5.6 6.1.8-4.5 4.3 1.1 6.1L12 16.9 6.6 19.8l1.1-6.1L3.2 9.4l6.1-.8z"/>'),
  ban('<circle cx="12" cy="12" r="9"/><path d="M5.6 5.6l12.8 12.8"/>'),
  note('<path d="M9 18V5l11-2v13"/><circle cx="6.5" cy="18" r="2.5"/><circle cx="17.5" cy="16" r="2.5"/>'),
  hands('<path d="M7 21V9M12 21V4M17 21V9M4 12l3-3 3 3M14 12l3-3 3 3M9.5 6.5L12 4l2.5 2.5"/>'),
  share('<path d="M12 15V3M8 7l4-4 4 4M5 12v7a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2v-7"/>'),
  bell('<path d="M6 16V11a6 6 0 0 1 12 0v5l2 2H4l2-2zM10 21h4"/>'),
  gear(
    '<circle cx="12" cy="12" r="3"/><path d="M12 3v3M12 18v3M3 12h3M18 12h3M5.6 5.6l2.1 2.1M16.3 16.3l2.1 2.1M5.6 18.4l2.1-2.1M16.3 7.7l2.1-2.1"/>',
  ),
  lock('<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>'),
  users(
    '<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20a6.5 6.5 0 0 1 13 0M16 4.6a3.5 3.5 0 0 1 0 6.8M18 14.5a6.5 6.5 0 0 1 3.5 5.5"/>',
  ),
  globe('<circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3c3 3.2 3 14.8 0 18M12 3c-3 3.2-3 14.8 0 18"/>'),
  phone('<rect x="7" y="2.5" width="10" height="19" rx="2.5"/><path d="M11 18.5h2"/>'),
  target('<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="4.5"/><path d="M12 11.5v1"/>'),
  calendar('<rect x="3.5" y="5" width="17" height="15.5" rx="2"/><path d="M3.5 10h17M8 3v4M16 3v4"/>'),
  flag('<path d="M5 21V4M5 4h11l-2 4 2 4H5"/>');

  const BdIcons(this.body);
  final String body;

  String get svg =>
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" '
      'stroke="#000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">$body</svg>';
}

class BdIcon extends StatelessWidget {
  const BdIcon(this.icon, {super.key, this.size = 22, this.color});
  final BdIcons icon;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? const Color(0xFFFFFFFF);
    return ExcludeSemantics(
      child: SvgPicture.string(icon.svg, width: size, height: size, colorFilter: ColorFilter.mode(c, BlendMode.srcIn)),
    );
  }
}
