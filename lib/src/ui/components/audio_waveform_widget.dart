import 'dart:math';
import 'package:flutter/material.dart';
import '../theme/theme.dart';

class AudioWaveformWidget extends StatefulWidget {
  final bool isAnimating;
  final double height;

  const AudioWaveformWidget({
    super.key,
    this.isAnimating = true,
    this.height = 120,
  });

  @override
  State<AudioWaveformWidget> createState() => _AudioWaveformWidgetState();
}

class _AudioWaveformWidgetState extends State<AudioWaveformWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  final Random _random = Random();

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return CustomPaint(
          size: Size(double.infinity, widget.height),
          painter: WaveformPainter(
            animationValue: widget.isAnimating ? _controller.value : 0,
            random: _random,
          ),
        );
      },
    );
  }
}

class WaveformPainter extends CustomPainter {
  final double animationValue;
  final Random random;

  WaveformPainter({
    required this.animationValue,
    required this.random,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.fill
      ..shader = const LinearGradient(
        colors: [AppColors.primaryCore, AppColors.intelligenceLilac],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    const barWidth = 3.0;
    const barGap = 2.0;
    final totalBars = (size.width / (barWidth + barGap)).floor();

    for (int i = 0; i < totalBars; i++) {
      final x = i * (barWidth + barGap);
      final baseHeight = size.height * 0.3;
      final variation = random.nextDouble() * size.height * 0.4;
      final animatedHeight = baseHeight +
          variation * (0.5 + animationValue * 0.5);
      
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          x,
          (size.height - animatedHeight) / 2,
          barWidth,
          animatedHeight,
        ),
        const Radius.circular(barWidth / 2),
      );
      
      canvas.drawRRect(rect, paint);
    }
  }

  @override
  bool shouldRepaint(WaveformPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue;
  }
}
