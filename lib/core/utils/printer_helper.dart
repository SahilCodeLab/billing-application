import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

class _ThermalCmd {
  static const List<int> reset = [0x1B, 0x40];
  static const List<int> center = [0x1B, 0x61, 0x01];
  static const List<int> left = [0x1B, 0x61, 0x00];
  static const List<int> right = [0x1B, 0x61, 0x02];
  static const List<int> boldOn = [0x1B, 0x45, 0x01];
  static const List<int> boldOff = [0x1B, 0x45, 0x00];
  static const List<int> normalText = [0x1D, 0x21, 0x00];
  static const List<int> largeText = [0x1D, 0x21, 0x11];
  static const List<int> feed = [0x0A];
}

class PrinterHelper {
  static final PrinterHelper _instance = PrinterHelper._internal();
  factory PrinterHelper() => _instance;
  PrinterHelper._internal();

  bool _isConnected = false;
  bool get isConnected => _isConnected;

  Future<bool> checkPermission() async {
    final scanStatus = await Permission.bluetoothScan.request();
    final connectStatus = await Permission.bluetoothConnect.request();

    if (scanStatus.isGranted && connectStatus.isGranted) {
      return true;
    }

    // Fallback for Android 11 and older
    final btStatus = await Permission.bluetooth.request();
    final locationStatus = await Permission.locationWhenInUse.request();
    return btStatus.isGranted && locationStatus.isGranted;
  }

  Future<List<BluetoothInfo>> getBondedDevices() async {
    try {
      return await PrintBluetoothThermal.pairedBluetooths;
    } catch (_) {
      return [];
    }
  }

  Future<bool> connect(String macAddress) async {
    try {
      _isConnected = await PrintBluetoothThermal.connect(
        macPrinterAddress: macAddress,
      );
      return _isConnected;
    } catch (_) {
      _isConnected = false;
      return false;
    }
  }

  Future<bool> disconnect() async {
    try {
      final ok = await PrintBluetoothThermal.disconnect;
      _isConnected = !ok;
      return ok;
    } catch (_) {
      return false;
    }
  }

  Future<void> printText(String text) async {
    final active = await PrintBluetoothThermal.connectionStatus;
    if (!active) {
      _isConnected = false;
      return;
    }
    await PrintBluetoothThermal.writeBytes(_encodeSafe(text));
  }

  Future<void> printReceipt({
    required String shopName,
    required String address1,
    required String address2,
    required String phone,
    required List items,
    required double total,
    required String footer,
  }) async {
    final active = await PrintBluetoothThermal.connectionStatus;
    if (!active) {
      _isConnected = false;
      throw Exception('Printer disconnected. Please reconnect in Settings.');
    }

    final bytes = <int>[
      ..._ThermalCmd.reset,
      ..._ThermalCmd.center,
      ..._ThermalCmd.boldOn,
      ..._ThermalCmd.largeText,
      ..._encodeSafe(shopName.trim()),
      ..._ThermalCmd.feed,
      ..._ThermalCmd.normalText,
      ..._ThermalCmd.boldOff,
    ];

    if (address1.trim().isNotEmpty) {
      bytes.addAll([..._encodeSafe(address1.trim()), ..._ThermalCmd.feed]);
    }
    if (address2.trim().isNotEmpty) {
      bytes.addAll([..._encodeSafe(address2.trim()), ..._ThermalCmd.feed]);
    }
    if (phone.trim().isNotEmpty) {
      bytes
          .addAll([..._encodeSafe('Ph: ${phone.trim()}'), ..._ThermalCmd.feed]);
    }

    final timestamp = DateFormat('dd-MM-yyyy hh:mm a').format(DateTime.now());
    bytes.addAll([
      ..._encodeSafe(timestamp),
      ..._ThermalCmd.feed,
      ..._encodeSafe('--------------------------------'),
      ..._ThermalCmd.feed,
      ..._ThermalCmd.left,
      ..._encodeSafe('Item            Rate    Total'),
      ..._ThermalCmd.feed,
      ..._encodeSafe('--------------------------------'),
      ..._ThermalCmd.feed,
    ]);

    for (final item in items) {
      final name = item['name'].toString();
      final qty = item['qty'].toString();
      final price = _formatAmount(item['price']);
      final lineTotal = _formatAmount(item['total']);

      var label = '${qty}x $name';
      if (label.length > 15) label = label.substring(0, 15);

      final row = label.padRight(16) + price.padRight(8) + lineTotal;
      bytes.addAll([..._encodeSafe(row), ..._ThermalCmd.feed]);
    }

    bytes.addAll([
      ..._encodeSafe('--------------------------------'),
      ..._ThermalCmd.feed,
      ..._ThermalCmd.right,
      ..._ThermalCmd.boldOn,
      ..._encodeSafe('TOTAL: Rs.${total.toStringAsFixed(2)}'),
      ..._ThermalCmd.feed,
      ..._ThermalCmd.boldOff,
      ..._ThermalCmd.feed,
      ..._ThermalCmd.center,
      ..._encodeSafe(footer.trim()),
      ..._ThermalCmd.feed,
      ..._ThermalCmd.feed,
      ..._ThermalCmd.feed,
    ]);

    await PrintBluetoothThermal.writeBytes(bytes);
  }

  String _formatAmount(dynamic raw) {
    if (raw is num) return raw.toStringAsFixed(2);
    final parsed = double.tryParse(raw.toString());
    return parsed != null ? parsed.toStringAsFixed(2) : raw.toString();
  }

  List<int> _encodeSafe(String input) {
    final normalized =
        input.replaceAll('₹', 'Rs.').replaceAll(RegExp(r'[^\x00-\x7F]'), ' ');
    return latin1.encode(normalized);
  }
}
