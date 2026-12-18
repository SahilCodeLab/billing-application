import 'package:PayFlow_app/core/data/hive_database.dart';
import 'package:PayFlow_app/core/theme/design_system.dart';
import 'package:PayFlow_app/core/utils/app_validators.dart';
import 'package:PayFlow_app/core/widgets/input_label.dart';
import 'package:PayFlow_app/core/widgets/primary_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../domain/entities/product.dart';
import '../bloc/product_bloc.dart';

class EditProductPage extends StatefulWidget {
  final Product product;
  const EditProductPage({super.key, required this.product});

  @override
  State<EditProductPage> createState() => _EditProductPageState();
}

class _EditProductPageState extends State<EditProductPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _priceController;
  late final TextEditingController _stockController;
  late final TextEditingController _lowStockController;

  static const List<String> _units = ['pcs', 'kg', 'g', 'L', 'ml', 'pack'];
  String _selectedUnit = 'pcs';

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.product.name);
    _priceController = TextEditingController(
      text: widget.product.price.toStringAsFixed(2),
    );

    final rawStock = HiveDatabase.settingsBox.get(
      'stock_${widget.product.barcode}',
    );
    double qty = 0;
    double lowAlert = 5;
    if (rawStock is Map) {
      qty = (rawStock['qty'] as num? ?? 0).toDouble();
      lowAlert = (rawStock['lowStockAlert'] as num? ?? 5).toDouble();
      final savedUnit = rawStock['unit'] as String?;
      if (savedUnit != null && _units.contains(savedUnit)) {
        _selectedUnit = savedUnit;
      }
    }

    _stockController = TextEditingController(
      text: qty % 1 == 0 ? qty.toInt().toString() : qty.toString(),
    );
    _lowStockController = TextEditingController(
      text: lowAlert % 1 == 0
          ? lowAlert.toInt().toString()
          : lowAlert.toString(),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _stockController.dispose();
    _lowStockController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final name = _nameController.text.trim();
    final price = double.tryParse(_priceController.text.trim());
    if (price == null) return;

    final stock = double.tryParse(_stockController.text.trim()) ?? 0;
    final lowStock = double.tryParse(_lowStockController.text.trim()) ?? 5;

    final updatedProduct = Product(
      id: widget.product.id,
      name: name,
      barcode: widget.product.barcode,
      price: price,
      imageUrl: widget.product.imageUrl,
    );

    await HiveDatabase.settingsBox.put('stock_${widget.product.barcode}', {
      'qty': stock < 0 ? 0 : stock,
      'unit': _selectedUnit,
      'lowStockAlert': lowStock < 0 ? 0 : lowStock,
    });

    if (!mounted) return;
    context.read<ProductBloc>().add(UpdateProduct(updatedProduct));
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Product')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Barcode',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(context).scaffoldBackgroundColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.border.withValues(alpha: 0.9),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.qr_code, color: AppColors.muted),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  widget.product.barcode,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    fontFamily: 'monospace',
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.lock_outline,
                                size: 16,
                                color: AppColors.muted,
                              ),
                            ],
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.only(top: 8, left: 4),
                          child: Text(
                            'Barcode cannot be changed after creation.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Product Details',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const InputLabel(text: 'Product Name'),
                        TextFormField(
                          controller: _nameController,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            hintText: 'e.g. Basmati Rice 1kg',
                          ),
                          validator: AppValidators.required('Required'),
                        ),
                        const SizedBox(height: 14),
                        const InputLabel(text: 'Selling Price (₹)'),
                        TextFormField(
                          controller: _priceController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            hintText: '0.00',
                            prefixIcon: Icon(Icons.currency_rupee, size: 18),
                          ),
                          validator: AppValidators.price,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Stock & Inventory',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const InputLabel(text: 'Stock Available'),
                                  TextFormField(
                                    controller: _stockController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    decoration: const InputDecoration(
                                      hintText: '0',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const InputLabel(text: 'Low Stock Alert'),
                                  TextFormField(
                                    controller: _lowStockController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    decoration: const InputDecoration(
                                      hintText: '5',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        const InputLabel(text: 'Unit'),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _units.map((unit) {
                            final selected = _selectedUnit == unit;
                            return ChoiceChip(
                              label: Text(unit),
                              selected: selected,
                              selectedColor:
                                  AppColors.primary.withValues(alpha: 0.16),
                              labelStyle: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: selected
                                    ? AppColors.primary
                                    : AppColors.muted,
                              ),
                              onSelected: (_) =>
                                  setState(() => _selectedUnit = unit),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
          child: PrimaryButton(
            onPressed: _submit,
            icon: Icons.save_rounded,
            label: 'Save Changes',
          ),
        ),
      ),
    );
  }
}