part of 'billing_bloc.dart';

sealed class BillingEvent extends Equatable {
  const BillingEvent();

  @override
  List<Object> get props => const [];
}

final class ScanBarcodeEvent extends BillingEvent {
  const ScanBarcodeEvent(this.barcode);
  final String barcode;

  @override
  List<Object> get props => [barcode];
}

final class AddProductToCartEvent extends BillingEvent {
  const AddProductToCartEvent(this.product);
  final Product product;

  @override
  List<Object> get props => [product];
}

final class RemoveProductFromCartEvent extends BillingEvent {
  const RemoveProductFromCartEvent(this.productId);
  final String productId;

  @override
  List<Object> get props => [productId];
}

final class UpdateQuantityEvent extends BillingEvent {
  const UpdateQuantityEvent(this.productId, this.quantity);
  final String productId;
  final int quantity;

  @override
  List<Object> get props => [productId, quantity];
}

final class ClearCartEvent extends BillingEvent {
  const ClearCartEvent();
}

final class PrintReceiptEvent extends BillingEvent {
  const PrintReceiptEvent({
    required this.shopName,
    required this.address1,
    required this.address2,
    required this.phone,
    required this.footer,
  });

  final String shopName;
  final String address1;
  final String address2;
  final String phone;
  final String footer;

  @override
  List<Object> get props => [shopName, address1, address2, phone, footer];
}