import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/robot_command.dart';
import '../providers/robot_controller_provider.dart';
import '../theme/app_theme.dart';
import 'control_panel_card.dart';

class ArmControlPanel extends StatelessWidget {
  const ArmControlPanel({super.key});
  @override
  Widget build(BuildContext context) {
    final p = context.watch<RobotControllerProvider>();
    return ControlPanelCard(
      dark: true,
      child: Column(
        children: [
          PanelHeading(
            dark: true,
            Icons.precision_manufacturing_rounded,
            'Robotic arm',
            const Color(0xFFCBB9FF),
            hint: !p.ready
                ? p.syncError ?? 'WAITING FOR SYNC'
                : p.centering
                ? 'CENTERING'
                : p.moving
                ? 'MOVING'
                : 'DRAG HANDLES',
          ),
          const SizedBox(height: 6),
          const Expanded(
            child: Row(
              children: [
                Expanded(child: _JointSlider(1, 'Shoulder')),
                Expanded(child: _JointSlider(2, 'Elbow')),
                Expanded(child: _JointSlider(3, 'Gripper')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _JointSlider extends StatelessWidget {
  const _JointSlider(this.index, this.name);
  final int index;
  final String name;
  @override
  Widget build(BuildContext context) {
    final p = context.watch<RobotControllerProvider>();
    final value = p.angle(index);
    final max = RobotCommands.limits[index];
    const accent = Color(0xFFCBB9FF);
    return LayoutBuilder(
      builder: (context, c) {
        final large = c.maxHeight > 315;
        return Column(
          children: [
            if (c.maxHeight >= 310) ...[
              SizedBox(
                height: large ? 42 : 30,
                width: large ? 50 : 36,
                child: FittedBox(
                  child: CustomPaint(
                    size: const Size(42, 36),
                    painter: _Joint(index, accent),
                  ),
                ),
              ),
              const SizedBox(height: 4),
            ],
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                name,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: large ? 16 : 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                p.ready ? '${p.formattedAngle(value)}\u00b0' : '--',
                style: TextStyle(
                  fontSize: large ? 24 : 18,
                  fontWeight: FontWeight.bold,
                  color: accent,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            Expanded(
              child: Semantics(
                label: name,
                child: RotatedBox(
                  quarterTurns: 3,
                  child: KeyedSubtree(
                    key: ValueKey(p.motionSession),
                    child: Slider(
                      key: ValueKey('servo$index'),
                      allowedInteraction: SliderInteraction.slideThumb,
                      value: (p.centering ? value : p.target(index)).toDouble(),
                      max: max.toDouble(),
                      semanticFormatterCallback: (v) =>
                          '${p.formattedAngle(v)} degrees',
                      onChanged: !p.ready || p.centering
                          ? null
                          : (v) {
                              p.setAngle(index, v);
                            },
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

// The highlighted pivot identifies the joint, independent of servo calibration.
class _Joint extends CustomPainter {
  const _Joint(this.index, this.accent);
  final int index;
  final Color accent;
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0xffa7a9be);
    const joints = [Offset(8, 28), Offset(17, 7), Offset(31, 16)];
    canvas.drawPath(
      Path()
        ..moveTo(2, 33)
        ..lineTo(14, 33)
        ..moveTo(8, 28)
        ..lineTo(17, 7)
        ..lineTo(31, 16),
      pen,
    );
    if (index == 3) pen.color = accent;
    canvas.drawPath(
      Path()
        ..moveTo(31, 16)
        ..lineTo(39, 17)
        ..lineTo(40, 23)
        ..moveTo(31, 16)
        ..lineTo(29, 24)
        ..lineTo(34, 27),
      pen,
    );
    for (int i = 0; i < 3; i++) {
      final selected = i + 1 == index;
      pen
        ..style = PaintingStyle.fill
        ..color = AppTheme.textPrimary;
      canvas.drawCircle(joints[i], 5, pen);
      pen
        ..style = PaintingStyle.stroke
        ..color = selected ? accent : const Color(0xffa7a9be);
      canvas.drawCircle(joints[i], selected ? 5 : 3, pen);
    }
  }

  @override
  bool shouldRepaint(_Joint oldDelegate) =>
      oldDelegate.index != index || oldDelegate.accent != accent;
}
