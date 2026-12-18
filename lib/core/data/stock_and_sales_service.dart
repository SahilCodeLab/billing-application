import 'dart:io';

import 'package:flutter_email_sender/flutter_email_sender.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

import 'hive_database.dart';

class StockInfo {
  final double qty;
  final String unit;
  final double lowStockAlert;

  const StockInfo({
    required this.qty,
    required this.unit,
    required this.lowStockAlert,
  });

  bool get isOutOfStock => qty <= 0;
  bool get isLowStock => qty > 0 && qty <= lowStockAlert;

  String get formattedQty {
    final q = qty % 1 == 0 ? qty.toInt().toString() : qty.toStringAsFixed(1);
    return '$q $unit';
  }
}

class StockAndSalesService {
  StockAndSalesService._();

  static const String _salesBoxName = 'salesBox';

  static Future<Box> _getSalesBox() async {
    if (Hive.isBoxOpen(_salesBoxName)) {
      return Hive.box(_salesBoxName);
    }
    return Hive.openBox(_salesBoxName);
  }

  /// Reads current stock info for a barcode. Returns null if stock isn't tracked yet.
  static StockInfo? getStock(String barcode) {
    final raw = HiveDatabase.settingsBox.get('stock_$barcode');
    if (raw is! Map) return null;

    return StockInfo(
      qty: (raw['qty'] as num? ?? 0).toDouble(),
      unit: (raw['unit'] as String?) ?? 'pcs',
      lowStockAlert: (raw['lowStockAlert'] as num? ?? 5).toDouble(),
    );
  }

  /// Checks if `requestedTotalQty` can be added to cart.
  /// Returns an error message string if blocked, or null if allowed.
  static String? validateCanAdd({
    required String barcode,
    required String productName,
    required int requestedTotalQty,
  }) {
    final stock = getStock(barcode);
    if (stock == null) return null;

    if (stock.qty <= 0) {
      return '$productName is out of stock!';
    }
    if (requestedTotalQty > stock.qty) {
      return 'Only ${stock.formattedQty} left for $productName';
    }
    return null;
  }

  /// Deducts cart quantities from stock and returns low/out-of-stock alert messages.
  static Future<List<String>> deductCartStock(List cartItems) async {
    final alerts = <String>[];

    for (final item in cartItems) {
      final barcode = item.product.barcode as String;
      final key = 'stock_$barcode';
      final stock = getStock(barcode);
      if (stock == null) continue;

      final remaining = (stock.qty - item.quantity).clamp(0, double.infinity);
      await HiveDatabase.settingsBox.put(key, {
        'qty': remaining,
        'unit': stock.unit,
        'lowStockAlert': stock.lowStockAlert,
      });

      final updated = StockInfo(
        qty: remaining,
        unit: stock.unit,
        lowStockAlert: stock.lowStockAlert,
      );

      if (updated.isOutOfStock) {
        alerts.add('${item.product.name} (OUT OF STOCK)');
      } else if (updated.isLowStock) {
        alerts.add('${item.product.name} (${updated.formattedQty} left)');
      }
    }

    return alerts;
  }

  /// Saves a completed sale transaction into Hive.
  static Future<void> recordSale({
    required List cartItems,
    required double totalAmount,
    required String paymentMode,
  }) async {
    final box = await _getSalesBox();
    final now = DateTime.now();
    final invoiceId = 'PF${DateFormat('yyMMddHHmmss').format(now)}';

    final serializedItems = cartItems.map((item) {
      return {
        'name': item.product.name,
        'barcode': item.product.barcode,
        'price': (item.product.price as num).toDouble(),
        'qty': item.quantity as int,
        'total': (item.total as num).toDouble(),
      };
    }).toList();

    final itemCount = serializedItems.fold<int>(
      0,
      (sum, e) => sum + (e['qty'] as int),
    );

    await box.add({
      'id': invoiceId,
      'timestamp': now.toIso8601String(),
      'dateKey': DateFormat('yyyy-MM-dd').format(now),
      'total': totalAmount,
      'itemCount': itemCount,
      'paymentMode': paymentMode,
      'items': serializedItems,
    });
  }

  /// Returns all transactions newest-first.
  static Future<List>> getAllSales() async {
    final box = await _getSalesBox();
    final list = >[];

    for (final raw in box.values) {
      if (raw is Map) {
        list.add(Map<String, dynamic>.from(raw));
      }
    }

    list.sort((a, b) {
      final ta = DateTime.tryParse(a['timestamp']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final tb = DateTime.tryParse(b['timestamp']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      return tb.compareTo(ta);
    });

    return list;
  }

  static String _csvCell(Object? value) {
    final s = (value ?? '').toString().replaceAll('"', '""');
    return '"$s"';
  }

  /// Exports provided sales list as a CSV file and opens email composer with it attached.
  static Future<void> exportSalesCsvToEmail({
    required String recipientEmail,
    required List> sales,
    required String rangeLabel,
    required String shopName,
  }) async {
    final buffer = StringBuffer();
    buffer.writeln('Invoice ID,Date,Time,Items,Total Qty,Amount (INR),Payment Mode');

    double grandTotal = 0;

    for (final sale in sales) {
      final dt = DateTime.tryParse(sale['timestamp']?.toString() ?? '') ??
          DateTime.now();
      final dateStr = DateFormat('dd-MM-yyyy').format(dt);
      final timeStr = DateFormat('hh:mm a').format(dt);
      final amount = (sale['total'] as num? ?? 0).toDouble();
      grandTotal += amount;

      final rawItems = (sale['items'] as List?) ?? [];
      final itemSummary = rawItems
          .whereType()
          .map((e) => '${e['name']} x${e['qty']}')
          .join('; ');

      buffer.writeln([
        _csvCell(sale['id']),
        _csvCell(dateStr),
        _csvCell(timeStr),
        _csvCell(itemSummary),
        _csvCell(sale['itemCount']),
        _csvCell(amount.toStringAsFixed(2)),
        _csvCell(sale['paymentMode'] ?? 'Cash/UPI'),
      ].join(','));
    }

    buffer.writeln('');
    buffer.writeln(
      'TOTAL,,,,${sales.length} bills,${grandTotal.toStringAsFixed(2)},',
    );

    final dir = await getTemporaryDirectory();
    final safeTag = rangeLabel.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    final file = File(
      '${dir.path}/payflow_sales_${safeTag}_${DateFormat('yyyyMMdd').format(DateTime.now())}.csv',
    );
    await file.writeAsString(buffer.toString());

    final email = Email(
      subject: '$shopName Sales Report ($rangeLabel) - Rs. ${grandTotal.toStringAsFixed(2)}',
      body:
          'Hi,\n\nAttached is your $rangeLabel sales CSV report from $shopName.\nTotal Bills: ${sales.length}\nTotal Sales: Rs. ${grandTotal.toStringAsFixed(2)}\n\nGenerated by PayFlow POS.',
      recipients: [recipientEmail],
      attachmentPaths: [file.path],
      isHTML: false,
    );

    await FlutterEmailSender.send(email);
  }
}
