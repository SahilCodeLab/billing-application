import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/usecase/usecase.dart';
import '../../domain/entities/shop.dart';
import '../../domain/usecases/shop_usecases.dart';

part 'shop_event.dart';
part 'shop_state.dart';

class ShopBloc extends Bloc<ShopEvent, ShopState> {
  ShopBloc({
    required this.getShopUseCase,
    required this.updateShopUseCase,
  }) : super(ShopInitial()) {
    on<LoadShopEvent>(_handleLoad);
    on<UpdateShopEvent>(_handleUpdate);
  }

  final GetShopUseCase getShopUseCase;
  final UpdateShopUseCase updateShopUseCase;

  Future<void> _handleLoad(
    LoadShopEvent event,
    Emitter<ShopState> emit,
  ) async {
    emit(ShopLoading());
    final outcome = await getShopUseCase(NoParams());
    outcome.fold(
      (err) => emit(ShopError(err.message)),
      (shop) => emit(ShopLoaded(shop)),
    );
  }

  Future<void> _handleUpdate(
    UpdateShopEvent event,
    Emitter<ShopState> emit,
  ) async {
    emit(ShopLoading());
    final outcome = await updateShopUseCase(event.shop);
    outcome.fold(
      (err) => emit(ShopError(err.message)),
      (_) {
        emit(ShopOperationSuccess());
        emit(ShopLoaded(event.shop));
      },
    );
  }
}