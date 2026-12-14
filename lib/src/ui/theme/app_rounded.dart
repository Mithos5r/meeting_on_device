import 'package:flutter/material.dart';

/// Border radius tokens, aligned to the mockups' Tailwind scale
/// (`docs/design/old/<screen>/code.html`): rounded 4 / md 6 / lg 8 / xl 12 /
/// 2xl 16 / 3xl 24 / full.
class AppRounded {
  AppRounded._();

  static const double sm = 4.0; // 'rounded'
  static const double md = 6.0; // 'rounded-md'
  static const double lg = 8.0; // 'rounded-lg'
  static const double xl = 12.0; // 'rounded-xl' — cards, buttons
  static const double xxl = 16.0; // 'rounded-2xl' — bubbles, tab containers
  static const double xxxl = 24.0; // 'rounded-3xl' — legacy large surfaces
  static const double full = 9999.0; // pills

  // BorderRadius objects
  static const BorderRadius borderRadiusSm = BorderRadius.all(
    Radius.circular(sm),
  );
  static const BorderRadius borderRadiusMd = BorderRadius.all(
    Radius.circular(md),
  );
  static const BorderRadius borderRadiusLg = BorderRadius.all(
    Radius.circular(lg),
  );
  static const BorderRadius borderRadiusXl = BorderRadius.all(
    Radius.circular(xl),
  );
  static const BorderRadius borderRadiusXxl = BorderRadius.all(
    Radius.circular(xxl),
  );
  static const BorderRadius borderRadiusXxxl = BorderRadius.all(
    Radius.circular(xxxl),
  );
  static const BorderRadius borderRadiusFull = BorderRadius.all(
    Radius.circular(full),
  );
}
