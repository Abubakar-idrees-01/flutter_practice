import 'package:flutter_test/flutter_test.dart';

import 'package:whenly/app/app.dart';

void main() {
  testWidgets('shows setup screen when keys are missing', (tester) async {
    await tester.pumpWidget(const SetupRequiredApp());
    expect(find.textContaining('Supabase keys are missing'), findsOneWidget);
  });
}
