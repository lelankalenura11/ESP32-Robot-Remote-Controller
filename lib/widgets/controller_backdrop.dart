import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Keep the entire car visible between the thumb controls. Only the edges
/// of the photo extend into the softly washed background on wider phones.
class ControllerBackdrop extends StatelessWidget {
  const ControllerBackdrop({super.key, required this.artHeight});
  final double artHeight;
  @override
  Widget build(BuildContext context) {
    const asset = 'assets/task_master.jpg';
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: AppTheme.background),
              ImageFiltered(
                imageFilter: ui.ImageFilter.blur(
                  sigmaX: 22,
                  sigmaY: 22,
                  tileMode: ui.TileMode.clamp,
                ),
                child: Image.asset(
                  asset,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  cacheWidth: 768,
                ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xfffae9c7),
                      Color(0xfffae9c7),
                      Color(0xbff3b36a),
                      Color(0xa6f5ac58),
                    ],
                    stops: [0, .18, .52, 1],
                  ),
                ),
              ),
              Positioned(
                top: -artHeight * .063,
                left: 0,
                right: 0,
                height: artHeight * 1.10,
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 4 / 3,
                    child: ShaderMask(
                      blendMode: BlendMode.dstIn,
                      shaderCallback: (r) => const LinearGradient(
                        colors: [
                          Colors.transparent,
                          Colors.black,
                          Colors.black,
                          Colors.transparent,
                        ],
                        stops: [0, .11, .91, 1],
                      ).createShader(r),
                      child: Image.asset(
                        asset,
                        filterQuality: FilterQuality.medium,
                        cacheWidth: 960,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
