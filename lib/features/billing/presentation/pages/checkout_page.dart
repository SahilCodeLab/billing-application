import 'dart:io';
import 'package:PayFlow_app/core/widgets/primary_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_email_sender/flutter_email_sender.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:vibration/vibration.dart';

import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../bloc/billing_bloc.dart';

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _emailController = TextEditingController();

  // Global AudioPlayer instance for instant beep sound playback
  static final AudioPlayer _audioPlayer = AudioPlayer();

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

  // Beep Sound & Vibration Feedback Handler
  Future<void> _playScanFeedback() async {
    bool isSoundEnabled = true;
    try {
      final box = Hive.box('settingsBox');
      isSoundEnabled = box.get('scan_sound', defaultValue: true);
    } catch (e) {
      isSoundEnabled = true;
    }

    if (isSoundEnabled) {
      try {
        await _audioPlayer.play(AssetSource('audio/beep.mp3'));
      } catch (e) {
        debugPrint("Error playing beep sound: $e");
      }
    }

    try {
      final hasVibrator = await Vibration.hasVibrator();
      if (hasVibrator == true) {
        Vibration.vibrate(duration: 100);
      }
    } catch (e) {
      debugPrint("Vibration error: $e");
    }
  }

  // Barcode Scanner Integration for Checkout
  void _openBarcodeScanner() async {
    final result = await context.push<String>('/scanner');
    if (result != null && result.isNotEmpty) {
      await _playScanFeedback();
      
      // Note: Agar aapke BillingBloc event ka naam kuch aur hai, toh aap yahan change kar sakte hain.
      // Filhal yeh error-free execution ke liye alert/debug print rakha gaya hai:
      debugPrint("Scanned Barcode in Checkout: $result");
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Scanned: $result'),
            backgroundColor: Colors.orange[800],
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  void _showCustomAlert(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.info_outline_rounded, color: Colors.orangeAccent, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13, color: Colors.white),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.blueGrey[900],
        behavior: SnackBarBehavior.floating,
        elevation: 6,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showEmailInputDialog(BuildContext context, double totalAmount, List cartItems, String shopName, String phone) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.mark_email_read_rounded, color: Colors.orange),
              SizedBox(width: 10),
              Text('Send PDF via Gmail', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Enter customer Gmail address. The PDF receipt will be attached automatically.',
                style: TextStyle(fontSize: 13, color: Colors.grey),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  hintText: 'customer@gmail.com',
                  prefixIcon: const Icon(Icons.alternate_email),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () async {
                final email = _emailController.text.trim();
                if (email.isNotEmpty && email.contains('@')) {
                  Navigator.pop(context);
                  
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const Row(
                        children: [
                          SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                          SizedBox(width: 12),
                          Text('Preparing PDF attachment...'),
                        ],
                      ),
                      backgroundColor: Colors.blueGrey[800],
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      duration: const Duration(seconds: 1),
                    ),
                  );

                  try {
                    await _generateAndSendEmailWithPdf(email, totalAmount, cartItems, shopName, phone);
                  } catch (e) {
                    if (context.mounted) {
                      _showCustomAlert('Could not send email: $e');
                    }
                  }

                  _emailController.clear();
                } else {
                  _showCustomAlert('Please enter a valid Gmail address');
                }
              },
              child: const Text('Open Gmail'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _generateAndSendEmailWithPdf(String recipientEmail, double totalAmount, List cartItems, String shopName, String phone) async {
    final pdf = pw.Document();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.all(12),
        build: (pw.Context context) {
          return pw.Column(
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
                pw.Center(child: pw.Text('Phone: $phone', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700))),
              ],
              pw.SizedBox(height: 5),
              pw.Center(
                child: pw.Text(
                  DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now()),
                  style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
                ),
              ),
              pw.SizedBox(height: 8),
              pw.Divider(borderStyle: pw.BorderStyle.dashed, thickness: 1, color: PdfColors.grey400),
              pw.SizedBox(height: 6),
              
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('ITEM DESCRIPTION', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                    pw.Text('TOTAL', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                  ],
                ),
              ),
              pw.SizedBox(height: 6),

              ...cartItems.map((item) {
                return pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 6),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(item.product.name, style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                            pw.Text('${item.quantity} x Rs. ${item.product.price.toStringAsFixed(2)}', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                          ],
                        ),
                      ),
                      pw.Text('Rs. ${item.total.toStringAsFixed(2)}', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                    ],
                  ),
                );
              }),

              pw.SizedBox(height: 4),
              pw.Divider(borderStyle: pw.BorderStyle.dashed, thickness: 1, color: PdfColors.grey400),
              pw.SizedBox(height: 8),

              pw.Container(
                padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey100,
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                  border: pw.Border.all(color: PdfColors.grey300, width: 0.5),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('GRAND TOTAL:', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.black)),
                    pw.Text('Rs. ${totalAmount.toStringAsFixed(2)}', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.red800)),
                  ],
                ),
              ),

              pw.SizedBox(height: 14),
              pw.Divider(borderStyle: pw.BorderStyle.dashed, thickness: 1, color: PdfColors.grey400),
              pw.SizedBox(height: 8),

              pw.Center(
                child: pw.Text('Thank you for your business!', style: pw.TextStyle(fontSize: 9, fontStyle: pw.FontStyle.italic, color: PdfColors.grey800)),
              ),
              pw.SizedBox(height: 4),
              pw.Center(
                child: pw.Text('Powered by PayFlow', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey500)),
              ),
            ],
          );
        },
      ),
    );

    final output = await getTemporaryDirectory();
    final file = File("${output.path}/receipt_${DateTime.now().millisecondsSinceEpoch}.pdf");
    await file.writeAsBytes(await pdf.save());

    final Email emailMessage = Email(
      body: 'Hello,\n\nThank you for shopping at $shopName!\n\nPlease find your attached PDF receipt for your recent purchase.\n\nTotal Amount: Rs. ${totalAmount.toStringAsFixed(2)}\n\nHave a great day!',
      subject: 'Receipt from $shopName',
      recipients: [recipientEmail],
      attachmentPaths: [file.path],
      isHTML: false,
    );

    await FlutterEmailSender.send(emailMessage);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
    ));

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        context.read<BillingBloc>().add(ClearCartEvent());
        context.go('/');
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          title: Text(
            'Checkout & Payment',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          centerTitle: true,
          backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
          elevation: 1,
          leading: IconButton(
            icon: Icon(Icons.close, size: 28, color: Theme.of(context).primaryColor),
            onPressed: () {
              context.read<BillingBloc>().add(ClearCartEvent());
              context.go('/');
            },
          ),
          actions: [
            IconButton(
              icon: Icon(Icons.qr_code_scanner, color: Theme.of(context).primaryColor),
              onPressed: _openBarcodeScanner,
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(50),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF2A2A2A) : Colors.grey[200],
                borderRadius: BorderRadius.circular(25),
              ),
              child: TabBar(
                controller: _tabController,
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                indicator: BoxDecoration(
                  color: Theme.of(context).primaryColor,
                  borderRadius: BorderRadius.circular(25),
                ),
                labelColor: Colors.white,
                unselectedLabelColor: Colors.grey,
                labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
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
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Row(
                    children: [
                      Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                      SizedBox(width: 10),
                      Text('Printed successfully'),
                    ],
                  ),
                  backgroundColor: Colors.green[700],
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              );
            }
          },
          builder: (context, billingState) {
            return BlocBuilder<ShopBloc, ShopState>(
              builder: (context, shopState) {
                String upiId = 'zaynqpos@okaxis';
                String shopName = 'PayFlow Store';
                String phone = '';
                String addressLine1 = '';
                String addressLine2 = '';
                String footerText = 'Thank you for your business!';

                if (shopState is ShopLoaded) {
                  upiId = shopState.shop.upiId;
                  shopName = shopState.shop.name;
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
                          Center(
                            child: SingleChildScrollView(
                              physics: const NeverScrollableScrollPhysics(),
                              padding: const EdgeInsets.all(20),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF2A2A2A) : Colors.white,
                                  borderRadius: BorderRadius.circular(24),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.06),
                                      blurRadius: 15,
                                      offset: const Offset(0, 4),
                                    )
                                  ],
                                  border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.15)),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text('SCAN TO PAY VIA UPI',
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.2)),
                                    const SizedBox(height: 14),
                                    Image.asset(
                                      'assets/images/all-upi.png',
                                      height: 65,
                                      fit: BoxFit.contain,
                                    ),
                                    const SizedBox(height: 14),
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(20),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withOpacity(0.08),
                                            blurRadius: 12,
                                          )
                                        ],
                                      ),
                                      child: SizedBox(
                                        width: 175,
                                        height: 175,
                                        child: PrettyQrView.data(
                                          data: 'upi://pay?pa=$upiId&pn=$shopName&am=${billingState.totalAmount.toStringAsFixed(2)}&cu=INR',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    Text(
                                      shopName,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'UPI ID: $upiId',
                                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          SingleChildScrollView(
                            padding: const EdgeInsets.all(20),
                            child: Container(
                              decoration: BoxDecoration(
                                color: Theme.of(context).cardTheme.color,
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(isDark ? 0.3 : 0.04),
                                    blurRadius: 15,
                                    offset: const Offset(0, 4),
                                  )
                                ],
                              ),
                              child: Column(
                                children: [
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(20),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context).primaryColor.withOpacity(0.05),
                                      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                                    ),
                                    child: Column(
                                      children: [
                                        Icon(Icons.receipt_long, size: 32, color: Theme.of(context).primaryColor),
                                        const SizedBox(height: 8),
                                        Text(shopName.toUpperCase(),
                                            style: const TextStyle(
                                                fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                                        if (phone.isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          Text('Ph: $phone', style: const TextStyle(color: Colors.grey, fontSize: 12)),
                                        ],
                                        const SizedBox(height: 8),
                                        Text(DateFormat('MMM dd, yyyy - hh:mm a').format(DateTime.now()),
                                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Colors.grey)),
                                      ],
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text('ITEM', style: _headerStyle()),
                                            Text('TOTAL', style: _headerStyle()),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        _buildDashedLine(),
                                        const SizedBox(height: 12),
                                        ...billingState.cartItems.map((item) {
                                          return Padding(
                                            padding: const EdgeInsets.only(bottom: 12),
                                            child: Row(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text(item.product.name,
                                                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                                      const SizedBox(height: 2),
                                                      Text('${item.quantity} x ₹${item.product.price.toStringAsFixed(2)}',
                                                          style: const TextStyle(fontSize: 11, color: Colors.grey)),
                                                    ],
                                                  ),
                                                ),
                                                Text('₹${item.total.toStringAsFixed(2)}',
                                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                              ],
                                            ),
                                          );
                                        }),
                                        _buildDashedLine(),
                                        const SizedBox(height: 12),
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            const Text('SUBTOTAL', style: TextStyle(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.bold)),
                                            Text('₹${billingState.totalAmount.toStringAsFixed(2)}',
                                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardTheme.color,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.08),
                            blurRadius: 20,
                            offset: const Offset(0, -5),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('GRAND TOTAL',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey[500], letterSpacing: 1.2)),
                              Text('₹${billingState.totalAmount.toStringAsFixed(2)}',
                                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Theme.of(context).primaryColor, letterSpacing: -0.5)),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
                                    side: BorderSide(color: Theme.of(context).primaryColor),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                  ),
                                  onPressed: () => _showEmailInputDialog(context, billingState.totalAmount, billingState.cartItems, shopName, phone),
                                  icon: Icon(Icons.picture_as_pdf_outlined, color: Theme.of(context).primaryColor, size: 18),
                                  label: const Text(
                                    'Email PDF',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 2,
                                child: PrimaryButton(
                                  onPressed: () {
                                    context.read<BillingBloc>().add(PrintReceiptEvent(
                                        shopName: shopName,
                                        address1: addressLine1,
                                        address2: addressLine2,
                                        phone: phone,
                                        footer: footerText));
                                  },
                                  label: 'Print Receipt',
                                  icon: Icons.print_rounded,
                                  isLoading: billingState.isPrinting,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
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

  TextStyle _headerStyle() {
    return const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1, color: Colors.grey);
  }

  Widget _buildDashedLine() {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final boxWidth = constraints.constrainWidth();
        const dashWidth = 5.0;
        const dashHeight = 1.0;
        final dashCount = (boxWidth / (2 * dashWidth)).floor();
        return Flex(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          direction: Axis.horizontal,
          children: List.generate(dashCount, (_) {
            return SizedBox(
              width: dashWidth,
              height: dashHeight,
              child: const DecoratedBox(
                decoration: BoxDecoration(color: Color(0xFFE5E5EA)),
              ),
            );
          }),
        );
      },
    );
  }
}