import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class GlassIcon extends StatelessWidget {
  final String name;
  final double size;
  final bool showShadow;

  const GlassIcon(
    this.name, {
    super.key,
    this.size = 44,
    this.showShadow = true,
  });

  static const String qrCode = 'qr_code';
  static const String bill = 'bill';
  static const String shopping = 'shopping';
  static const String wallet = 'wallet';
  static const String mail = 'mail';
  static const String discount = 'discount';
  static const String customerFile = 'customer_file';
  static const String secure = 'secure';
  static const String calculator = 'calculator';
  static const String moneyTransfer = 'money_transfer';
  static const String pieChart = 'pie_chart';
  static const String growth = 'growth';

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.24;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.16),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SvgPicture.asset(
          'assets/icons/$name.svg',
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            debugPrint('SVG ERROR [$name]: $error');
            return Container(
              color: const Color(0xFF1A1A1A),
              alignment: Alignment.center,
              child: Icon(
                Icons.widgets_rounded,
                color: Colors.white70,
                size: size * 0.5,
              ),
            );
          },
        ),
      ),
    );
  }
}