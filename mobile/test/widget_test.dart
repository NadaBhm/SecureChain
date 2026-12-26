import 'package:flutter_test/flutter_test.dart';
import 'package:secure_chain/main.dart';

void main() {
  testWidgets('shows the login screen', (tester) async {
    await tester.pumpWidget(const SecureChainApp());
    expect(find.text('Login'), findsOneWidget);
  });
}
