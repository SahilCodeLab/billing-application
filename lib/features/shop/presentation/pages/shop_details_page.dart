import 'dart:io';
import 'package:PayFlow_app/core/theme/design_system.dart';
import 'package:PayFlow_app/core/utils/app_validators.dart';
import 'package:PayFlow_app/core/widgets/input_label.dart';
import 'package:PayFlow_app/core/widgets/primary_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../domain/entities/shop.dart';
import '../bloc/shop_bloc.dart';

class ShopDetailsPage extends StatefulWidget {
  const ShopDetailsPage({super.key});

  @override
  State<ShopDetailsPage> createState() => _ShopDetailsPageState();
}

class _ShopDetailsPageState extends State<ShopDetailsPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _address1Controller = TextEditingController();
  final _address2Controller = TextEditingController();
  final _phoneController = TextEditingController();
  final _upiController = TextEditingController();
  final _footerController = TextEditingController();

  String? _logoPath;
  bool _didLoadInitial = false;

  static final RegExp _upiRegex = RegExp(r'^[\w.\-]{2,}@[a-zA-Z]{2,}$');

  @override
  void initState() {
    super.initState();
    context.read<ShopBloc>().add(LoadShopEvent());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _address1Controller.dispose();
    _address2Controller.dispose();
    _phoneController.dispose();
    _upiController.dispose();
    _footerController.dispose();
    super.dispose();
  }

  void _populateFields(Shop shop) {
    if (_didLoadInitial) return;
    _didLoadInitial = true;

    _nameController.text = shop.name;
    _address1Controller.text = shop.addressLine1;
    _address2Controller.text = shop.addressLine2;
    _phoneController.text = shop.phoneNumber;
    _upiController.text = shop.upiId;
    _footerController.text = shop.footerText;
    setState(() => _logoPath = shop.logoPath);
  }

  Future<void> _pickImage() async {
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );
      if (image != null && mounted) {
        setState(() => _logoPath = image.path);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not pick image: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  void _saveShop() {
    if (!_formKey.currentState!.validate()) return;

    final shop = Shop(
      name: _nameController.text.trim(),
      addressLine1: _address1Controller.text.trim(),
      addressLine2: _address2Controller.text.trim(),
      phoneNumber: _phoneController.text.trim(),
      upiId: _upiController.text.trim(),
      footerText: _footerController.text.trim(),
      logoPath: _logoPath,
    );

    context.read<ShopBloc>().add(UpdateShopEvent(shop));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Shop Profile')),
      body: BlocConsumer<ShopBloc, ShopState>(
        listener: (context, state) {
          if (state is ShopLoaded) {
            _populateFields(state.shop);
          } else if (state is ShopOperationSuccess) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Shop details saved!'),
                backgroundColor: AppColors.success,
              ),
            );
            context.pop();
          } else if (state is ShopError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: AppColors.danger,
              ),
            );
          }
        },
        buildWhen: (_, current) =>
            current is ShopLoading || current is ShopLoaded,
        builder: (context, state) {
          if (state is ShopLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildProfileLogo(),
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'General Information',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            'Printed on your thermal and PDF receipts.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: 16),
                          const InputLabel(text: 'Shop Name'),
                          TextFormField(
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              hintText: 'e.g. PayFlow Store',
                            ),
                            validator: AppValidators.required('Required'),
                          ),
                          const SizedBox(height: 14),
                          const InputLabel(text: 'Phone Number'),
                          TextFormField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              hintText: '9876543210',
                              prefixIcon: Icon(Icons.phone_outlined, size: 18),
                            ),
                            validator: AppValidators.required('Required'),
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
                            'Address & Payment',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          const InputLabel(text: 'Address Line 1'),
                          TextFormField(
                            controller: _address1Controller,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              hintText: 'Building, Street',
                            ),
                            validator: AppValidators.required('Required'),
                          ),
                          const SizedBox(height: 14),
                          const InputLabel(text: 'Address Line 2 (Optional)'),
                          TextFormField(
                            controller: _address2Controller,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              hintText: 'City - Pincode',
                            ),
                          ),
                          const SizedBox(height: 14),
                          const InputLabel(text: 'UPI ID'),
                          TextFormField(
                            controller: _upiController,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              hintText: 'yourshop@okaxis',
                              prefixIcon: Icon(Icons.qr_code_2_rounded, size: 18),
                            ),
                            validator: (val) {
                              final trimmed = val?.trim() ?? '';
                              if (trimmed.isEmpty) return null;
                              if (!_upiRegex.hasMatch(trimmed)) {
                                return 'Enter a valid UPI ID (e.g. name@bank)';
                              }
                              return null;
                            },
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
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              InputLabel(text: 'Receipt Footer Text'),
                              Text(
                                'Max 60 chars',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _footerController,
                            maxLines: 2,
                            maxLength: 60,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: const InputDecoration(
                              hintText: 'Thank you, visit again!',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
          child: PrimaryButton(
            onPressed: _saveShop,
            icon: Icons.save_rounded,
            label: 'Save Details',
          ),
        ),
      ),
    );
  }

  Widget _buildProfileLogo() {
    final hasValidFile =
        _logoPath != null && _logoPath!.isNotEmpty && File(_logoPath!).existsSync();

    return Column(
      children: [
        Stack(
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.primary, width: 2),
                image: hasValidFile
                    ? DecorationImage(
                        image: FileImage(File(_logoPath!)),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              child: hasValidFile
                  ? null
                  : const Icon(
                      Icons.storefront_rounded,
                      size: 46,
                      color: AppColors.primary,
                    ),
            ),
            Positioned(
              bottom: 0,
              right: 0,
              child: InkWell(
                onTap: _pickImage,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const Icon(
                    Icons.camera_alt_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              ),
            ),
          ],
        ),
        if (hasValidFile)
          TextButton(
            onPressed: () => setState(() => _logoPath = null),
            child: const Text(
              'Remove Logo',
              style: TextStyle(color: AppColors.danger, fontSize: 12),
            ),
          ),
      ],
    );
  }
}