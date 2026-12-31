import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/robot_controller_provider.dart';
import '../models/robot_command.dart';
import '../theme/app_theme.dart';

class WedgeControlPanel extends StatelessWidget {
  const WedgeControlPanel({super.key});
  @override
  Widget build(BuildContext context) {
    final p = context.watch<RobotControllerProvider>();
    final value = p.angle(0);
    return Column(
      children: [
        Row(
          children: [
            const Icon(
              Icons.vertical_align_top_rounded,
              color: AppTheme.wedgeAccent,
              size: 18,
            ),
            const SizedBox(width: 4),
            const Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Front wedge',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
            Text(
              p.ready ? '${p.formattedAngle(value)}\u00b0' : '--',
              style: const TextStyle(
                color: AppTheme.wedgeAccent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        Semantics(
          label: 'Front wedge',
          child: KeyedSubtree(
            key: ValueKey(p.motionSession),
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 18,
                thumbSize: const WidgetStatePropertyAll(Size(4, 34)),
                inactiveTrackColor: const Color(0xffffe5ac),
                thumbColor: AppTheme.textPrimary,
              ),
              child: Slider(
                key: const ValueKey('servo0'),
                activeColor: const Color(0xffbc6500),
                max: RobotCommands.limits[0].toDouble(),
                value: (p.centering ? value : p.target(0)).toDouble(),
                onChanged: !p.ready || p.centering
                    ? null
                    : (v) {
                        p.setAngle(0, v);
                      },
              ),
            ),
          ),
        ),
      ],
    );
  }
}
