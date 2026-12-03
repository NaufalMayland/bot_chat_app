import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:abot_chat_client/screen/home_screen.dart';

void main() {
  testWidgets('responds to a partial command using the matching JSON entry', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'ha');
    await tester.tap(find.byTooltip('Kirim pesan'));
    await tester.pumpAndSettle();

    expect(find.text('ha'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            const {
              'Hai juga!',
              'Halo seng!',
              'Hai, apa kabar?',
            }.contains(widget.data),
      ),
      findsOneWidget,
    );
  });
}
