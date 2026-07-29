import 'package:flutter/material.dart';

/// Corner radii for the compact player component family.
abstract final class AppRadii {
  static const BorderRadius card = BorderRadius.all(Radius.circular(16));
  static const BorderRadius control = BorderRadius.all(Radius.circular(14));
  static const BorderRadius capsule = BorderRadius.all(Radius.circular(999));
  static const BorderRadius dock = BorderRadius.vertical(
    top: Radius.circular(18),
  );
}
