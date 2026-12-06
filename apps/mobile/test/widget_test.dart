import 'package:flutter_test/flutter_test.dart';
import 'package:pickngo_tokyo/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shows missing key message without supabase anon key', (tester) async {
    await tester.pumpWidget(const PickNGoTokyoApp(supabaseReady: false));
    await tester.pumpAndSettle();
    expect(find.textContaining('SUPABASE_ANON_KEY'), findsOneWidget);
  });
}
