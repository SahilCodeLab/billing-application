import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:app_settings/app_settings.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../bloc/printer_bloc.dart';
import '../bloc/printer_event.dart';
import '../bloc/printer_state.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _isScanSoundEnabled = true;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    context.read<PrinterBloc>().add(InitPrinterEvent());
    _loadPreferences();
  }

  // Safe asynchronous loading from Hive box
  Future<void> _loadPreferences() async {
    try {
      var box = Hive.isBoxOpen('settingsBox') 
          ? Hive.box('settingsBox') 
          : await Hive.openBox('settingsBox');
      
      setState(() {
        _isScanSoundEnabled = box.get('scan_sound', defaultValue: true);
        _isLoading = false;
      });
    } catch (e) {
      debugPrint("Error loading preferences: $e");
      setState(() {
        _isScanSoundEnabled = true;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Settings', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24, letterSpacing: -0.5)),
        centerTitle: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, size: 20, color: Theme.of(context).primaryColor),
          onPressed: () => context.pop(),
        ),
      ),
      body: _isLoading 
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              child: Column(
                children: [
                  // Profile Section
                  Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: BlocBuilder<ShopBloc, ShopState>(
                      builder: (context, state) {
                        String shopName = 'PayFlow Store';
                        String initials = 'ZP';
                        if (state is ShopLoaded && state.shop.name.isNotEmpty) {
                          shopName = state.shop.name;
                          final parts = shopName.split(' ');
                          initials = parts.take(2).map((p) => p.isNotEmpty ? p[0].toUpperCase() : '').join('');
                          if (initials.isEmpty) initials = 'S';
                        }

                        return Row(
                          children: [
                            Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [AppTheme.primaryColor, AppTheme.primaryColor.withOpacity(0.7)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: AppTheme.primaryColor.withOpacity(0.3),
                                    blurRadius: 15,
                                    offset: const Offset(0, 5),
                                  )
                                ],
                              ),
                              alignment: Alignment.center,
                              child: Text(initials,
                                  style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
                            ),
                            const SizedBox(width: 20),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(shopName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 4),
                                  Text('Manage your shop profile', style: TextStyle(color: Colors.grey[500], fontSize: 13)),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),

                  // Management Section
                  _buildSectionHeader('MANAGEMENT'),
                  _buildListGroup(
                    children: [
                      _buildListItem(
                        icon: Icons.inventory_2_outlined,
                        title: 'Products Inventory',
                        subtitle: 'Manage stock and barcodes',
                        onTap: () => context.push('/products'),
                      ),
                      _buildDivider(),
                      _buildListItem(
                        icon: Icons.storefront_outlined,
                        title: 'Shop Profile',
                        subtitle: 'Edit business info & address',
                        onTap: () => context.push('/shop'),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // Hardware Section
                  _buildSectionHeader('HARDWARE & INTEGRATIONS'),
                  BlocConsumer<PrinterBloc, PrinterState>(
                    listener: (context, state) {
                      if (state.errorMessage != null) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.errorMessage!), backgroundColor: Colors.red));
                      } else if (state.status == PrinterStatus.connected) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Connected to printer'), backgroundColor: Colors.green));
                      }
                    },
                    builder: (context, state) {
                      return _buildListGroup(
                        children: [
                          _buildListItem(
                            icon: Icons.print_outlined,
                            title: 'Thermal Printer',
                            subtitleWidget: Row(
                              children: [
                                Text(
                                  state.connectedMac != null ? (state.connectedName ?? 'Printer connected') : 'No printer connected',
                                  style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                                ),
                                if (state.connectedMac != null) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(color: Colors.teal[50], borderRadius: BorderRadius.circular(6)),
                                    child: Text('CONNECTED', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.teal[600])),
                                  ),
                                ]
                              ],
                            ),
                            trailingWidget: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (state.status == PrinterStatus.scanning || state.status == PrinterStatus.connecting)
                                  const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                                else
                                  IconButton(
                                    icon: const Icon(Icons.refresh),
                                    onPressed: () => context.read<PrinterBloc>().add(RefreshPrinterEvent()),
                                    color: AppTheme.primaryColor,
                                    iconSize: 20,
                                    splashRadius: 20,
                                  ),
                                IconButton(
                                  icon: const Icon(Icons.bluetooth),
                                  onPressed: () {
                                    AppSettings.openAppSettings(type: AppSettingsType.bluetooth);
                                  },
                                  color: Colors.grey,
                                  iconSize: 20,
                                  splashRadius: 20,
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                    child: Text(
                      "To connect a new printer, tap the Bluetooth icon to pair in phone's settings, then return and hit Refresh.",
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: Colors.grey[400]),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Scanner Preferences Section (Beep Sound ON/OFF Toggle)
                  _buildSectionHeader('SCANNER PREFERENCES'),
                  _buildListGroup(
                    children: [
                      _buildListItem(
                        icon: Icons.volume_up_outlined,
                        title: 'Scanner Beep Sound',
                        subtitle: 'Play sound on successful barcode scan',
                        trailingIcon: null,
                        trailingWidget: Switch.adaptive(
                          value: _isScanSoundEnabled,
                          activeColor: AppTheme.primaryColor,
                          onChanged: (bool value) async {
                            setState(() {
                              _isScanSoundEnabled = value;
                            });

                            // Safely store preference in Hive box
                            try {
                              var box = Hive.isBoxOpen('settingsBox') 
                                  ? Hive.box('settingsBox') 
                                  : await Hive.openBox('settingsBox');
                              
                              await box.put('scan_sound', value);
                              debugPrint("Scan sound preference successfully saved: $value");
                            } catch (e) {
                              debugPrint("Error saving sound preference: $e");
                            }
                          },
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 48),
                ],
              ),
            ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 28, bottom: 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey[500], letterSpacing: 1.2),
        ),
      ),
    );
  }

  Widget _buildListGroup({required List<Widget> children}) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(children: children),
    );
  }

  Widget _buildDivider() {
    return Divider(height: 1, thickness: 1, color: Colors.grey.withOpacity(0.1), indent: 64);
  }

  Widget _buildListItem({
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? subtitleWidget,
    Widget? trailingWidget,
    IconData? trailingIcon = Icons.chevron_right,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: AppTheme.primaryColor, size: 20),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitle, style: TextStyle(fontSize: 12, color: Colors.grey[500])),
                    ],
                    if (subtitleWidget != null) ...[
                      const SizedBox(height: 4),
                      subtitleWidget,
                    ]
                  ],
                ),
              ),
              if (trailingWidget != null)
                trailingWidget
              else if (trailingIcon != null)
                Icon(trailingIcon, color: Colors.grey[400], size: 20),
            ],
          ),
        ),
      ),
    );
  }
}