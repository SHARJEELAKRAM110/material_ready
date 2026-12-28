import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

const appName = 'Moved Yet';

/// The address the site is running on, for the share card. Empty when it's
/// running locally, so that a card never points people to localhost.
String siteHost([Uri? page]) {
  final uri = page ?? Uri.base;
  final local = const {'localhost', '127.0.0.1', '[::1]', '::1'};
  return uri.isScheme('https') && !local.contains(uri.host) ? uri.host : '';
}

const blue = Color(0xFF1B3FD6);
const deepBlue = Color(0xFF142FA3);
const paleBlue = Color(0xFFE3E9FF);
const orange = Color(0xFFFF8A3D);
const ink = Color(0xFF10131A);
const muted = Color(0xFF4A5162);

ThemeData buildTheme() {
  final base = ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: blue, primary: blue),
    scaffoldBackgroundColor: Colors.white,
  );
  final button = ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 24, vertical: 14),
    ),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    textStyle: WidgetStatePropertyAll(
      GoogleFonts.instrumentSans(fontSize: 16, fontWeight: FontWeight.w600),
    ),
  );
  return base.copyWith(
    textTheme: GoogleFonts.instrumentSansTextTheme(base.textTheme)
        .apply(bodyColor: ink, displayColor: ink),
    filledButtonTheme: FilledButtonThemeData(style: button),
    outlinedButtonTheme: OutlinedButtonThemeData(style: button),
    textButtonTheme: TextButtonThemeData(style: button),
  );
}

/// The app's font. Colour is inherited unless given.
TextStyle sans(
  double size, {
  FontWeight weight = FontWeight.w400,
  double height = 1.5,
  double tracking = 0,
  Color? color,
}) => GoogleFonts.instrumentSans(
  fontSize: size,
  fontWeight: weight,
  height: height,
  letterSpacing: tracking * size,
  color: color,
);
