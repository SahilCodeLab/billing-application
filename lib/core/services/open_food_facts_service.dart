import 'dart:convert';
import 'package:http/http.dart' as http;

class OpenFoodProduct {
  final String? name;
  final String? imageUrl;

  const OpenFoodProduct({this.name, this.imageUrl});
}

class OpenFoodFactsService {
  final http.Client _client;

  OpenFoodFactsService({http.Client? client}) : _client = client ?? http.Client();

  /// Fetches the product details from Open Food Facts for the given [barcode].
  /// Returns [OpenFoodProduct] or null if not found/error.
  Future<OpenFoodProduct?> fetchProductDetails(String barcode) async {
    try {
      final uri = Uri.parse('https://world.openfoodfacts.org/api/v0/product/$barcode.json');
      final response = await _client.get(uri);
      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body) as Map<String, dynamic>;
        if (data['status'] == 1) {
          final product = data['product'] as Map<String, dynamic>?;
          if (product != null) {
            final name = product['product_name'] as String?
                ?? product['product_name_en'] as String?
                ?? product['generic_name'] as String?;
            final imageUrl = product['image_url'] as String?
                ?? product['image_front_url'] as String?
                ?? product['image_small_url'] as String?;
            return OpenFoodProduct(name: name, imageUrl: imageUrl);
          }
        }
      }
    } catch (_) {
      // Swallow errors – caller will handle null.
    }
    return null;
  }

  /// Legacy helper method for fetching just the product name.
  Future<String?> fetchProductName(String barcode) async {
    final details = await fetchProductDetails(barcode);
    return details?.name;
  }
}
