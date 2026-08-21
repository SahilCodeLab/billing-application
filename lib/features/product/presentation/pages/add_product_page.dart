import 'dart:io';
import 'package:PayFlow_app/core/widgets/input_label.dart';
import 'package:PayFlow_app/core/widgets/primary_button.dart';
import 'package:PayFlow_app/core/theme/app_theme.dart';
import 'package:PayFlow_app/core/utils/app_validators.dart';
import 'package:PayFlow_app/features/product/domain/entities/product.dart';
import 'package:PayFlow_app/features/product/presentation/bloc/product_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import 'package:PayFlow_app/core/service_locator.dart' as di;
import 'package:PayFlow_app/core/services/open_food_facts_service.dart';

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
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();

  String _barcode = '';
  String? _imageUrl;
  bool _isFetchingDetails = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialBarcode != null) {
      _barcode = widget.initialBarcode!;
      _fetchProductDetailsFromApi(_barcode);
    }
    if (widget.initialName != null) {
      _nameController.text = widget.initialName!;
    }
    if (widget.initialImageUrl != null) {
      _imageUrl = widget.initialImageUrl!;
    }
  }

  Future<void> _fetchProductDetailsFromApi(String barcode) async {
    setState(() {
      _isFetchingDetails = true;
    });

    final service = di.sl<OpenFoodFactsService>();
    final details = await service.fetchProductDetails(barcode);

    if (mounted) {
      setState(() {
        _isFetchingDetails = false;
        if (details != null) {
          if (details.name != null && details.name!.isNotEmpty) {
            _nameController.text = details.name!;
          }
          if (details.imageUrl != null && details.imageUrl!.isNotEmpty) {
            _imageUrl = details.imageUrl;
          }
        }
      });

      if (details == null || details.name == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Product details not found on Open Food Facts. Please enter manually.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  void _scanBarcode() async {
    final result = await context.push<String>('/scanner');
    if (result != null && result.isNotEmpty) {
      setState(() {
        _barcode = result;
      });
      await _fetchProductDetailsFromApi(result);
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final XFile? pickedFile = await picker.pickImage(source: source, imageQuality: 80);
      if (pickedFile != null) {
        setState(() {
          _imageUrl = pickedFile.path;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error selecting image: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _showWebImageUrlDialog() {
    final urlController = TextEditingController(text: _imageUrl?.startsWith('http') == true ? _imageUrl : '');
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Enter Web Image URL'),
          content: TextField(
            controller: urlController,
            decoration: const InputDecoration(
              hintText: 'https://example.com/image.jpg',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final url = urlController.text.trim();
                if (url.isNotEmpty) {
                  setState(() {
                    _imageUrl = url;
                  });
                }
                Navigator.pop(context);
              },
              child: const Text('Set Image'),
            ),
          ],
        );
      },
    );
  }

  void _showImagePickerOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Wrap(
              children: [
                const ListTile(
                  title: Text(
                    'Select Product Image',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.camera_alt, color: Colors.blue),
                  title: const Text('Take Photo (Camera)'),
                  onTap: () {
                    Navigator.pop(context);
                    _pickImage(ImageSource.camera);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.photo_library, color: Colors.green),
                  title: const Text('Choose from Gallery'),
                  onTap: () {
                    Navigator.pop(context);
                    _pickImage(ImageSource.gallery);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.language, color: Colors.orange),
                  title: const Text('Enter Web Search Image URL'),
                  onTap: () {
                    Navigator.pop(context);
                    _showWebImageUrlDialog();
                  },
                ),
                if (_imageUrl != null)
                  ListTile(
                    leading: const Icon(Icons.delete, color: Colors.red),
                    title: const Text('Remove Image'),
                    onTap: () {
                      Navigator.pop(context);
                      setState(() {
                        _imageUrl = null;
                      });
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();

      final productState = context.read<ProductBloc>().state;
      final existingProduct = productState.products
          .where((p) => p.barcode == _barcode)
          .firstOrNull;

      if (existingProduct != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Product "$_barcode" already exists!'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final product = Product(
        id: const Uuid().v4(),
        name: _nameController.text,
        barcode: _barcode,
        price: double.parse(_priceController.text),
        imageUrl: _imageUrl,
      );

      context.read<ProductBloc>().add(AddProduct(product));
      context.pop();
    }
  }

  Widget _buildImagePreview() {
    Widget imageWidget;

    if (_imageUrl == null || _imageUrl!.isEmpty) {
      imageWidget = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.add_a_photo_outlined, size: 40, color: Theme.of(context).primaryColor),
          const SizedBox(height: 8),
          Text(
            'Add / Change Image',
            style: TextStyle(
              color: Theme.of(context).primaryColor,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Camera, Gallery, or Web URL',
            style: TextStyle(color: Colors.grey, fontSize: 11),
          ),
        ],
      );
    } else if (_imageUrl!.startsWith('http://') || _imageUrl!.startsWith('https://')) {
      imageWidget = Image.network(
        _imageUrl!,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.broken_image, color: Colors.grey, size: 36),
              Text('Image failed to load', style: TextStyle(fontSize: 11, color: Colors.grey)),
            ],
          ),
        ),
      );
    } else {
      imageWidget = Image.file(
        File(_imageUrl!),
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => const Center(
          child: Icon(Icons.broken_image, color: Colors.grey, size: 36),
        ),
      );
    }

    return GestureDetector(
      onTap: _showImagePickerOptions,
      child: Container(
        height: 140,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Theme.of(context).primaryColor.withOpacity(0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.2)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(child: imageWidget),
            if (_imageUrl != null && _imageUrl!.isNotEmpty)
              Positioned(
                right: 8,
                bottom: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.65),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.edit, color: Colors.white, size: 14),
                      SizedBox(width: 4),
                      Text('Change Option', style: TextStyle(color: Colors.white, fontSize: 11)),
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
      appBar: AppBar(
        title: const Text('Add Product'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Barcode Information',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Theme.of(context).primaryColor,
                            )),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                key: ValueKey(_barcode),
                                initialValue: _barcode,
                                decoration: _inputDecoration('Scan or enter barcode'),
                                validator: AppValidators.required('Required'),
                                onSaved: (value) => _barcode = value!,
                              ),
                            ),
                            const SizedBox(width: 12),
                            GestureDetector(
                              onTap: _isFetchingDetails ? null : _scanBarcode,
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(Icons.qr_code_scanner, color: AppTheme.primaryColor),
                              ),
                            ),
                          ],
                        ),
                        if (_isFetchingDetails)
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Fetching product name & image from Open Food Facts...',
                                    style: TextStyle(color: Colors.blue, fontSize: 12),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Product Details',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Theme.of(context).primaryColor,
                            )),
                        const SizedBox(height: 16),
                        const InputLabel(text: 'Product Image'),
                        _buildImagePreview(),
                        const SizedBox(height: 16),
                        const InputLabel(text: 'Name'),
                        TextFormField(
                          controller: _nameController,
                          textCapitalization: TextCapitalization.words,
                          decoration: _inputDecoration('e.g. Basmati Rice'),
                          validator: AppValidators.required('Required'),
                        ),
                        const SizedBox(height: 16),
                        const InputLabel(text: 'Price (₹)'),
                        TextFormField(
                          controller: _priceController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: _inputDecoration('0.00').copyWith(
                            prefixIcon: const Icon(Icons.currency_rupee, size: 18),
                          ),
                          validator: AppValidators.price,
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
      bottomNavigationBar: _isFetchingDetails
          ? const SizedBox(height: 60, child: Center(child: CircularProgressIndicator()))
          : PrimaryButton(
              onPressed: _submit,
              icon: Icons.add_circle,
              label: 'Save Product',
            ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: Theme.of(context).scaffoldBackgroundColor,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Theme.of(context).primaryColor, width: 1),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    super.dispose();
  }
}