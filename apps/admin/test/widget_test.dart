import 'package:flutter_test/flutter_test.dart';
import 'package:pickngo_admin/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('loads Japanese default admin brand label', (tester) async {
    await tester.pumpWidget(const PickNGoAdminApp());
    await tester.pumpAndSettle();
    expect(find.text('Pick-N-Go Admin'), findsWidgets);
  });
}
