import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../rules/game_rules.dart';

/// Line icons on a 24 by 24 grid, with rounded ends, from the Home design.
enum Ico {
  settings(
    '<path d="M4 7h9M19 7h1M4 17h1M11 17h9"/><circle cx="16" cy="7" r="3"/>'
    '<circle cx="8" cy="17" r="3"/>',
  ),
  host(
    '<path d="M3 10a13 13 0 0 1 18 0M7 14a7.5 7.5 0 0 1 10 0"/>'
    '<circle cx="12" cy="18.5" r="1.4" fill="#fff"/>',
  ),
  join('<path d="M4 9V4h5M15 4h5v5M20 15v5h-5M9 20H4v-5M8 12h8"/>'),
  buttons(
    '<rect x="3" y="3" width="18" height="18" rx="5"/>'
    '<path d="M12 7v10M7 12h10M10 9l2-2 2 2M10 15l2 2 2-2M9 10l-2 2 2 2'
    'M15 10l2 2-2 2"/>',
  ),
  practice(
    '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="4.5"/>'
    '<circle cx="12" cy="12" r=".6"/>',
  ),
  videos(
    '<rect x="3" y="6" width="13" height="12" rx="3"/>'
    '<path d="M16 11l5-3v8l-5-3"/>',
  ),
  scores(
    '<path d="M7 4h10v5a5 5 0 0 1-10 0zM7 6H4a3 3 0 0 0 3 4M17 6h3a3 3 0 0 1-3 4'
    'M12 14v4M8 20h8"/>',
  ),
  safety('<path d="M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6zM9 12l2 2 4-4"/>'),
  help(
    '<circle cx="12" cy="12" r="9"/>'
    '<path d="M9.5 9.5a2.5 2.5 0 1 1 3.5 2.3c-.7.3-1 .8-1 1.7M12 16.8v.1"/>',
  ),
  shuffle(
    '<path d="M3.5 7H6c5.5 0 6 10 11.5 10h3M3.5 17H6c2 0 3.3-1.4 4.3-3.1'
    'M20.5 7h-3c-2 0-3.3 1.4-4.3 3.1M18 4.5L20.5 7 18 9.5'
    'M18 14.5l2.5 2.5-2.5 2.5"/>',
  ),
  up('<path d="M12 3l7 17-7-4-7 4z"/>'),
  back('<path d="M15 5l-7 7 7 7"/>'),
  next('<path d="M9 5l7 7-7 7"/>'),
  check('<path d="M5 12l5 5 9-10"/>'),
  close('<path d="M6 6l12 12M18 6L6 18"/>'),
  shirt(
    '<path d="M8.5 4L3.5 7l2 4L8 10v10h8V10l2.5 1 2-4-5-3a3.5 3.5 0 0 1'
    '-7 0z"/>',
  ),
  clock('<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3.5 2"/>'),
  play('<path d="M8 5.5v13l10.5-6.5z"/>'),
  copy(
    '<rect x="8" y="8" width="12" height="12" rx="3"/>'
    '<path d="M16 8V7a3 3 0 0 0-3-3H7a3 3 0 0 0-3 3v6a3 3 0 0 0 3 3h1"/>',
  ),
  warning('<path d="M12 4l9 16H3zM12 10v4M12 17v.1"/>'),
  log('<path d="M4 19V5M4 19h16M8 15l3.5-4 3 2.5L20 8"/>'),
  leave(
    '<path d="M10 4H7a3 3 0 0 0-3 3v10a3 3 0 0 0 3 3h3M15 8l4 4-4 4M19 12H9"/>',
  ),
  camera(
    '<path d="M4 8h3l2-3h6l2 3h3v11H4z"/><circle cx="12" cy="13" r="3.5"/>',
  ),
  cross('<path d="M12 5v14M5 12h14"/>');

  const Ico(this.shape);
  final String shape;
}

class ZIcon extends StatelessWidget {
  const ZIcon(
    this.icon, {
    super.key,
    this.size = 26,
    this.color = Colors.white,
    this.weight = 2,
  });
  final Ico icon;
  final double size, weight;
  final Color color;

  @override
  Widget build(BuildContext context) => SvgPicture.string(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
    '<g fill="none" stroke="#fff" stroke-width="$weight" '
    'stroke-linecap="round" stroke-linejoin="round">${icon.shape}</g></svg>',
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
  );
}

class GunArt extends StatelessWidget {
  const GunArt(this.gun, {super.key, this.width, this.height});
  final Gun gun;
  final double? width, height;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/art/${gun.name}.svg',
    width: width,
    height: height,
    semanticsLabel: gun.label,
  );
}

const grenadeShape =
    '<path d="M-6-15H8V-8H-6Z" fill="#fff"/>'
    '<path d="M6-14Q19-13 18 2" stroke="#fff" stroke-width="4" fill="none" '
    'stroke-linecap="round"/><circle cx="-13" cy="-14" r="5.5" stroke="#fff" '
    'stroke-width="3" fill="none"/>'
    '<rect x="-13" y="-7" width="26" height="29" rx="12" fill="#fff"/>';

class GrenadeArt extends StatelessWidget {
  const GrenadeArt({super.key, this.size = 30});
  final double size;

  @override
  Widget build(BuildContext context) => SvgPicture.string(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="-24 -26 48 52">'
    '$grenadeShape</svg>',
    width: size,
    height: size,
  );
}
