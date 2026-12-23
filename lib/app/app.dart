import 'package:flutter/material.dart';
import '../screens/photo_editor_screen.dart';

class PhotoForgeApp extends StatelessWidget {
  const PhotoForgeApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'مصور منتجاتي – محلات بن عبيد',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xff006b60),
        primary: const Color(0xff14243c),
        secondary: const Color(0xffd6b35a),
        surface: Colors.white,
      ),
      scaffoldBackgroundColor: const Color(0xfff6f7f3),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xff14243c),
        foregroundColor: Colors.white,
        centerTitle: false,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      chipTheme: ChipThemeData(
        selectedColor: const Color(0xff14243c),
        checkmarkColor: Colors.white,
        labelStyle: TextStyle(
          fontWeight: FontWeight.w600,
          color: WidgetStateColor.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? Colors.white
                : const Color(0xff14243c),
          ),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    home: const Directionality(
      textDirection: TextDirection.rtl,
      child: PhotoEditorScreen(),
    ),
  );
}
