import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class ControlPanelCard extends StatelessWidget {
  const ControlPanelCard({super.key, required this.child, this.dark = false});
  final Widget child;
  final bool dark;
  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).height < 430;
    final pad = compact ? 10.0 : 16.0;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: dark ? AppTheme.textPrimary : AppTheme.surface.withAlpha(244),
        borderRadius: BorderRadius.circular(compact ? 28 : 38),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F733909),
            offset: Offset(0, 6),
            blurRadius: 18,
          ),
        ],
      ),
      child: Padding(padding: EdgeInsets.all(pad), child: child),
    );
  }
}

class PanelHeading extends StatelessWidget {
  const PanelHeading(
    this.icon,
    this.title,
    this.color, {
    super.key,
    this.hint,
    this.dark = false,
  });
  final IconData icon;
  final String title;
  final Color color;
  final String? hint;
  final bool dark;
  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).height < 430;
    return Row(
      children: [
        Icon(icon, color: color, size: compact ? 21 : 25),
        const SizedBox(width: 5),
        Expanded(
          flex: 3,
          child: FittedBox(
            alignment: Alignment.centerLeft,
            fit: BoxFit.scaleDown,
            child: Text(
              title,
              style: TextStyle(
                color: dark ? Colors.white : AppTheme.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: compact ? 17 : 21,
                letterSpacing: -.5,
              ),
            ),
          ),
        ),
        if (hint != null) ...[
          const SizedBox(width: 5),
          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  hint!,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    letterSpacing: .65,
                    fontSize: compact ? 10 : 11,
                    color: dark ? const Color(0xffd1cdec) : AppTheme.textMuted,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
