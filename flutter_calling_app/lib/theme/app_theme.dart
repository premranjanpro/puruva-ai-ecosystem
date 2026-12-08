import 'package:flutter/material.dart';

class AppTheme {
  static ThemeData dark = ThemeData.dark(useMaterial3: true).copyWith(
    scaffoldBackgroundColor: const Color(0xff080712),
    colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff8b5cf6), brightness: Brightness.dark),
  );
}

BoxDecoration premiumBox() => BoxDecoration(
  color: Colors.white.withOpacity(.09),
  borderRadius: BorderRadius.circular(26),
  border: Border.all(color: Colors.white.withOpacity(.13)),
);

BoxDecoration premiumGradientBox() => BoxDecoration(
  borderRadius: BorderRadius.circular(30),
  gradient: const LinearGradient(colors: [Color(0xff7c3aed), Color(0xffec4899), Color(0xfff97316)]),
  boxShadow: [BoxShadow(color: Colors.pinkAccent.withOpacity(.25), blurRadius: 40)],
);
