// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:PayFlow_app/core/services/open_food_facts_service.dart';

void main() {
  test('OpenFoodFactsService fetches name and image_url correctly', () async {
    final mockClient = MockClient((request) async {
      final jsonResponse = '''
      {
        "status": 1,
        "product": {
          "product_name": "Test Snack",
          "image_url": "https://images.openfoodfacts.org/images/products/123.jpg"
        }
      }
      ''';
      return http.Response(jsonResponse, 200);
    });

    final service = OpenFoodFactsService(client: mockClient);
    final details = await service.fetchProductDetails('123456');

    expect(details, isNotNull);
    expect(details?.name, 'Test Snack');
    expect(details?.imageUrl, 'https://images.openfoodfacts.org/images/products/123.jpg');
  });
}
