import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../widgets/controller_backdrop.dart';
import 'package:provider/provider.dart';
import '../models/robot_command.dart';
import '../providers/robot_controller_provider.dart';
import '../services/app_haptics.dart';
import '../theme/app_theme.dart';
import '../widgets/arm_control_panel.dart';
import '../widgets/command_terminal_sheet.dart';
import '../widgets/connection_dialog.dart';
import '../widgets/dpad_control.dart';

class ControllerScreen extends StatefulWidget {
  const ControllerScreen({super.key});
  @override
  State<ControllerScreen> createState() => _ControllerScreenState();
}

class _ControllerScreenState extends State<ControllerScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      context.read<RobotControllerProvider>().stopAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<RobotControllerProvider>();
    final live = p.connectionType == ConnectionType.wifi;
    final status = switch (p.status) {
      ConnectionStatus.connected => live ? p.connectionEndpoint : 'Simulation',
      ConnectionStatus.connecting => 'Connecting...',
      ConnectionStatus.error => 'Retry Wi-Fi',
      ConnectionStatus.disconnected => 'Connect',
    };
    final color = p.isConnected
        ? (live ? const Color(0xff006447) : AppTheme.textPrimary)
        : AppTheme.textSecondary;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) {
            final compact = c.maxHeight < 430 || c.maxWidth < 740;
            final gap = compact ? 10.0 : 18.0;
            final bar = compact ? 50.0 : 68.0;
            final artHeight = math.min(c.maxHeight * .36, c.maxWidth * .245);
            return Stack(
              fit: StackFit.expand,
              children: [
                ControllerBackdrop(artHeight: artHeight),
                _dashboard(
                  context,
                  p,
                  live,
                  status,
                  color,
                  c,
                  compact,
                  gap,
                  bar,
                  artHeight,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _dashboard(
    BuildContext context,
    RobotControllerProvider p,
    bool live,
    String status,
    Color color,
    BoxConstraints c,
    bool compact,
    double gap,
    double bar,
    double artHeight,
  ) {
    return Padding(
      padding: EdgeInsets.fromLTRB(gap, gap / 2, gap, gap),
      child: Column(
        children: [
          SizedBox(
            height: bar,
            child: Row(
              children: [
                const _RaceMark(),
                if (c.maxWidth >= (compact ? 800 : 970)) ...[
                  const SizedBox(width: 7),
                  Text(
                    'Remote Controller',
                    style: TextStyle(
                      fontSize: compact ? 19 : 25,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -.9,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
                SizedBox(width: gap),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: c.maxWidth * .20),
                      child: TextButton.icon(
                        style: TextButton.styleFrom(
                          backgroundColor: live
                              ? const Color(0xffbdebd3)
                              : AppTheme.surface,
                          foregroundColor: color,
                        ),
                        onPressed: () {
                          p.stopAll();
                          showDialog(
                            context: context,
                            builder: (_) => const ConnectionDialog(),
                          );
                        },
                        icon: Icon(
                          live ? Icons.wifi_rounded : Icons.tune_rounded,
                          size: 18,
                        ),
                        label: Text(
                          status,
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton.filledTonal(
                  style: IconButton.styleFrom(
                    backgroundColor: AppTheme.surface,
                  ),
                  tooltip: 'Command log',
                  onPressed: () {
                    p.stopAll();
                    showModalBottomSheet(
                      context: context,
                      backgroundColor: Colors.transparent,
                      isScrollControlled: true,
                      builder: (_) => const CommandTerminalSheet(),
                    );
                  },
                  icon: const Icon(
                    Icons.terminal_rounded,
                    color: AppTheme.textSecondary,
                  ),
                ),
                SizedBox(width: gap / 2),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    backgroundColor: AppTheme.textPrimary,
                    foregroundColor: Colors.white,
                    disabledForegroundColor: Colors.white70,
                    minimumSize: Size(0, compact ? 40 : 48),
                    padding: EdgeInsets.symmetric(
                      horizontal: compact ? 11 : 16,
                    ),
                  ),
                  onPressed: p.ready && !p.centering
                      ? () {
                          p.stopAll();
                          showDialog(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Center all four servos?'),
                              content: const Text(
                                'Slowly move one servo at a time. Set the shoulder, elbow and gripper to 45\u00b0 and the wedge to 90\u00b0.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () {
                                    Navigator.pop(ctx);
                                    p.center();
                                  },
                                  child: const Text('Center'),
                                ),
                              ],
                            ),
                          );
                        }
                      : null,
                  icon: const Icon(Icons.center_focus_strong_rounded, size: 19),
                  label: Text(p.centering ? 'Centering' : 'Center'),
                ),
                SizedBox(width: gap),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.emergencyStop,
                    foregroundColor: Colors.white,
                    minimumSize: Size(0, compact ? 40 : 46),
                    padding: EdgeInsets.symmetric(
                      horizontal: compact ? 12 : 20,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(40),
                    ),
                  ),
                  onPressed: () {
                    p.stopAll(force: true);
                    AppHaptics.emergencyStop();
                  },
                  icon: const Icon(Icons.stop_circle_rounded),
                  label: const Text(
                    'STOP',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: gap / 2),
          Expanded(
            child: IgnorePointer(
              ignoring: !p.isConnected,
              child: Opacity(
                opacity: p.isConnected ? 1 : .45,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Expanded(flex: 29, child: DPadControl()),
                    SizedBox(width: gap),
                    Expanded(
                      flex: 42,
                      child: Padding(
                        padding: EdgeInsets.only(
                          top: math.max(0, artHeight - bar - gap),
                        ),
                        child: const ArmControlPanel(),
                      ),
                    ),
                    SizedBox(width: gap),
                    const Expanded(
                      flex: 29,
                      child: DPadControl(steering: true),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RaceMark extends StatelessWidget {
  const _RaceMark();
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: const _Rosette(),
    child: const SizedBox.square(
      dimension: 39,
      child: Icon(
        Icons.sports_motorsports_rounded,
        size: 24,
        color: Colors.white,
      ),
    ),
  );
}

class _Rosette extends CustomPainter {
  const _Rosette();
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    for (int i = 0; i < 120; i++) {
      final angle = i * math.pi / 60;
      final r = size.width * (.465 + .036 * math.cos(angle * 10));
      final x = size.width / 2 + r * math.cos(angle),
          y = size.height / 2 + r * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path..close(), Paint()..color = AppTheme.driveAccent);
  }

  @override
  bool shouldRepaint(_Rosette oldDelegate) => false;
}
