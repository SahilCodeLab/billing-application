import 'package:hive_flutter/hive_flutter.dart';
import '../../features/product/data/models/product_model.dart';
import '../../features/shop/data/models/shop_model.dart';

class HiveDatabase {
  HiveDatabase._();

  static const String productBoxName = 'products';
  static const String shopBoxName = 'shop';
  static const String settingsBoxName = 'settings';
  static const String invoicesBoxName = 'invoices';

  static const String _keyScanSound = 'scan_sound';
  static const String _keyPrinterMac = 'printer_mac';
  static const String _keyPrinterName = 'printer_name';

  static Future<void> init() async {
    await Hive.initFlutter();

    if (!Hive.isAdapterRegistered(ProductModelAdapter().typeId)) {
      Hive.registerAdapter(ProductModelAdapter());
    }
    if (!Hive.isAdapterRegistered(ShopModelAdapter().typeId)) {
      Hive.registerAdapter(ShopModelAdapter());
    }

    await Future.wait([
      Hive.openBox<ProductModel>(productBoxName),
      Hive.openBox<ShopModel>(shopBoxName),
      Hive.openBox(settingsBoxName),
      Hive.openBox(invoicesBoxName),
    ]);
  }

  static Box<ProductModel> get productBox =>
      Hive.box<ProductModel>(productBoxName);

  static Box<ShopModel> get shopBox => Hive.box<ShopModel>(shopBoxName);

  static Box get settingsBox => Hive.box(settingsBoxName);

  static Box get invoicesBox => Hive.box(invoicesBoxName);

  // Unified Settings Helpers
  static bool get scanSoundEnabled =>
      settingsBox.get(_keyScanSound, defaultValue: true) as bool;

  static Future<void> setScanSoundEnabled(bool value) =>
      settingsBox.put(_keyScanSound, value);

  static String? get printerMac => settingsBox.get(_keyPrinterMac) as String?;

  static String? get printerName => settingsBox.get(_keyPrinterName) as String?;

  static Future<void> savePrinter(String mac, String name) async {
    await settingsBox.put(_keyPrinterMac, mac);
    await settingsBox.put(_keyPrinterName, name);
  }

  static Future<void> clearPrinter() async {
    await settingsBox.delete(_keyPrinterMac);
    await settingsBox.delete(_keyPrinterName);
  }
}