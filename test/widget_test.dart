import 'package:flutter_test/flutter_test.dart';
import 'package:ns_pay/main.dart';

void main() {
  testWidgets('NS-PAY shows the device connection screen', (tester) async {
    await tester.pumpWidget(const NsPayApp());
    expect(find.text('Welcome to NS-PAY'), findsOneWidget);
    expect(find.text('Connect device'), findsOneWidget);
  });
}
