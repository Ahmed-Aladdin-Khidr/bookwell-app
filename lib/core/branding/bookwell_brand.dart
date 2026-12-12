import 'package:flutter/material.dart';

/// The same owned vector drives this mark, native launchers and web favicons.
class BookwellBrand extends StatelessWidget {
  const BookwellBrand({super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/brand/bookwell-mark.png',
          width: 36,
          height: 36,
          excludeFromSemantics: true,
        ),
        if (constraints.maxWidth >= 140) const SizedBox(width: 10),
        if (constraints.maxWidth >= 140)
          Flexible(
            child: Text(
              'Bookwell',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
      ],
    ),
  );
}

ThemeData bookwellTheme() => ThemeData(
  useMaterial3: true,
  colorScheme:
      ColorScheme.fromSeed(
        seedColor: const Color(0xff176b64),
        surface: Colors.white,
      ).copyWith(
        primary: const Color(0xff176b64),
        onPrimary: Colors.white,
        onSurface: const Color(0xff214348),
      ),
  scaffoldBackgroundColor: const Color(0xfff6faf8),
  appBarTheme: const AppBarTheme(
    centerTitle: false,
    backgroundColor: Color(0xfff6faf8),
    foregroundColor: Color(0xff214348),
    surfaceTintColor: Colors.transparent,
  ),
  cardTheme: CardThemeData(
    color: Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: const BorderSide(color: Color(0xffdce8e2)),
    ),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xffb8cec4)),
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size(48, 48),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(48, 48),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      side: const BorderSide(color: Color(0xffc7d9d2)),
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
  ),
);
