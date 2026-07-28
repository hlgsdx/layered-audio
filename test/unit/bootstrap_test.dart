import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/app/app.dart';

void main() {
  testWidgets('脚手架应用显示本地化产品身份', (tester) async {
    await tester.pumpWidget(const LayeredAudioApp());

    expect(find.textContaining('叠声'), findsOneWidget);
    expect(find.textContaining('Layered Audio'), findsOneWidget);
  });
}
