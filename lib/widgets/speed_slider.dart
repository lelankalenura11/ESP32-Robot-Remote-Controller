import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/robot_controller_provider.dart';
import '../theme/app_theme.dart';

class SpeedSlider extends StatelessWidget {
  const SpeedSlider({super.key});
  @override
  Widget build(BuildContext context) {
    final p = context.watch<RobotControllerProvider>();
    return Column(
      children: [
        if (MediaQuery.sizeOf(context).height >= 350)
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Icon(
                  Icons.speed_rounded,
                  size: 16,
                  color: AppTheme.textSecondary,
                ),
                SizedBox(width: 6),
                Text(
                  'Speed',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        Row(
          children: [
            for (int i = 1; i <= 3; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: TextButton(
                    style: TextButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      minimumSize: Size(
                        0,
                        MediaQuery.sizeOf(context).height < 430 ? 39 : 48,
                      ),
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          i == p.driveSpeed ? 32 : 11,
                        ),
                      ),
                      backgroundColor: i == p.driveSpeed
                          ? AppTheme.driveAccent
                          : AppTheme.surfaceElevated,
                      foregroundColor: i == p.driveSpeed
                          ? Colors.white
                          : AppTheme.textPrimary,
                    ),
                    onPressed: () => p.setDriveSpeed(i),
                    child: FittedBox(
                      child: Text(
                        ['Low', 'Medium', 'High'][i - 1],
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
