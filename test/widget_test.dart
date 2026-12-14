import 'package:flutter_test/flutter_test.dart';
import 'package:ns_pay/main.dart';

void main() {
  testWidgets('NS-PAY splash finishes into the device connection screen',
      (tester) async {
    await tester.pumpWidget(const NsPayApp());
    // Splash auto-continues on video end, failure, or its ~11s cap.
    await tester.pump(const Duration(seconds: 12));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Welcome to NS-PAY'), findsOneWidget);
    expect(find.text('Connect device'), findsOneWidget);
  });
}
