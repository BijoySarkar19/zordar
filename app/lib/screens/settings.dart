import 'package:flutter/material.dart';

import '../game.dart';
import '../store.dart';
import '../ui/panel.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'editor.dart';
import 'test_log.dart';

class SettingsPanel extends StatelessWidget {
  const SettingsPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final game = Game.of(context), store = game.store;
    final auto = Quality.of(Graphics.automatic, game.info);
    final level = auto.width <= 320
        ? 'Low'
        : auto.width <= 480
        ? 'Medium'
        : 'High';
    return Panel(
      title: 'Settings',
      child: TwoColumns(
        left: [
          const Head('Sound', first: true),
          Row(
            children: [
              Text('Effects volume', style: ZText.body(16)),
              const Spacer(),
              Text('${store.volume}%', style: ZText.body(16, weight: 600)),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(
              context,
            ).copyWith(overlayShape: SliderComponentShape.noOverlay),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Slider(
                max: 100,
                value: store.volume.toDouble(),
                label: 'Effects volume',
                onChanged: (v) => store.change(() => store.volume = v.round()),
                onChangeEnd: (_) => game.sounds.play('rifle'),
              ),
            ),
          ),
          const Head('Graphics'),
          Choices(
            all: Graphics.values,
            value: store.graphics,
            label: (g) => switch (g) {
              Graphics.automatic => 'Automatic',
              Graphics.low => 'Low',
              Graphics.medium => 'Medium',
              Graphics.high => 'High',
            },
            note: (g) => g == Graphics.automatic ? level : null,
            onPick: (g) => store.change(() => store.graphics = g),
          ),
          const Head('Camera and motion'),
          SwitchRow(
            'Front camera',
            note: 'Shares your face with players who hit you',
            on: store.faceSharing,
            onChanged: (v) => store.change(() => store.faceSharing = v),
          ),
          SwitchRow(
            'Reduce animation',
            note: 'Uses less battery and less movement',
            on: store.calm,
            onChanged: (v) => store.change(() => store.calm = v),
          ),
        ],
        right: [
          const Head('Match', first: true),
          SwitchRow(
            'Headshot blood',
            note: 'A cartoon splash on a head you hit',
            on: store.blood,
            onChanged: (v) => store.change(() => store.blood = v),
          ),
          const Head('Controls'),
          if (game.info.volumeButton)
            SwitchRow(
              'Fire with the volume button',
              note: 'Off at first',
              on: store.volumeFires,
              onChanged: (v) => store.change(() => store.volumeFires = v),
            ),
          SwitchRow(
            'Left-handed layout',
            note: 'Swaps the two sides of the screen',
            on: store.leftHanded,
            onChanged: (_) => store.change(store.swapHands),
          ),
          LinkRow(
            'Match buttons',
            note: 'Drag to move, and set size and transparency',
            onTap: () => context.screen<void>(const EditorScreen()),
          ),
          const Head('Recording'),
          SwitchRow(
            'Record my voice',
            note: game.quality.recording && game.info.recording
                ? 'Adds the microphone to your videos'
                : 'Recording is off on this phone',
            on: store.micInVideos,
            onChanged: game.quality.recording && game.info.recording
                ? (v) => store.change(() => store.micInVideos = v)
                : null,
          ),
          const Head('For testers'),
          if (game.info.models.contains('full'))
            SwitchRow(
              'Always use the larger detection model',
              note:
                  'Fast phones already choose it. Slower and warmer on others',
              on: store.fullModel,
              onChanged: (v) => store.change(() => store.fullModel = v),
            ),
          LinkRow(
            'Hit test log',
            note: 'Every shot from your last match, with timings',
            onTap: () => context.panel<void>(const TestLogPanel()),
          ),
        ],
      ),
    );
  }
}
