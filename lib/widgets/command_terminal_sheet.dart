import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/robot_command.dart';
import '../providers/robot_controller_provider.dart';
import '../theme/app_theme.dart';

/// Bottom sheet showing outgoing commands and incoming ESP32 replies.
class CommandTerminalSheet extends StatelessWidget {
  const CommandTerminalSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RobotControllerProvider>();
    final logs = provider.commandLogs;

    return Container(
      height: MediaQuery.of(context).size.height * 0.78,
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        border: Border(
          top: BorderSide(color: AppTheme.surfaceBorder, width: 1.4),
        ),
      ),
      child: Column(
        children: [
          _buildHeader(context, provider),
          Expanded(
            child: logs.isEmpty
                ? _buildEmptyState()
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    itemCount: logs.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 2),
                    itemBuilder: (context, index) => _buildRow(logs[index]),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, RobotControllerProvider provider) {
    final int count = provider.commandLogs.length;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppTheme.surfaceBorder)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.receipt_long_rounded,
            color: AppTheme.driveAccent,
            size: 20,
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Command log',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
                Text(
                  'Outgoing commands and ESP32 replies',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10.5, color: AppTheme.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            count == 1 ? '1 event' : '$count events',
            style: AppTheme.captionStyle,
          ),
          TextButton.icon(
            onPressed: provider.clearLogs,
            icon: const Icon(Icons.delete_outline_rounded, size: 16),
            label: const Text('Clear'),
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.textSecondary,
              visualDensity: VisualDensity.compact,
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
      ),
    );
  }

  Widget _buildEmptyState() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.receipt_long_rounded,
              size: 34,
              color: AppTheme.textMuted,
            ),
            SizedBox(height: 10),
            Text(
              'No commands yet',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppTheme.textSecondary,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Hold any control on the dashboard to see the outgoing signals.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                color: AppTheme.textMuted,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(CommandLogEntry item) {
    final bool isOutgoing = item.isOutgoing;
    final action = isOutgoing
        ? switch (item.command) {
            RobotCommands.driveFwd => 'Forward',
            RobotCommands.driveBwd => 'Reverse',
            RobotCommands.driveLeft => 'Left',
            RobotCommands.driveRight => 'Right',
            RobotCommands.driveStop => 'Stop drive',
            'D:FL' => 'Forward left',
            'D:FR' => 'Forward right',
            'D:BL' => 'Reverse left',
            'D:BR' => 'Reverse right',
            _ => null,
          }
        : null;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.formattedTime,
          style: AppTheme.monoStyle.copyWith(
            fontSize: 10.5,
            color: AppTheme.textMuted,
          ),
        ),
        const SizedBox(width: 8),
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(
            isOutgoing ? Icons.north_east_rounded : Icons.south_west_rounded,
            size: 13,
            color: isOutgoing ? AppTheme.driveAccent : AppTheme.wedgeAccent,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            action == null ? item.command : '${item.command}  $action',
            style: AppTheme.monoStyle.copyWith(
              fontWeight: FontWeight.w600,
              color: isOutgoing ? AppTheme.textPrimary : AppTheme.wedgeAccent,
            ),
          ),
        ),
      ],
    );
  }
}
