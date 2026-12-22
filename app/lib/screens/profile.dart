import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game.dart';
import '../ui/art.dart';
import '../ui/panel.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

class ProfilePanel extends StatelessWidget {
  const ProfilePanel({super.key});

  @override
  Widget build(BuildContext context) =>
      const Panel(title: 'Your profile', child: ProfileForm());
}

class ProfileForm extends StatefulWidget {
  const ProfileForm({super.key});

  @override
  State<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<ProfileForm> {
  TextEditingController? _name;

  @override
  void dispose() {
    _name?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = Game.of(context).store;
    final name = _name ??= TextEditingController(text: store.name);
    OutlineInputBorder edge(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: c, width: 2),
    );
    return TwoColumns(
      left: [
        Row(
          children: [
            Avatar(store.name, store.colour, size: 84),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Nickname', style: ZText.body(15, color: Z.soft)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: name,
                    maxLength: 14,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.done,
                    inputFormatters: [LengthLimitingTextInputFormatter(14)],
                    style: ZText.body(17, weight: 600),
                    onChanged: (v) => store.change(() => store.name = v.trim()),
                    decoration: InputDecoration(
                      hintText: 'Player',
                      hintStyle: ZText.body(17, color: Z.soft),
                      counterText: '',
                      filled: true,
                      fillColor: Z.night.withValues(alpha: .6),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      enabledBorder: edge(const Color(0x55FFFFFF)),
                      focusedBorder: edge(Z.amber),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
      right: [
        const Head('Colour', first: true),
        Wrap(
          spacing: 10,
          children: [
            for (var i = 0; i < Z.avatars.length; i++)
              Press(
                label: 'Colour ${i + 1}',
                selected: i == store.colour,
                onTap: () => store.change(() => store.colour = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 50,
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Z.avatars[i],
                    shape: BoxShape.circle,
                    border: Border.all(
                      width: 3,
                      color: i == store.colour
                          ? Colors.white
                          : Colors.transparent,
                    ),
                  ),
                  child: AnimatedScale(
                    scale: i == store.colour ? 1 : 0,
                    duration: const Duration(milliseconds: 260),
                    curve: Z.spring,
                    child: const ZIcon(Ico.check, size: 22, weight: 3),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        const Words(
          'There is no account. Your nickname stays on this phone and is shown '
          'only to players in your match.',
        ),
      ],
    );
  }
}
