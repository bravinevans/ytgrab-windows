import 'package:flutter_test/flutter_test.dart';
import 'package:ytgrab/main.dart';

void main() {
  testWidgets('ytgrab dashboard loads', (WidgetTester tester) async {
    await tester.pumpWidget(const YtGrabApp());

    expect(find.text('ytgrab'), findsOneWidget);
    expect(find.text('Your media workspace'), findsOneWidget);
    expect(find.text('New download'), findsOneWidget);
    expect(find.text('Recent downloads'), findsOneWidget);
  });

  testWidgets('empty URL cannot be added', (WidgetTester tester) async {
    await tester.pumpWidget(const YtGrabApp());

    await tester.tap(find.text('Add to queue'));
    await tester.pump();

    expect(find.text('Enter a valid URL first.'), findsOneWidget);
  });
}
