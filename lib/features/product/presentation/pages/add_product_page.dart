import 'dart:io';
import 'package:PayFlow_app/core/data/hive_database.dart';
import 'package:PayFlow_app/core/service_locator.dart' as di;
import 'package:PayFlow_app/core/services/open_food_facts_service.dart';
import 'package:PayFlow_app/core/theme/design_system.dart';
import 'package:PayFlow_app/core/utils/app_validators.dart';
import 'package:PayFlow_app/core/widgets/input_label.dart';
import 'package:PayFlow_app/core/widgets/primary_button.dart';
import 'package:PayFlow_app/features/product/domain/entities/product.dart';
import 'package:PayFlow_app/features/product/presentation/bloc/product_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../../../config/routes/app_routes.dart';

class AddProductPage extends StatefulWidget {
  final String? initialBarcode;
  final String? initialName;
  final String? initialImageUrl;

  const AddProductPage({
    super.key,
    this.initialBarcode,
    this.initialName,
    this.initialImageUrl,
  });

  @override
  State<AddProductPage> createState() => _AddProductPageState();
}

class _AddProductPageState extends State<AddProductPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _barcodeController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _stockController =
      TextEditingController(text: '0');
  final TextEditingController _lowStockController =
      TextEditingController(text: '5');

  static const List<String> _units = ['pcs', 'kg', 'g', 'L', 'ml', 'pack'];
  String _selectedUnit = 'pcs';
  String? _imageUrl;
  bool _isFetchingDetails = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialBarcode != null && widget.initialBarcode!.isNotEmpty) {
      _barcodeController.text = widget.initialBarcode!.trim();
    }
    if (widget.initialName != null && widget.initialName!.isNotEmpty) {
      _nameController.text = widget.initialName!.trim();
    }
    if (widget.initialImageUrl != null && widget.initialImageUrl!.isNotEmpty) {
      _imageUrl = widget.initialImageUrl!.trim();
    }

    // Only call API if barcode was provided without a pre-fetched name
    if (_barcodeController.text.isNotEmpty && _nameController.text.isEmpty) {
      _fetchProductDetails(_barcodeController.text);
    }
  }

  @override
  void dispose() {
    _barcodeController.dispose();
    _nameController.dispose();
    _priceController.dispose();
    _stockController.dispose();
    _lowStockController.dispose();
    super.dispose();
  }

  Future<void> _fetchProductDetails(String barcode) async {
    setState(() => _isFetchingDetails = true);
    final details =
        await di.sl<OpenFoodFactsService>().fetchProductDetails(barcode);

    if (!mounted) return;
    setState(() {
      _isFetchingDetails = false;
      if (details?.name != null && details!.name!.trim().isNotEmpty) {
        _nameController.text = details.name!.trim();
      }
      if (details?.imageUrl != null && details!.imageUrl!.trim().isNotEmpty) {
        _imageUrl = details.imageUrl!.trim();
      }
    });

    if (details?.name == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Not found online. Please enter product details manually.'),
          backgroundColor: AppColors.primary,
        ),
      );
    }
  }

  Future<void> _scanBarcode() async {
    final result = await context.push<String>(AppRoutes.scanner);
    if (result == null || result.trim().isEmpty || !mounted) return;
    final code = result.trim();
    _barcodeController.text = code;
    await _fetchProductDetails(code);
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        imageQuality: 80,
      );
      if (file != null && mounted) {
        setState(() => _imageUrl = file.path);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error selecting image: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  void _showWebUrlDialog() {
    final controller = TextEditingController(
      text: _imageUrl?.startsWith('http') == true ? _imageUrl : '',
    );
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Web Image URL'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: 'https://example.com/product.jpg',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(100, 42)),
            onPressed: () {
              final url = controller.text.trim();
              if (url.isNotEmpty) setState(() => _imageUrl = url);
              Navigator.pop(dialogCtx);
            },
            child: const Text('Set Image'),
          ),
        ],
      ),
    );
  }

  void _showImagePickerSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Wrap(
            children: [
              const ListTile(
                title: Text(
                  'Product Image',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined, color: AppColors.primary),
                title: const Text('Take Photo'),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: AppColors.success),
                title: const Text('Choose from Gallery'),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  _pickImage(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(Icons.link_rounded, color: AppColors.secondary),
                title: const Text('Paste Image URL'),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  _showWebUrlDialog();
                },
              ),
              if (_imageUrl != null)
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: AppColors.danger),
                  title: const Text('Remove Image'),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    setState(() => _imageUrl = null);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final barcode = _barcodeController.text.trim();
    final name = _nameController.text.trim();
    final price = double.tryParse(_priceController.text.trim());
    if (price == null) return;

    final stock = double.tryParse(_stockController.text.trim()) ?? 0;
    final lowStock = double.tryParse(_lowStockController.text.trim()) ?? 5;

    final existing = context
        .read<ProductBloc>()
        .state
        .products
        .where((p) => p.barcode == barcode)
        .firstOrNull;

    if (existing != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Barcode "$barcode" already exists!'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    final product = Product(
      id: const Uuid().v4(),
      name: name,
      barcode: barcode,
      price: price,
      imageUrl: _imageUrl,
    );

    // Save stock metadata without requiring Hive adapter regeneration
    await HiveDatabase.settingsBox.put('stock_$barcode', {
      'qty': stock < 0 ? 0 : stock,
      'unit': _selectedUnit,
      'lowStockAlert': lowStock < 0 ? 0 : lowStock,
    });

    if (!mounted) return;
    context.read<ProductBloc>().add(AddProduct(product));
    context.pop();
  }

  Widget _buildImagePreview() {
    Widget content;
    if (_imageUrl == null || _imageUrl!.isEmpty) {
      content = const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.add_a_photo_outlined, size: 36, color: AppColors.primary),
          SizedBox(height: 8),
          Text(
            'Add Product Photo',
            style: TextStyle(
              color: AppColors.primary,
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
            ),
          ),
          SizedBox(height: 3),
          Text(
            'Camera, Gallery, or Web URL',
            style: TextStyle(color: AppColors.muted, fontSize: 11.5),
          ),
        ],
      );
    } else if (_imageUrl!.startsWith('http://') ||
        _imageUrl!.startsWith('https://')) {
      content = Image.network(
        _imageUrl!,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const Center(
          child: Icon(Icons.broken_image_outlined, color: AppColors.muted, size: 34),
        ),
      );
    } else {
      content = Image.file(
        File(_imageUrl!),
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const Center(
          child: Icon(Icons.broken_image_outlined, color: AppColors.muted, size: 34),
        ),
      );
    }

    return GestureDetector(
      onTap: _showImagePickerSheet,
      child: Container(
        height: 140,
        width: double.infinity,
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.primary.withValues(alpha: 0.25),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(child: content),
            if (_imageUrl != null && _imageUrl!.isNotEmpty)
              Positioned(
                right: 10,
                bottom: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.edit, color: Colors.white, size: 13),
                      SizedBox(width: 4),
                      Text(
                        'Change',
                        style: TextStyle(color: Colors.white, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add Product')),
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
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _barcodeController,
                                decoration: const InputDecoration(
                                  hintText: 'Scan or enter barcode',
                                ),
                                validator: AppValidators.required('Required'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            InkWell(
                              onTap: _isFetchingDetails ? null : _scanBarcode,
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Icon(
                                  Icons.qr_code_scanner_rounded,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_isFetchingDetails) ...[
                          const SizedBox(height: 10),
                          const Row(
                            children: [
                              SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Fetching product details online...',
                                  style: TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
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
                        const InputLabel(text: 'Product Image'),
                        const SizedBox(height: 6),
                        _buildImagePreview(),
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
                                  const InputLabel(text: 'Opening Stock'),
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
            onPressed: _isFetchingDetails ? null : _submit,
            icon: Icons.add_circle_outline_rounded,
            label: 'Save Product',
            isLoading: _isFetchingDetails,
          ),
        ),
      ),
    );
  }
}