import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/robot_command.dart';
import '../providers/robot_controller_provider.dart';
import '../theme/app_theme.dart';

/// Chooses how the app talks to the car: simulation or Wi-Fi WebSocket.
///
/// The dialog is height-aware (it scrolls instead of overflowing on short
/// landscape phones) and keeps connection errors inline.
class ConnectionDialog extends StatefulWidget {
  const ConnectionDialog({super.key});

  @override
  State<ConnectionDialog> createState() => _ConnectionDialogState();
}

class _ConnectionDialogState extends State<ConnectionDialog> {
  late ConnectionType _selectedType;
  late final TextEditingController _hostController;
  late final TextEditingController _portController;

  String? _errorText;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    final provider = context.read<RobotControllerProvider>();
    _selectedType = provider.connectionType;
    final endpoint = _selectedType == ConnectionType.wifi
        ? Uri.tryParse('ws://${provider.connectionEndpoint}')
        : null;
    _hostController = TextEditingController(
      text: endpoint?.host ?? '192.168.4.1',
    );
    _portController = TextEditingController(
      text: endpoint?.port.toString() ?? '80',
    );
  }

  @override
  void dispose() {
    _hostController.dispose();
    _portController.dispose();
    super.dispose();
  }

  Future<void> _connect(RobotControllerProvider provider) async {
    final params = <String, dynamic>{};

    if (_selectedType == ConnectionType.wifi) {
      final host = _hostController.text.trim();
      if (host.isEmpty) {
        setState(() {
          _errorText = 'Enter the ESP32 IP address, for example 192.168.4.1.';
        });
        return;
      }
      params['host'] = host;
      final port = int.tryParse(_portController.text.trim());
      if (port == null || port < 1 || port > 65535) {
        setState(() => _errorText = 'Enter a port from 1 to 65535.');
        return;
      }
      params['port'] = port;
    } else {
      params['endpoint'] = 'Simulated ESP32';
    }

    setState(() {
      _errorText = null;
      _isBusy = true;
    });

    final navigator = Navigator.of(context);
    FocusScope.of(context).unfocus();
    await provider.switchService(_selectedType, params);
    if (!mounted) return;
    if (provider.isConnected) {
      navigator.pop();
    } else {
      setState(() {
        _isBusy = false;
        _errorText =
            'Could not connect. Check your Wi-Fi network, ESP32 address and port.';
      });
    }
  }

  Future<void> _disconnect(RobotControllerProvider provider) async {
    final navigator = Navigator.of(context);
    await provider.activeService.disconnect();
    if (!mounted) return;
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RobotControllerProvider>();
    final media = MediaQuery.of(context);

    return Dialog(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: media.size.height * 0.92,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context),
              const SizedBox(height: 10),
              _buildTypeTabs(),
              const SizedBox(height: 12),
              if (_selectedType == ConnectionType.wifi)
                _buildWifiForm()
              else
                _buildMockForm(),
              if (_errorText != null) ...[
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 15,
                      color: AppTheme.emergencyStop,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _errorText!,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.emergencyStop,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              _buildActions(provider),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.tune_rounded, color: AppTheme.driveAccent, size: 20),
        const SizedBox(width: 8),
        const Expanded(
          child: Text(
            'ESP32 Connection Setup',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
          ),
        ),
        IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(
            Icons.close_rounded,
            size: 20,
            color: AppTheme.textSecondary,
          ),
          tooltip: 'Close',
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }

  Widget _buildTypeTabs() {
    return Row(
      children: [
        _buildTypeTab(ConnectionType.mock, 'Simulation', Icons.science_rounded),
        const SizedBox(width: 8),
        _buildTypeTab(ConnectionType.wifi, 'Wi-Fi', Icons.wifi_rounded),
      ],
    );
  }

  Widget _buildTypeTab(ConnectionType type, String label, IconData icon) {
    final bool isSelected = _selectedType == type;

    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(19),
        onTap: () => setState(() {
          _selectedType = type;
          _errorText = null;
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? AppTheme.driveAccent.withAlpha(38)
                : AppTheme.surfaceElevated,
            borderRadius: BorderRadius.circular(19),
            border: Border.all(
              color: isSelected ? AppTheme.driveAccent : AppTheme.surfaceBorder,
              width: 1.2,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 18,
                color: isSelected
                    ? AppTheme.driveAccent
                    : AppTheme.textSecondary,
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isSelected
                        ? AppTheme.textPrimary
                        : AppTheme.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWifiForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Join the car access point (ESP32_Robot_Remote) or the same network, '
          'then enter its address for the /ws WebSocket.',
          style: TextStyle(
            fontSize: 13,
            color: AppTheme.textSecondary,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: TextField(
                controller: _hostController,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'ESP32 IP Address',
                  hintText: '192.168.4.1',
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _portController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Port',
                  hintText: '80',
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMockForm() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(AppTheme.controlRadius),
        border: Border.all(color: AppTheme.surfaceBorder),
      ),
      child: const Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: AppTheme.driveAccent,
            size: 20,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Simulation mode prints every command to the debug console and '
              'records it in the on-screen log, so the UI can be tested '
              'without hardware.',
              style: TextStyle(
                fontSize: 11.5,
                color: AppTheme.textSecondary,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActions(RobotControllerProvider provider) {
    final String statusText = switch (provider.status) {
      ConnectionStatus.connected =>
        provider.connectionType == ConnectionType.wifi
            ? 'CONNECTED'
            : 'SIMULATION',
      ConnectionStatus.connecting => 'CONNECTING...',
      ConnectionStatus.error => 'ERROR',
      ConnectionStatus.disconnected => 'NOT CONNECTED',
    };

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              provider.isConnected
                  ? Icons.link_rounded
                  : Icons.link_off_rounded,
              size: 14,
              color: AppTheme.textMuted,
            ),
            const SizedBox(width: 5),
            Text(
              statusText,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppTheme.textMuted,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        if (provider.isConnected)
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.emergencyStop,
              visualDensity: VisualDensity.compact,
            ),
            onPressed: _isBusy ? null : () => _disconnect(provider),
            icon: const Icon(Icons.link_off_rounded, size: 17),
            label: const Text('Disconnect'),
          ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.driveAccent,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(19),
            ),
          ),
          onPressed: _isBusy ? null : () => _connect(provider),
          icon: _isBusy
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.power_settings_new_rounded, size: 17),
          label: Text(
            _isBusy ? 'Connecting' : 'Connect',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}
