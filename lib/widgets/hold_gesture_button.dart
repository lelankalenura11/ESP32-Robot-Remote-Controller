import 'package:flutter/material.dart';
import '../services/app_haptics.dart';
import '../theme/app_theme.dart';

class HoldGestureButton extends StatefulWidget {
  const HoldGestureButton({
    super.key,
    required this.semanticLabel,
    required this.icon,
    required this.iconSize,
    required this.width,
    required this.height,
    required this.borderRadius,
    required this.enabled,
    required this.active,
    required this.accentColor,
    required this.onHoldStart,
    required this.onHoldEnd,
  });
  final String semanticLabel;
  final IconData icon;
  final double width, height, iconSize;
  final BorderRadius borderRadius;
  final bool enabled, active;
  final Color accentColor;
  final VoidCallback onHoldStart, onHoldEnd;
  @override
  State<HoldGestureButton> createState() => _HoldState();
}

class _HoldState extends State<HoldGestureButton> {
  int? pointer;
  void release(PointerEvent event) {
    if (pointer != event.pointer) return;
    pointer = null;
    widget.onHoldEnd();
    AppHaptics.buttonRelease();
  }

  @override
  void didUpdateWidget(HoldGestureButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active) pointer = null;
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.accentColor;
    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.semanticLabel,
      onTap: widget.enabled
          ? () {
              widget.onHoldStart();
              widget.onHoldEnd();
            }
          : null,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) {
          if (!widget.enabled || pointer != null) return;
          pointer = e.pointer;
          widget.onHoldStart();
          AppHaptics.buttonPress();
        },
        onPointerMove: (e) {
          if (!(Offset.zero & Size(widget.width, widget.height)).contains(
            e.localPosition,
          )) {
            release(e);
          }
        },
        onPointerUp: release,
        onPointerCancel: release,
        child: AnimatedContainer(
          duration: Duration(milliseconds: widget.active ? 85 : 230),
          curve: Curves.easeOutCubic,
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: widget.active
                ? BorderRadius.circular(24)
                : widget.borderRadius,
            color: widget.active ? AppTheme.textPrimary : color,
          ),
          child: Icon(
            widget.icon,
            size: widget.iconSize,
            color: widget.active
                ? AppTheme.gold
                : color == AppTheme.gold
                ? AppTheme.textPrimary
                : Colors.white,
          ),
        ),
      ),
    );
  }
}
