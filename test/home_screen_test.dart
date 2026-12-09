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

  testWidgets('predicts a matching response for an approximate phrase', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'curser itu apa?');
    await tester.tap(find.byTooltip('Kirim pesan'));
    await tester.pumpAndSettle();

    expect(find.text('curser itu apa?'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            const {
              'Cursor adalah code editor berbasis AI yang dirancang untuk membantu menulis, mengedit, dan memahami kode lebih cepat.',
              'Cursor mirip VS Code tapi dengan fitur AI yang terintegrasi untuk chat, autocomplete, dan refactor kode.',
              'Banyak orang memakai Cursor untuk vibe coding karena interaksinya dengan AI terasa langsung di dalam editor.',
            }.contains(widget.data),
      ),
      findsOneWidget,
    );
  });

  testWidgets('falls back when input is unrelated to known phrases', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'berapa harga nasi goreng');
    await tester.tap(find.byTooltip('Kirim pesan'));
    await tester.pumpAndSettle();

    expect(
      find.text('Maaf, aku belum menemukan jawaban untuk perintah itu.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'toggles conversation background only between light and dark mode',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
      await tester.pumpAndSettle();

      Color? chatBackgroundColor() {
        final container = tester.widget<AnimatedContainer>(
          find.byType(AnimatedContainer),
        );
        return (container.decoration as BoxDecoration?)?.color;
      }

      Color? headerColor() =>
          tester.widget<AppBar>(find.byType(AppBar)).backgroundColor;

      expect(chatBackgroundColor(), const Color(0xFFECE5DD));
      expect(headerColor(), const Color(0xFF075E54));

      await tester.tap(find.byTooltip('Dark mode'));
      await tester.pumpAndSettle();

      expect(chatBackgroundColor(), const Color(0xFF121B22));
      expect(headerColor(), const Color(0xFF075E54));

      await tester.tap(find.byTooltip('Light mode'));
      await tester.pumpAndSettle();

      expect(chatBackgroundColor(), const Color(0xFFECE5DD));
      expect(headerColor(), const Color(0xFF075E54));
    },
  );
}
