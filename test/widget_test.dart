import 'package:flutter_test/flutter_test.dart';

import 'package:towersprint/main.dart';

void main() {
  testWidgets('App boots into the loading screen', (WidgetTester tester) async {
    await tester.pumpWidget(const SkywardTowersApp());
    await tester.pump();

    expect(find.textContaining('Loading'), findsOneWidget);
  });
}
