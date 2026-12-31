import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/robot_command.dart';
import '../providers/robot_controller_provider.dart';
import '../theme/app_theme.dart';
import 'control_panel_card.dart';
import 'hold_gesture_button.dart';
import 'speed_slider.dart';
import 'wedge_control_panel.dart';

class DPadControl extends StatelessWidget {
  const DPadControl({super.key, this.steering = false});
  final bool steering;
  static const driveKeys = [
    (RobotCommands.driveFwd, Icons.arrow_upward_rounded, 'Forward'),
    (RobotCommands.driveBwd, Icons.arrow_downward_rounded, 'Reverse'),
  ];
  static const turnKeys = [
    (RobotCommands.driveLeft, Icons.arrow_back_rounded, 'Left'),
    (RobotCommands.driveRight, Icons.arrow_forward_rounded, 'Right'),
  ];

  BorderRadius _shape(bool horizontal, bool first, double side) {
    final round = Radius.circular(side * .54);
    const joint = Radius.circular(10);
    if (horizontal) {
      return BorderRadius.horizontal(
        left: first ? round : joint,
        right: first ? joint : round,
      );
    }
    return BorderRadius.vertical(
      top: first ? round : joint,
      bottom: first ? joint : round,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<RobotControllerProvider>();
    final keys = steering ? turnKeys : driveKeys;
    final active = steering ? p.steering : p.throttle;
    final available = p.combined || p.activeDriveAction == null;
    final selected = keys.where((key) => key.$1 == active).firstOrNull;
    final accent = steering ? AppTheme.gold : AppTheme.driveAccent;
    return ControlPanelCard(
      child: Column(
        children: [
          PanelHeading(
            steering ? Icons.open_with_rounded : Icons.bolt_rounded,
            steering ? 'Steer' : 'Drive',
            steering ? AppTheme.wedgeAccent : AppTheme.driveAccent,
            hint: steering && selected != null && p.throttle == null
                ? 'PIVOT'
                : selected?.$3.toUpperCase() ??
                      (p.combined ? 'HOLD' : 'LEGACY'),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Flex(
                direction: steering ? Axis.horizontal : Axis.vertical,
                spacing: 5,
                children: [
                  for (final key in keys)
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, c) {
                          final side = c.biggest.shortestSide;
                          return Center(
                            child: HoldGestureButton(
                              semanticLabel: key.$3,
                              icon: key.$2,
                              iconSize: math.min(78, side * .64),
                              width: math.min(c.maxWidth, steering ? 180 : 350),
                              height: math.min(
                                c.maxHeight,
                                steering ? 380 : 188,
                              ),
                              borderRadius: _shape(
                                steering,
                                key == keys.first,
                                side,
                              ),
                              enabled:
                                  !p.centering &&
                                  ((available && active == null) ||
                                      active == key.$1),
                              active: active == key.$1,
                              accentColor: p.centering
                                  ? accent.withAlpha(105)
                                  : accent,
                              onHoldStart: () => p.startDrive(key.$1),
                              onHoldEnd: () => p.releaseDrive(key.$1),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (steering) const WedgeControlPanel() else const SpeedSlider(),
        ],
      ),
    );
  }
}
