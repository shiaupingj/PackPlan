import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:packplan/theme/app_palette.dart';
import 'package:packplan/theme/app_theme.dart';
import 'package:packplan/widgets/weight_bar.dart';

void main() {
  testWidgets('near-limit weight shows remaining capacity', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: WeightBar(currentGram: 9000, limitGram: 10000)),
      ),
    );

    expect(find.textContaining('接近重量上限'), findsOneWidget);
    expect(find.textContaining('1.0'), findsOneWidget);
  });

  testWidgets('over-limit weight shows the excess amount', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: WeightBar(currentGram: 11000, limitGram: 10000)),
      ),
    );

    expect(find.textContaining('已超重'), findsOneWidget);
    expect(find.textContaining('1.0'), findsOneWidget);
  });

  testWidgets('軌道底色跟著深/淺色主題', (tester) async {
    for (final (theme, palette) in [
      (AppTheme.dark, AppPalette.dark),
      (AppTheme.light, AppPalette.light),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(
            body: WeightBar(currentGram: 1000, limitGram: 10000),
          ),
        ),
      );
      await tester.pumpAndSettle(); // 換主題有過渡動畫,等它結束。
      final track = tester.widget<Container>(
        find
            .descendant(
              of: find.byType(Stack),
              matching: find.byType(Container),
            )
            .first,
      );
      expect(track.color, palette.trackMuted, reason: '${palette.brightness}');
    }
  });
}
