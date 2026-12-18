import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_email_sender/flutter_email_sender.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:vibration/vibration.dart';

import '../../../../config/routes/app_routes.dart';
import '../../../../core/data/hive_database.dart';
import '../../../../core/theme/design_system.dart';
import '../../../../core/widgets/glass_icon.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../bloc/billing_bloc.dart';

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _emailController = TextEditingController();
  static final AudioPlayer _audioPlayer = AudioPlayer();

  static final RegExp _emailRegex =
      RegExp(r'^[\w\.\-]+@([\w\-]+\.)+[a-zA-Z]{2,}$');

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _playScanFeedback() async {
    if (HiveDatabase.scanSoundEnabled) {
      try {
        await _audioPlayer.stop();
        await _audioPlayer.play(AssetSource('audio/beep.mp3'));
      } catch (e) {
        debugPrint('Checkout sound error: $e');
      }
    }

    try {
      if (await Vibration.hasVibrator() == true) {
        await Vibration.vibrate(duration: 90);
      }
    } catch (e) {
      debugPrint('Vibration error: $e');
    }
  }

  Future<void> _openBarcodeScanner() async {
    final result = await context.push<String>(AppRoutes.scanner);
    if (result == null || result.trim().isEmpty || !mounted) return;

    await _playScanFeedback();
    if (!mounted) return;

    context.read<BillingBloc>().add(ScanBarcodeEvent(result.trim()));
    _showAlert('Added scanned item: ${result.trim()}');
  }

  void _showAlert(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.danger : AppColors.secondary,
      ),
    );
  }

  Future<void> _completePaymentWithAnimation({
    required List cartItems,
    required double totalAmount,
  }) async {
    final lowStockAlerts = <String>[];

    for (final item in cartItems) {
      final key = 'stock_${item.product.barcode}';
      final raw = HiveDatabase.settingsBox.get(key);
      if (raw is! Map) continue;

      final currentQty = (raw['qty'] as num? ?? 0).toDouble();
      final lowAlert = (raw['lowStockAlert'] as num? ?? 5).toDouble();
      final unit = raw['unit'] as String? ?? 'pcs';
      final remaining = (currentQty - item.quantity).clamp(0, double.infinity);

      await HiveDatabase.settingsBox.put(key, {
        'qty': remaining,
        'unit': unit,
        'lowStockAlert': lowAlert,
      });

      if (remaining <= lowAlert) {
        final formatted = remaining % 1 == 0
            ? remaining.toInt().toString()
            : remaining.toStringAsFixed(1);
        lowStockAlerts.add('${item.product.name} ($formatted $unit left)');
      }
    }

    try {
      if (await Vibration.hasVibrator() == true) {
        await Vibration.vibrate(duration: 120);
      }
    } catch (_) {}

    if (!mounted) return;

    // Animated Done Dialog
    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (_, __, ___) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: 290,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xFF151E2E)
                    : Colors.white,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 30,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.2, end: 1.0),
                    duration: const Duration(milliseconds: 520),
                    curve: Curves.elasticOut,
                    builder: (_, scale, child) =>
                        Transform.scale(scale: scale, child: child),
                    child: Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_circle_rounded,
                        color: AppColors.success,
                        size: 58,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Payment Received!',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '₹${totalAmount.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: AppColors.success,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Stock updated automatically',
                    style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                  ),
                  if (lowStockAlerts.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.danger.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Low stock: ${lowStockAlerts.join(', ')}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.danger,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
      transitionBuilder: (_, anim, __, child) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.85, end: 1.0).animate(
            CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
          ),
          child: child,
        ),
      ),
    );

    await Future.delayed(
      Duration(milliseconds: lowStockAlerts.isEmpty ? 1300 : 2000),
    );
    if (!mounted) return;

    Navigator.of(context, rootNavigator: true).pop();
    context.read<BillingBloc>().add(ClearCartEvent());
    context.go(AppRoutes.home);
  }

  void _showEmailDialog(
    BuildContext context, {
    required double totalAmount,
    required List cartItems,
    required String shopName,
    required String phone,
  }) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            GlassIcon(GlassIcon.mail, size: 34),
            SizedBox(width: 10),
            Text(
              'Email PDF Receipt',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Enter customer email. An 80mm PDF receipt will be attached automatically.',
              style: TextStyle(fontSize: 13, color: AppColors.muted),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                hintText: 'customer@gmail.com',
                prefixIcon: Icon(Icons.alternate_email),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(110, 44),
            ),
            onPressed: () async {
              final email = _emailController.text.trim();
              if (!_emailRegex.hasMatch(email)) {
                _showAlert('Please enter a valid email address.', isError: true);
                return;
              }
              Navigator.pop(dialogCtx);
              _showAlert('Preparing PDF receipt...');
              try {
                await _generateAndSendEmail(
                  recipientEmail: email,
                  totalAmount: totalAmount,
                  cartItems: cartItems,
                  shopName: shopName,
                  phone: phone,
                );
              } catch (e) {
                if (mounted) {
                  _showAlert('Could not send email: $e', isError: true);
                }
              }
              _emailController.clear();
            },
            child: const Text('Open Mail'),
          ),
        ],
      ),
    );
  }

  Future<void> _generateAndSendEmail({
    required String recipientEmail,
    required double totalAmount,
    required List cartItems,
    required String shopName,
    required String phone,
  }) async {
    final pdf = pw.Document();
    final nowText = DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now());

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.all(12),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Center(
              child: pw.Text(
                shopName.toUpperCase(),
                style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold),
              ),
            ),
            if (phone.isNotEmpty) ...[
              pw.SizedBox(height: 3),
              pw.Center(
                child: pw.Text(
                  'Phone: $phone',
                  style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                ),
              ),
            ],
            pw.SizedBox(height: 4),
            pw.Center(
              child: pw.Text(
                nowText,
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Divider(borderStyle: pw.BorderStyle.dashed, color: PdfColors.grey400),
            pw.SizedBox(height: 6),
            ...cartItems.map(
              (item) => pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 6),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            item.product.name,
                            style: pw.TextStyle(
                              fontSize: 9,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          pw.Text(
                            '${item.quantity} x Rs. ${item.product.price.toStringAsFixed(2)}',
                            style: const pw.TextStyle(
                              fontSize: 8,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    pw.Text(
                      'Rs. ${item.total.toStringAsFixed(2)}',
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            pw.Divider(borderStyle: pw.BorderStyle.dashed, color: PdfColors.grey400),
            pw.SizedBox(height: 6),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'GRAND TOTAL',
                  style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  'Rs. ${totalAmount.toStringAsFixed(2)}',
                  style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
                ),
              ],
            ),
            pw.SizedBox(height: 12),
            pw.Center(
              child: pw.Text(
                'Thank you for your business!',
                style: pw.TextStyle(
                  fontSize: 9,
                  fontStyle: pw.FontStyle.italic,
                  color: PdfColors.grey800,
                ),
              ),
            ),
            pw.SizedBox(height: 3),
            pw.Center(
              child: pw.Text(
                'Powered by PayFlow',
                style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey500),
              ),
            ),
          ],
        ),
      ),
    );

    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/payflow_receipt_${DateTime.now().millisecondsSinceEpoch}.pdf',
    );
    await file.writeAsBytes(await pdf.save());

    final email = Email(
      subject: 'Receipt from $shopName - Rs. ${totalAmount.toStringAsFixed(2)}',
      body:
          'Hello,\n\nThank you for shopping at $shopName!\nPlease find your PDF receipt attached.\n\nTotal Amount: Rs. ${totalAmount.toStringAsFixed(2)}',
      recipients: [recipientEmail],
      attachmentPaths: [file.path],
      isHTML: false,
    );

    await FlutterEmailSender.send(email);
  }

  String _buildUpiUri({
    required String upiId,
    required String shopName,
    required double amount,
  }) {
    final encodedName = Uri.encodeComponent(shopName.trim());
    final encodedUpi = Uri.encodeComponent(upiId.trim());
    return 'upi://pay?pa=$encodedUpi&pn=$encodedName&am=${amount.toStringAsFixed(2)}&cu=INR';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF151E2E) : Colors.white;

    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: cardColor,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      ),
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        context.go(AppRoutes.home);
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: cardColor,
          title: const Text(
            'Checkout & Payment',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            onPressed: () => context.go(AppRoutes.home),
          ),
          actions: [
            IconButton(
              tooltip: 'Scan more items',
              icon: const GlassIcon(GlassIcon.qrCode, size: 32),
              onPressed: _openBarcodeScanner,
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(54),
            child: Container(
              margin: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F172A) : AppColors.background,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: isDark ? Colors.white10 : AppColors.border,
                ),
              ),
              child: TabBar(
                controller: _tabController,
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                indicator: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(24),
                ),
                labelColor: Colors.white,
                unselectedLabelColor: AppColors.muted,
                labelStyle: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
                tabs: const [
                  Tab(text: 'Scan & Pay (QR)'),
                  Tab(text: 'Receipt & Bill'),
                ],
              ),
            ),
          ),
        ),
        body: BlocConsumer<BillingBloc, BillingState>(
          listener: (context, state) {
            if (state.printSuccess) {
              _showAlert('Receipt printed & stock updated!');
            } else if (state.error != null) {
              _showAlert(state.error!, isError: true);
            }
          },
          builder: (context, billingState) {
            return BlocBuilder<ShopBloc, ShopState>(
              builder: (context, shopState) {
                String upiId = '';
                String shopName = 'PayFlow Store';
                String phone = '';
                String addressLine1 = '';
                String addressLine2 = '';
                String footerText = 'Thank you for your business!';

                if (shopState is ShopLoaded) {
                  upiId = shopState.shop.upiId.trim();
                  shopName = shopState.shop.name.trim().isEmpty
                      ? 'PayFlow Store'
                      : shopState.shop.name.trim();
                  phone = shopState.shop.phoneNumber;
                  addressLine1 = shopState.shop.addressLine1;
                  addressLine2 = shopState.shop.addressLine2;
                  footerText = shopState.shop.footerText;
                }

                return Column(
                  children: [
                    Expanded(
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          _buildQrTab(
                            isDark: isDark,
                            cardColor: cardColor,
                            upiId: upiId,
                            shopName: shopName,
                            amount: billingState.totalAmount,
                          ),
                          _buildReceiptTab(
                            isDark: isDark,
                            cardColor: cardColor,
                            shopName: shopName,
                            phone: phone,
                            billingState: billingState,
                          ),
                        ],
                      ),
                    ),
                    _buildBottomActions(
                      cardColor: cardColor,
                      isDark: isDark,
                      billingState: billingState,
                      shopName: shopName,
                      addressLine1: addressLine1,
                      addressLine2: addressLine2,
                      phone: phone,
                      footerText: footerText,
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildQrTab({
    required bool isDark,
    required Color cardColor,
    required String upiId,
    required String shopName,
    required double amount,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isDark ? Colors.white10 : AppColors.border,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'SCAN TO PAY VIA UPI',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.muted,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Pay ₹${amount.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Image.asset(
                'assets/images/all-upi.png',
                height: 52,
                fit: BoxFit.contain,
              ),
              const SizedBox(height: 14),
              if (upiId.isEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      const GlassIcon(GlassIcon.qrCode, size: 58),
                      const SizedBox(height: 10),
                      const Text(
                        'UPI ID not configured',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Add your UPI ID in Shop Details to generate payment QR codes.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () => context.push(AppRoutes.shop),
                        child: const Text('Open Shop Details'),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: SizedBox(
                    width: 180,
                    height: 180,
                    child: PrettyQrView.data(
                      data: _buildUpiUri(
                        upiId: upiId,
                        shopName: shopName,
                        amount: amount,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  shopName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'UPI ID: $upiId',
                  style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReceiptTab({
    required bool isDark,
    required Color cardColor,
    required String shopName,
    required String phone,
    required BillingState billingState,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Container(
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isDark ? Colors.white10 : AppColors.border),
        ),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.06),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                children: [
                  const GlassIcon(GlassIcon.bill, size: 48),
                  const SizedBox(height: 8),
                  Text(
                    shopName.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                    ),
                  ),
                  if (phone.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      'Ph: $phone',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    DateFormat('MMM dd, yyyy • hh:mm a').format(DateTime.now()),
                    style: const TextStyle(fontSize: 11, color: AppColors.muted),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'ITEM',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.muted,
                          letterSpacing: 0.8,
                        ),
                      ),
                      Text(
                        'TOTAL',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.muted,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Divider(),
                  ),
                  ...billingState.cartItems.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.product.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${item.quantity} x ₹${item.product.price.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '₹${item.total.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'SUBTOTAL',
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '₹${billingState.totalAmount.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomActions({
    required Color cardColor,
    required bool isDark,
    required BillingState billingState,
    required String shopName,
    required String addressLine1,
    required String addressLine2,
    required String phone,
    required String footerText,
  }) {
    final hasItems = billingState.cartItems.isNotEmpty;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      decoration: BoxDecoration(
        color: cardColor,
        border: Border(
          top: BorderSide(color: isDark ? Colors.white10 : AppColors.border),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'GRAND TOTAL',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.muted,
                    letterSpacing: 1,
                  ),
                ),
                Text(
                  '₹${billingState.totalAmount.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                IconButton.outlined(
                  tooltip: 'Email PDF Receipt',
                  onPressed: hasItems
                      ? () => _showEmailDialog(
                            context,
                            totalAmount: billingState.totalAmount,
                            cartItems: billingState.cartItems,
                            shopName: shopName,
                            phone: phone,
                          )
                      : null,
                  icon: const GlassIcon(GlassIcon.mail, size: 28),
                  style: IconButton.styleFrom(
                    minimumSize: const Size(50, 50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    side: const BorderSide(color: AppColors.border),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  tooltip: 'Print Receipt',
                  onPressed: hasItems
                      ? () {
                          context.read<BillingBloc>().add(
                                PrintReceiptEvent(
                                  shopName: shopName,
                                  address1: addressLine1,
                                  address2: addressLine2,
                                  phone: phone,
                                  footer: footerText,
                                ),
                              );
                        }
                      : null,
                  icon: billingState.isPrinting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const GlassIcon(GlassIcon.bill, size: 28),
                  style: IconButton.styleFrom(
                    minimumSize: const Size(50, 50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    side: const BorderSide(color: AppColors.border),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PrimaryButton(
                    onPressed: hasItems
                        ? () => _completePaymentWithAnimation(
                              cartItems: billingState.cartItems,
                              totalAmount: billingState.totalAmount,
                            )
                        : null,
                    label: 'Cash / UPI Paid',
                    icon: Icons.check_circle_rounded,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}