import 'dart:ui';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:vibration/vibration.dart';

import '../../../../config/routes/app_routes.dart';
import '../../../../core/data/hive_database.dart';
import '../../../../core/theme/design_system.dart';
import '../../../../core/widgets/glass_icon.dart';
import '../../domain/entities/cart_item.dart';
import '../bloc/billing_bloc.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    returnImage: false,
    facing: CameraFacing.back,
    autoStart: false,
  );

  bool _isCameraOn = true;
  bool _isFlashOn = false;
  final Map<String, DateTime> _lastScanTimes = {};

  static final AudioPlayer _audioPlayer = AudioPlayer();
  late final AnimationController _laserController;

  @override
  void initState() {
    super.initState();
    _laserController = AnimationController(
      duration: const Duration(milliseconds: 1800),
      vsync: this,
    )..repeat(reverse: true);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _safeStart();
    });
  }

  @override
  void dispose() {
    _laserController.dispose();
    _scannerController.dispose();
    super.dispose();
  }

  Future<void> _safeStart() async {
    if (!mounted || !_isCameraOn) return;
    if (_scannerController.value.isRunning) return;
    try {
      await _scannerController.start();
    } catch (e) {
      debugPrint('Safe start ignored: $e');
    }
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    final now = DateTime.now();

    for (final barcode in capture.barcodes) {
      final rawValue = barcode.rawValue?.trim();
      if (rawValue == null || rawValue.isEmpty) continue;

      final lastScan = _lastScanTimes[rawValue];
      if (lastScan != null && now.difference(lastScan).inSeconds < 2) {
        continue;
      }
      _lastScanTimes[rawValue] = now;

      if (HiveDatabase.scanSoundEnabled) {
        try {
          await _audioPlayer.stop();
          await _audioPlayer.play(AssetSource('audio/beep.mp3'));
        } catch (e) {
          debugPrint('Scan sound error: $e');
        }
      }

      try {
        if (await Vibration.hasVibrator() == true) {
          await Vibration.vibrate(duration: 90);
        }
      } catch (e) {
        debugPrint('Vibration error: $e');
      }

      if (mounted) {
        context.read<BillingBloc>().add(ScanBarcodeEvent(rawValue));
      }
      break;
    }
  }

  Future<void> _toggleFlash() async {
    if (!_isCameraOn) return;
    try {
      await _scannerController.toggleTorch();
      setState(() => _isFlashOn = !_isFlashOn);
    } catch (e) {
      debugPrint('Flash toggle error: $e');
    }
  }

  Future<void> _toggleCamera() async {
    try {
      if (_isCameraOn) {
        if (_scannerController.value.isRunning) {
          await _scannerController.stop();
        }
        setState(() {
          _isCameraOn = false;
          _isFlashOn = false;
        });
      } else {
        setState(() => _isCameraOn = true);
        await _safeStart();
      }
    } catch (e) {
      debugPrint('Camera toggle error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    final screenH = MediaQuery.of(context).size.height;
    final scannerHeight = (screenH * 0.39).clamp(260.0, 340.0);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFFF6B00),
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFF6F7FC),
        body: BlocListener<BillingBloc, BillingState>(
          listenWhen: (prev, curr) =>
              prev.error != curr.error && curr.error != null,
          listener: (context, state) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.error!),
                backgroundColor: AppColors.danger,
              ),
            );
          },
          child: Stack(
            children: [
              // 1. Live Camera Scanner Top Area (starts below orange status bar)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: scannerHeight + 36,
                child: Container(
                  color: const Color(0xFF0E131D),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (_isCameraOn)
                        Padding(
                          padding: EdgeInsets.only(top: topPad),
                          child: MobileScanner(
                            controller: _scannerController,
                            onDetect: _onDetect,
                            errorBuilder: (_, error, __) => Center(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.videocam_off_rounded,
                                      color: Colors.white60,
                                      size: 32,
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      '${error.errorCode.name}\n${error.errorDetails?.message ?? ''}',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    TextButton.icon(
                                      onPressed: () async {
                                        try {
                                          if (_scannerController
                                              .value.isRunning) {
                                            await _scannerController.stop();
                                            await Future.delayed(
                                              const Duration(milliseconds: 200),
                                            );
                                          }
                                          await _safeStart();
                                        } catch (_) {}
                                      },
                                      icon: const Icon(Icons.refresh_rounded),
                                      label: const Text('Restart camera'),
                                      style: TextButton.styleFrom(
                                        foregroundColor:
                                            const Color(0xFFFF8A00),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        Padding(
                          padding: EdgeInsets.only(top: topPad),
                          child: const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.videocam_off_rounded,
                                  color: Colors.white54,
                                  size: 38,
                                ),
                                SizedBox(height: 8),
                                Text(
                                  'Camera paused',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                      // Solid Orange Status / Notification Bar Strip
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: topPad,
                        child: Container(
                          color: const Color(0xFFFF6B00),
                        ),
                      ),

                      // Subtle bottom vignette for rounded sheet transition
                      IgnorePointer(
                        child: Container(
                          margin: EdgeInsets.only(top: topPad),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: const [0.0, 0.25, 0.72, 1.0],
                              colors: [
                                Colors.black.withValues(alpha: 0.42),
                                Colors.black.withValues(alpha: 0.08),
                                Colors.black.withValues(alpha: 0.08),
                                Colors.black.withValues(alpha: 0.50),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // Top HUD Row: PayFlow POS badge (left) + 3 icons row (right)
                      Positioned(
                        top: topPad + 10,
                        left: 14,
                        right: 14,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(24),
                              child: BackdropFilter(
                                filter:
                                    ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.46),
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.22),
                                    ),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.bolt_rounded,
                                        color: Color(0xFFFF8A00),
                                        size: 18,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'PayFlow POS',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _GlassHudButton(
                                  icon: _isFlashOn
                                      ? Icons.flash_on_rounded
                                      : Icons.flash_off_rounded,
                                  isActive: _isFlashOn,
                                  tooltip: 'Torch',
                                  onTap: _toggleFlash,
                                ),
                                const SizedBox(width: 8),
                                _GlassHudButton(
                                  icon: _isCameraOn
                                      ? Icons.videocam_rounded
                                      : Icons.videocam_off_rounded,
                                  isActive: _isCameraOn,
                                  tooltip: 'Camera',
                                  onTap: _toggleCamera,
                                ),
                                const SizedBox(width: 8),
                                _GlassHudButton(
                                  icon: Icons.tune_rounded,
                                  isActive: false,
                                  tooltip: 'Settings',
                                  onTap: () => context.push(AppRoutes.settings),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Wide 16:9 orange scanner frame (well below HUD row, zero overlap)
                      if (_isCameraOn)
                        IgnorePointer(
                          child: Align(
                            alignment: Alignment.center,
                            child: Padding(
                              padding: EdgeInsets.only(
                                top: topPad + 42,
                                bottom: 26,
                              ),
                              child: SizedBox(
                                width: 256,
                                height: 132,
                                child: Stack(
                                  children: [
                                    CustomPaint(
                                      size: const Size(256, 132),
                                      painter: _ScannerBracketPainter(),
                                    ),
                                    AnimatedBuilder(
                                      animation: _laserController,
                                      builder: (_, __) {
                                        final top = 12 +
                                            (_laserController.value *
                                                (132 - 24));
                                        return Positioned(
                                          top: top,
                                          left: 10,
                                          right: 10,
                                          child: Container(
                                            height: 3,
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                              gradient: const LinearGradient(
                                                colors: [
                                                  Color(0x00FF8A00),
                                                  Color(0xFFFFB020),
                                                  Color(0xFFFF6B00),
                                                  Color(0xFFFFB020),
                                                  Color(0x00FF8A00),
                                                ],
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: const Color(0xFFFF6B00)
                                                      .withValues(alpha: 0.85),
                                                  blurRadius: 12,
                                                  spreadRadius: 1,
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              // 2. Rounded Light Sheet Panel
              Positioned(
                top: scannerHeight - 6,
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFFF6F7FC),
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(34)),
                  ),
                  child: BlocBuilder<BillingBloc, BillingState>(
                    builder: (context, state) {
                      final itemCount = state.cartItems.fold<int>(
                        0,
                        (sum, item) => sum + item.quantity,
                      );

                      return Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: Colors.black.withValues(alpha: 0.04),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.06),
                                    blurRadius: 18,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFEFE3),
                                      borderRadius: BorderRadius.circular(15),
                                    ),
                                    child: const Icon(
                                      Icons.shopping_cart_outlined,
                                      color: Color(0xFF111827),
                                      size: 24,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Cart Items',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFF0F172A),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '$itemCount item(s) scanned',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            color: Color(0xFF64748B),
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    width: 1,
                                    height: 30,
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                  const SizedBox(width: 14),
                                  Text(
                                    '₹${state.totalAmount.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      fontSize: 21,
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xFFFF6B00),
                                      letterSpacing: -0.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Expanded(
                            child: state.cartItems.isEmpty
                                ? _buildEmptyState()
                                : _buildCartList(state),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 132,
              height: 108,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          Colors.white,
                          const Color(0xFFE9ECFB).withValues(alpha: 0.75),
                        ],
                      ),
                    ),
                  ),
                  const GlassIcon(
                    GlassIcon.shopping,
                    size: 58,
                    showShadow: true,
                  ),
                  Positioned(
                    top: 6,
                    right: 8,
                    child: CustomPaint(
                      size: const Size(24, 24),
                      painter: _SparkPainter(),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Your cart is empty',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 5),
            const Text(
              'Point the camera at any barcode to start billing.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 18),
            _GradientPillButton(
              icon: Icons.qr_code_scanner_rounded,
              label: _isCameraOn ? 'Scan items to bill' : 'Turn on camera',
              onTap: () {
                if (!_isCameraOn) {
                  _toggleCamera();
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Camera ready — barcode orange frame mein rakho',
                      ),
                      duration: Duration(seconds: 2),
                    ),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCartList(BillingState state) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Scanned Items',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF64748B),
                  letterSpacing: 0.4,
                ),
              ),
              TextButton.icon(
                onPressed: () =>
                    context.read<BillingBloc>().add(ClearCartEvent()),
                icon: const Icon(Icons.delete_outline_rounded, size: 16),
                label: const Text('Clear all'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.danger,
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
            itemCount: state.cartItems.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) =>
                _buildCartCard(state.cartItems[index]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
          child: _GradientPillButton(
            icon: Icons.arrow_forward_rounded,
            label:
                'Review Order & Pay  •  ₹${state.totalAmount.toStringAsFixed(2)}',
            onTap: () => context.push(AppRoutes.checkout),
          ),
        ),
      ],
    );
  }

  Widget _buildCartCard(CartItem item) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFFFEFE3),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.inventory_2_outlined,
              color: Color(0xFFFF6B00),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '₹${item.product.price.toStringAsFixed(2)} each',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          Row(
            children: [
              _QtyButton(
                icon: Icons.remove_rounded,
                onTap: () {
                  if (item.quantity <= 1) {
                    context
                        .read<BillingBloc>()
                        .add(RemoveProductFromCartEvent(item.product.id));
                  } else {
                    context.read<BillingBloc>().add(
                          UpdateQuantityEvent(
                            item.product.id,
                            item.quantity - 1,
                          ),
                        );
                  }
                },
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  '${item.quantity}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ),
              _QtyButton(
                icon: Icons.add_rounded,
                onTap: () => context.read<BillingBloc>().add(
                      UpdateQuantityEvent(
                        item.product.id,
                        item.quantity + 1,
                      ),
                    ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GlassHudButton extends StatelessWidget {
  final IconData icon;
  final bool isActive;
  final String tooltip;
  final VoidCallback onTap;

  const _GlassHudButton({
    required this.icon,
    required this.isActive,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Material(
            color: isActive
                ? const Color(0xFFFF6B00).withValues(alpha: 0.92)
                : Colors.black.withValues(alpha: 0.46),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isActive
                        ? Colors.white.withValues(alpha: 0.55)
                        : Colors.white.withValues(alpha: 0.24),
                  ),
                ),
                child: Icon(icon, color: Colors.white, size: 19),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GradientPillButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _GradientPillButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 54,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFF9800), Color(0xFFFF5900)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF6B00).withValues(alpha: 0.36),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(30),
          onTap: onTap,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 21),
              const SizedBox(width: 12),
              Container(
                width: 1,
                height: 20,
                color: Colors.white.withValues(alpha: 0.45),
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QtyButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _QtyButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 17, color: const Color(0xFF0F172A)),
      ),
    );
  }
}

class _ScannerBracketPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final glowPaint = Paint()
      ..color = const Color(0xFFFF6B00).withValues(alpha: 0.32)
      ..strokeWidth = 7
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);

    final paint = Paint()
      ..color = const Color(0xFFFF7A00)
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const r = 18.0;
    const len = 28.0;

    final path = Path()
      ..moveTo(0, len)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..lineTo(len, 0)
      ..moveTo(size.width - len, 0)
      ..lineTo(size.width - r, 0)
      ..quadraticBezierTo(size.width, 0, size.width, r)
      ..lineTo(size.width, len)
      ..moveTo(0, size.height - len)
      ..lineTo(0, size.height - r)
      ..quadraticBezierTo(0, size.height, r, size.height)
      ..lineTo(len, size.height)
      ..moveTo(size.width - len, size.height)
      ..lineTo(size.width - r, size.height)
      ..quadraticBezierTo(
          size.width, size.height, size.width, size.height - r)
      ..lineTo(size.width, size.height - len);

    canvas.drawPath(path, glowPaint);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SparkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFFF7A00)
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(const Offset(4, 12), const Offset(10, 3), paint);
    canvas.drawLine(const Offset(8, 17), const Offset(19, 11), paint);
    canvas.drawLine(const Offset(10, 22), const Offset(21, 21), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}