import 'package:flutter_test/flutter_test.dart';
import 'package:pickngo_tokyo/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('loads Japanese default brand label', (tester) async {
    await tester.pumpWidget(const PickNGoTokyoApp());
    await tester.pumpAndSettle();
    expect(find.text('Pick-N-Go Tokyo'), findsWidgets);
  });
}
