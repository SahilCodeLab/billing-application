import 'package:app_settings/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../config/routes/app_routes.dart';
import '../../../../core/data/hive_database.dart';
import '../../../../core/theme/design_system.dart';
import '../../../../core/widgets/glass_icon.dart';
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
  late bool _isScanSoundEnabled;

  @override
  void initState() {
    super.initState();
    _isScanSoundEnabled = HiveDatabase.scanSoundEnabled;
    context.read<PrinterBloc>().add(InitPrinterEvent());
  }

  Future<void> _toggleSound(bool value) async {
    setState(() => _isScanSoundEnabled = value);
    await HiveDatabase.setScanSoundEnabled(value);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Settings',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          onPressed: () => context.pop(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 36),
        child: Column(
          children: [
            // Shop Profile Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
              child: BlocBuilder<ShopBloc, ShopState>(
                builder: (context, state) {
                  String shopName = 'PayFlow Store';
                  String initials = 'PF';

                  if (state is ShopLoaded && state.shop.name.trim().isNotEmpty) {
                    shopName = state.shop.name.trim();
                    final parts = shopName.split(RegExp(r'\s+'));
                    initials = parts
                        .take(2)
                        .map((p) => p.isNotEmpty ? p[0].toUpperCase() : '')
                        .join();
                    if (initials.isEmpty) initials = 'PF';
                  }

                  return InkWell(
                    onTap: () => context.push(AppRoutes.shop),
                    borderRadius: BorderRadius.circular(20),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Container(
                              width: 60,
                              height: 60,
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    AppColors.primary,
                                    AppColors.primaryDark,
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                initials,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    shopName,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  const Text(
                                    'Tap to edit shop profile & UPI ID',
                                    style: TextStyle(
                                      color: AppColors.muted,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.muted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            _buildSectionHeader('MANAGEMENT'),
            _buildGroup(
              isDark: isDark,
              children: [
                _buildTile(
                  glassIconName: GlassIcon.shopping,
                  title: 'Products & Stock',
                  subtitle: 'Manage items, prices, units & barcodes',
                  onTap: () => context.push(AppRoutes.products),
                ),
                const Divider(indent: 72),
                _buildTile(
                  glassIconName: GlassIcon.customerFile,
                  title: 'Shop Profile',
                  subtitle: 'Business name, address, phone & UPI ID',
                  onTap: () => context.push(AppRoutes.shop),
                ),
              ],
            ),

            const SizedBox(height: 22),

            _buildSectionHeader('HARDWARE & PRINTER'),
            BlocConsumer<PrinterBloc, PrinterState>(
              listener: (context, state) {
                if (state.errorMessage != null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(state.errorMessage!),
                      backgroundColor: AppColors.danger,
                    ),
                  );
                } else if (state.status == PrinterStatus.connected) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Printer connected!'),
                      backgroundColor: AppColors.success,
                    ),
                  );
                }
              },
              builder: (context, state) {
                final connected = state.connectedMac != null;
                final isBusy = state.status == PrinterStatus.scanning ||
                    state.status == PrinterStatus.connecting;

                return _buildGroup(
                  isDark: isDark,
                  children: [
                    _buildTile(
                      glassIconName: GlassIcon.bill,
                      title: 'Thermal Printer',
                      subtitleWidget: Row(
                        children: [
                          Flexible(
                            child: Text(
                              connected
                                  ? (state.connectedName ?? 'Printer connected')
                                  : 'No printer connected',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.muted,
                              ),
                            ),
                          ),
                          if (connected) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    AppColors.success.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'CONNECTED',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.success,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isBusy)
                            const Padding(
                              padding: EdgeInsets.all(10),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          else
                            IconButton(
                              tooltip: 'Refresh printer',
                              icon: const Icon(Icons.refresh_rounded, size: 20),
                              color: AppColors.primary,
                              onPressed: () => context
                                  .read<PrinterBloc>()
                                  .add(RefreshPrinterEvent()),
                            ),
                          IconButton(
                            tooltip: 'Bluetooth settings',
                            icon: const Icon(Icons.bluetooth_rounded, size: 20),
                            color: AppColors.muted,
                            onPressed: () => AppSettings.openAppSettings(
                              type: AppSettingsType.bluetooth,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),

            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 28, vertical: 10),
              child: Text(
                'Pair your thermal printer via Bluetooth settings, then come back and tap Refresh.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ),

            const SizedBox(height: 14),

            _buildSectionHeader('SCANNER PREFERENCES'),
            _buildGroup(
              isDark: isDark,
              children: [
                _buildTile(
                  glassIconName: GlassIcon.qrCode,
                  title: 'Scanner Beep Sound',
                  subtitle: 'Play beep sound on every successful scan',
                  trailing: Switch.adaptive(
                    value: _isScanSoundEnabled,
                    activeTrackColor: AppColors.primary.withValues(alpha: 0.4),
                    activeThumbColor: AppColors.primary,
                    onChanged: _toggleSound,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 36),
            const Text(
              'PayFlow POS v1.0.0',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              'Built by SahilCodeLab',
              style: TextStyle(fontSize: 11.5, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 24, bottom: 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppColors.muted,
            letterSpacing: 1.1,
          ),
        ),
      ),
    );
  }

  Widget _buildGroup({required bool isDark, required List<Widget> children}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Card(child: Column(children: children)),
    );
  }

  Widget _buildTile({
    required String glassIconName,
    required String title,
    String? subtitle,
    Widget? subtitleWidget,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            GlassIcon(glassIconName, size: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                  if (subtitleWidget != null) ...[
                    const SizedBox(height: 3),
                    subtitleWidget,
                  ],
                ],
              ),
            ),
            trailing ??
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.muted,
                  size: 20,
                ),
          ],
        ),
      ),
    );
  }
}