import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Animated recording waveform, per the mockups: pill bars anchored to the
/// bottom, 6 px wide with 4 px gaps, discrete colors from the design palette
/// (`#2563EB`, `#8455EF`, `#004AC6`, `#6B38D4`).
///
/// Two data sources:
/// - [levels] — live microphone loudness (0.0-1.0, newest last). When
///   provided and non-empty, the bars render the sound ACTUALLY being
///   heard; the decorative jitter stops. The caller must send a FRESH
///   list per sample — painting keys off list identity, so an in-place
///   mutation of a long-lived list would never repaint (that bug froze
///   the bars once).
/// - nothing — the original decorative jitter (random heights re-rolled
///   every 160 ms while [isAnimating]), used where no live feed exists.
/// Either way the bars collapse to ~15 % when [isAnimating] is false.
class AudioWaveformWidget extends StatefulWidget {
  final bool isAnimating;
  final double height;

  /// Live loudness levels (0.0-1.0, newest last) from the microphone.
  final List<double>? levels;

  const AudioWaveformWidget({
    super.key,
    this.isAnimating = true,
    this.height = 80,
    this.levels,
  });

  @override
  State<AudioWaveformWidget> createState() => _AudioWaveformWidgetState();
}

class _AudioWaveformWidgetState extends State<AudioWaveformWidget> {
  static const _barWidth = 6.0;
  static const _barGap = 4.0;
  static const _jitter = Duration(milliseconds: 160);
  static const _collapsedFactor = 0.15;

  static const _colors = [
    AppColors.primaryContainer,
    AppColors.secondaryContainer,
    AppColors.primary,
    AppColors.secondary,
  ];

  Timer? _timer;
  final Random _random = Random();
  List<double> _factors = const [];

  bool get _hasLiveLevels {
    final live = widget.levels;
    return live != null && live.isNotEmpty;
  }

  @override
  void initState() {
    super.initState();
    if (!_hasLiveLevels) {
      _tick();
      _startTimer();
    }
  }

  @override
  void didUpdateWidget(AudioWaveformWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_hasLiveLevels) {
      // Live data arrives through rebuilds (a fresh list per sample) —
      // the decorative jitter must not fight it.
      _stopTimer();
    } else if (oldWidget.isAnimating != widget.isAnimating) {
      _tick();
      widget.isAnimating ? _startTimer() : _stopTimer();
    }
  }

  @override
  void dispose() {
    _stopTimer();
    super.dispose();
  }

  void _startTimer() {
    _stopTimer();
    // Live levels rebuild the widget from the outside — the jitter would
    // fight them.
    if (widget.isAnimating && !_hasLiveLevels) {
      _timer = Timer.periodic(_jitter, (_) => _tick());
    }
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _tick() {
    if (_hasLiveLevels) return; // real levels drive the bars now
    setState(() {
      _factors = List.generate(64, (_) => 0.2 + _random.nextDouble() * 0.8);
    });
  }

  @override
  Widget build(BuildContext context) {
    // Live mode paints the caller's list DIRECTLY — no internal copy, no
    // identity comparisons to get wrong. The jittered _factors only show
    // when there is no live feed.
    final live = widget.levels;
    final factors = (live != null && live.isNotEmpty) ? live : _factors;
    return CustomPaint(
      size: Size(double.infinity, widget.height),
      painter: _WaveformPainter(
        factors: factors,
        height: widget.height,
        barWidth: _barWidth,
        barGap: _barGap,
        colors: _colors,
        collapsed: !widget.isAnimating,
        collapsedFactor: _collapsedFactor,
      ),
    );
  }
}

class _WaveformPainter extends CustomPainter {
  final List<double> factors;
  final double height;
  final double barWidth;
  final double barGap;
  final List<Color> colors;
  final bool collapsed;
  final double collapsedFactor;

  _WaveformPainter({
    required this.factors,
    required this.height,
    required this.barWidth,
    required this.barGap,
    required this.colors,
    required this.collapsed,
    required this.collapsedFactor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final totalBars = factors.isNotEmpty
        ? factors.length
        : (size.width / 10).floor();
    final stride = barWidth + barGap;
    final usableWidth = size.width;
    final visibleBars = min(totalBars, (usableWidth / stride).floor());
    final startIndex = totalBars > visibleBars
        ? totalBars -
              visibleBars // newest bars on the right (live feed)
        : 0;

    for (var i = 0; i < visibleBars; i++) {
      final factor = collapsed
          ? collapsedFactor
          : factors[startIndex + i.clamp(0, factors.length - 1)];
      final barHeight = (size.height * factor).clamp(3.0, size.height);
      final x = i * stride;

      final paint = Paint()
        ..style = PaintingStyle.fill
        ..color = colors[i % colors.length];

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            x,
            size.height - barHeight, // bottom-anchored, like the mockup
            barWidth,
            barHeight,
          ),
          Radius.circular(barWidth / 2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WaveformPainter oldDelegate) {
    return oldDelegate.factors != factors || oldDelegate.collapsed != collapsed;
  }
}

/// Static mini sparkline for meeting-card footers: 2 px pill bars of varying
/// height in primary with one secondary accent bar, one bar softly pulsing.
class WaveformSparkline extends StatefulWidget {
  final double height;

  const WaveformSparkline({super.key, this.height = 16});

  @override
  State<WaveformSparkline> createState() => _WaveformSparklineState();
}

class _WaveformSparklineState extends State<WaveformSparkline>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    duration: const Duration(milliseconds: 900),
    vsync: this,
  )..repeat(reverse: true);

  static const _heights = [0.4, 0.9, 0.6, 0.75, 0.5, 1.0, 0.65, 0.8];

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, _) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(_heights.length, (i) {
              final isAccent = i == 5;
              final isPulsing = i == 3;
              final factor = isPulsing
                  ? _heights[i] * (0.6 + 0.4 * _pulse.value)
                  : _heights[i];
              return Container(
                margin: const EdgeInsets.only(right: 2),
                width: 2,
                height: (widget.height * factor).clamp(4.0, widget.height),
                decoration: BoxDecoration(
                  color: isAccent ? AppColors.secondary : AppColors.primary,
                  borderRadius: AppRounded.borderRadiusFull,
                ),
              );
            }),
          );
        },
      ),
    );
  }
}
