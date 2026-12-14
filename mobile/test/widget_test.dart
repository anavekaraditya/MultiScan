import 'package:flutter_test/flutter_test.dart';

import 'package:multiscan_mobile/main.dart';

void main() {
  testWidgets('shows the MultiScan wordmark on splash and home', (WidgetTester tester) async {
    final wordmark = find.bySemanticsLabel('MultiScan');

    await tester.pumpWidget(const MultiScanApp());
    expect(wordmark, findsOneWidget);
    expect(find.text('IMEI capture'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(wordmark, findsOneWidget);
    expect(find.text('Ready to scan?'), findsOneWidget);
  });
}
