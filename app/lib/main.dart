import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'game.dart';
import 'rules/game_rules.dart';
import 'screens/first_launch.dart';
import 'screens/home.dart';
import 'store.dart';
import 'ui/ask.dart';
import 'ui/theme.dart';
import 'vision/native.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  final rules = GameRules.parse(
    await rootBundle.loadString('assets/game_rules.json'),
  );
  final phone = NativePhone();
  final info = await phone.info();
  final store = Store(
    rules,
    info.folder.isEmpty ? null : File('${info.folder}/zordar.json'),
  );
  await store.load();
  runApp(ZordarApp(Game(rules: rules, store: store, phone: phone, info: info)));
}

class ZordarApp extends StatelessWidget {
  const ZordarApp(this.game, {super.key});
  final Game game;

  @override
  Widget build(BuildContext context) => GameScope(
    game: game,
    child: MaterialApp(
      title: 'ZORDAR',
      debugShowCheckedModeBanner: false,
      theme: zordarTheme(),
      color: Z.night,
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        // Larger text is respected up to where the short screen runs out.
        maxScaleFactor: 1.25,
        child: child!,
      ),
      home: const _Start(),
    ),
  );
}

class _Start extends StatelessWidget {
  const _Start();

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) unawaited(askToQuit(context));
    },
    child: Game.of(context).store.ready
        ? const HomeScreen()
        : const FirstLaunch(),
  );
}

/// Back on the first screen asks before it closes the game.
Future<void> askToQuit(BuildContext context) async {
  final quit = await ask(
    context,
    title: 'Quit ZORDAR?',
    text: 'Do you really want to close the game?',
    yes: 'Quit',
  );
  if (quit) await SystemNavigator.pop();
}
