import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:PayFlow_app/features/product/domain/entities/product.dart';
import 'package:PayFlow_app/features/product/domain/usecases/product_usecases.dart';
import '../../../../core/data/hive_database.dart';
import '../../../../core/utils/printer_helper.dart';
import '../../domain/entities/cart_item.dart';

part 'billing_event.dart';
part 'billing_state.dart';

class BillingBloc extends Bloc<BillingEvent, BillingState> {
  final GetProductByBarcodeUseCase getProductByBarcodeUseCase;
  final PrinterHelper _printerHelper = PrinterHelper();

  BillingBloc({required this.getProductByBarcodeUseCase})
      : super(const BillingState()) {
    on<ScanBarcodeEvent>(_onScanBarcode);
    on<AddProductToCartEvent>(_onAddProductToCart);
    on<RemoveProductFromCartEvent>(_onRemoveProductFromCart);
    on<UpdateQuantityEvent>(_onUpdateQuantity);
    on<ClearCartEvent>(_onClearCart);
    on<PrintReceiptEvent>(_onPrintReceipt);
  }

  void _emitError(Emitter<BillingState> emit, String message) {
    emit(state.copyWith(isPrinting: false, error: message, clearError: false));
    emit(state.copyWith(clearError: true));
  }

  Future<void> _onScanBarcode(
    ScanBarcodeEvent event,
    Emitter<BillingState> emit,
  ) async {
    final code = event.barcode.trim();
    if (code.isEmpty) return;

    final result = await getProductByBarcodeUseCase(code);
    result.fold(
      (_) => _emitError(emit, 'Product not found: $code'),
      (product) => add(AddProductToCartEvent(product)),
    );
  }

  void _onAddProductToCart(
    AddProductToCartEvent event,
    Emitter<BillingState> emit,
  ) {
    final updated = List<CartItem>.from(state.cartItems);
    final idx = updated.indexWhere((item) => item.product.id == event.product.id);

    if (idx >= 0) {
      final current = updated[idx];
      updated[idx] = current.copyWith(quantity: current.quantity + 1);
    } else {
      updated.add(CartItem(product: event.product));
    }

    emit(state.copyWith(cartItems: updated, clearError: true));
  }

  void _onRemoveProductFromCart(
    RemoveProductFromCartEvent event,
    Emitter<BillingState> emit,
  ) {
    final updated = state.cartItems
        .where((item) => item.product.id != event.productId)
        .toList();
    emit(state.copyWith(cartItems: updated, clearError: true));
  }

  void _onUpdateQuantity(
    UpdateQuantityEvent event,
    Emitter<BillingState> emit,
  ) {
    if (event.quantity <= 0) {
      add(RemoveProductFromCartEvent(event.productId));
      return;
    }

    final updated = List<CartItem>.from(state.cartItems);
    final idx = updated.indexWhere((item) => item.product.id == event.productId);
    if (idx < 0) return;

    updated[idx] = updated[idx].copyWith(quantity: event.quantity);
    emit(state.copyWith(cartItems: updated, clearError: true));
  }

  void _onClearCart(ClearCartEvent event, Emitter<BillingState> emit) {
    emit(const BillingState());
  }

  Future<void> _onPrintReceipt(
    PrintReceiptEvent event,
    Emitter<BillingState> emit,
  ) async {
    if (state.cartItems.isEmpty) {
      _emitError(emit, 'Cart is empty. Add items before printing.');
      return;
    }

    if (!_printerHelper.isConnected) {
      final savedMac = HiveDatabase.printerMac;
      if (savedMac == null || savedMac.isEmpty) {
        _emitError(emit, 'No printer connected. Pair one in Settings.');
        return;
      }

      final connected = await _printerHelper.connect(savedMac);
      if (!connected) {
        _emitError(emit, 'Could not auto-connect to saved printer.');
        return;
      }
    }

    emit(state.copyWith(
      isPrinting: true,
      printSuccess: false,
      clearError: true,
    ));

    try {
      final receiptItems = state.cartItems
          .map((item) => {
                'name': item.product.name,
                'qty': item.quantity,
                'price': item.product.price,
                'total': item.total,
              })
          .toList();

      await _printerHelper.printReceipt(
        shopName: event.shopName,
        address1: event.address1,
        address2: event.address2,
        phone: event.phone,
        items: receiptItems,
        total: state.totalAmount,
        footer: event.footer,
      );

      emit(state.copyWith(isPrinting: false, printSuccess: true));
    } catch (e) {
      _emitError(emit, 'Print failed: $e');
    }
  }
}