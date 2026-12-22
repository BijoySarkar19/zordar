import 'package:flutter_test/flutter_test.dart';
import 'package:zordar/main.dart';

void main() {
  testWidgets('the app opens', (tester) async {
    await tester.pumpWidget(const ZordarApp());
    expect(find.text('Your house is the arena.'), findsOneWidget);
  });
}
