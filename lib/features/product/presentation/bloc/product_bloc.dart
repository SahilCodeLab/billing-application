import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/usecase/usecase.dart';
import '../../domain/entities/product.dart';
import '../../domain/usecases/product_usecases.dart';

part 'product_event.dart';
part 'product_state.dart';

class ProductBloc extends Bloc<ProductEvent, ProductState> {
  final GetProductsUseCase getProductsUseCase;
  final AddProductUseCase addProductUseCase;
  final UpdateProductUseCase updateProductUseCase;
  final DeleteProductUseCase deleteProductUseCase;

  ProductBloc({
    required this.getProductsUseCase,
    required this.addProductUseCase,
    required this.updateProductUseCase,
    required this.deleteProductUseCase,
  }) : super(const ProductState()) {
    on<LoadProducts>(_onLoadProducts);
    on<AddProduct>(
      (event, emit) => _runMutation(
        emit,
        () => addProductUseCase(event.product),
        'Product added successfully',
      ),
    );
    on<UpdateProduct>(
      (event, emit) => _runMutation(
        emit,
        () => updateProductUseCase(event.product),
        'Product updated successfully',
      ),
    );
    on<DeleteProduct>(
      (event, emit) => _runMutation(
        emit,
        () => deleteProductUseCase(event.id),
        'Product deleted successfully',
      ),
    );
  }

  Future<void> _onLoadProducts(
    LoadProducts event,
    Emitter<ProductState> emit,
  ) async {
    emit(state.copyWith(status: ProductStatus.loading));
    final result = await getProductsUseCase(NoParams());
    result.fold(
      (failure) => emit(
        state.copyWith(status: ProductStatus.error, message: failure.message),
      ),
      (products) => emit(
        state.copyWith(status: ProductStatus.loaded, products: products),
      ),
    );
  }

  Future<void> _runMutation(
    Emitter<ProductState> emit,
    Future<Either<Failure, void>> Function() action,
    String successMessage,
  ) async {
    emit(state.copyWith(status: ProductStatus.loading));
    final result = await action();
    result.fold(
      (failure) => emit(
        state.copyWith(status: ProductStatus.error, message: failure.message),
      ),
      (_) {
        emit(
          state.copyWith(
            status: ProductStatus.success,
            message: successMessage,
          ),
        );
        add(LoadProducts());
      },
    );
  }
}