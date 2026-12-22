import 'package:flutter/material.dart';

import '../game.dart';
import '../rules/game_rules.dart';
import '../ui/art.dart';
import '../ui/panel.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

class KitPanel extends StatelessWidget {
  const KitPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final game = Game.of(context), store = game.store, rules = game.rules;
    Widget row(Gun g) {
      final place = store.kit.indexOf(g);
      final d = rules.damage[g]!;
      return Press(
        selected: place >= 0,
        scale: .98,
        onTap: () {
          game.sounds.play('swap', volume: .6);
          store.pickGun(g);
        },
        quiet: true,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0x24FFFFFF))),
          ),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 220),
            opacity: place >= 0 ? 1 : .6,
            child: Row(
              children: [
                AnimatedScale(
                  duration: const Duration(milliseconds: 380),
                  curve: Z.spring,
                  scale: place >= 0 ? 1.08 : .96,
                  child: GunArt(g, width: 100, height: 42),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(g.label, style: ZText.display(16)),
                          ),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            child: Text(
                              switch (place) {
                                0 => 'In hand',
                                1 => 'On shoulder',
                                _ => '',
                              },
                              key: ValueKey(place),
                              style: ZText.body(
                                14.5,
                                weight: 600,
                                color: Z.amber,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        'Head ${d[HitArea.head]}, body ${d[HitArea.body]}, '
                        'arm or leg ${d[HitArea.limb]}',
                        style: ZText.body(14, color: Z.soft),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Panel(
      title: 'Choose two guns',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Reveal(
            order: 1,
            child: Words(
              'Your choice is locked once the match starts. Every player also '
              'gets ${rules.startGrenades} grenade and ${rules.startHeals} '
              'heals. Tap a gun you already have to switch hands.',
            ),
          ),
          const SizedBox(height: 6),
          TwoColumns(
            left: [row(Gun.rifle), row(Gun.shotgun)],
            right: [row(Gun.smg), row(Gun.sniper)],
          ),
        ],
      ),
    );
  }
}
