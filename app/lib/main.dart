import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const ZordarApp());
}

class ZordarApp extends StatelessWidget {
  const ZordarApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'ZORDAR',
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      backgroundColor: const Color(0xFF0A0F3D),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/art/wordmark.png',
              width: 360,
              semanticLabel: 'ZORDAR',
            ),
            const SizedBox(height: 16),
            const Text(
              'Your house is the arena.',
              style: TextStyle(
                fontFamily: 'Archivo',
                fontSize: 18,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
