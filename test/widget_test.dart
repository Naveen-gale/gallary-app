import 'package:flutter_test/flutter_test.dart';
import 'package:akshu_gallery/main.dart';

void main() {
  testWidgets('App launches with splash screen', (WidgetTester tester) async {
    await tester.pumpWidget(const AkshuGalleryApp());
    expect(find.text('Akshu Gallery'), findsOneWidget);
  });
}
