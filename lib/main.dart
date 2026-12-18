import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_keys.dart';
import 'screens/pairing_screen.dart';
import 'theme/app_colors.dart';
import 'transfers/transfer_controller.dart';
import 'net/pc_status.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await TransferController.instance.load();
  PcStatus.instance.start();
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messengerKey,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: surface,
        colorScheme: const ColorScheme.dark(primary: steel, surface: card),
        textTheme: GoogleFonts.ubuntuTextTheme(ThemeData.dark().textTheme),
      ),
      home: const PairingScreen(),
    ),
  );
}
