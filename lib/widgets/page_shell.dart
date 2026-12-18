import 'package:material_ui/material_ui.dart';

import '../screens/home_screen.dart';
import '../screens/transfers_screen.dart';
import 'app_background.dart';
import 'side_menu.dart';
import 'home/header_card.dart';
import '../screens/pairing_screen.dart';
import '../net/pc_status.dart';

class PageShell extends StatefulWidget {
  const PageShell({
    super.key,
    required this.pcName,
    required this.current,
    required this.child,
  });
  final String pcName, current;
  final Widget child;
  @override
  State<PageShell> createState() => _PageShellState();
}

class _PageShellState extends State<PageShell> {
  static const speed = Duration(milliseconds: 220);
  bool open = false;
  @override
  void initState() {
    super.initState();
    PcStatus.instance.check();
  }

  void setMenu(bool value) => setState(() => open = value);

  void select(String label) {
    setMenu(false);
    if (label == widget.current) return;
    final Widget? page = switch (label) {
      'Inicio' => HomeScreen(pcName: widget.pcName),
      'Transferencias' => TransfersScreen(pcName: widget.pcName),
      'Conexión PC' => const PairingScreen(autoEnter: false),
      _ => null,
    };
    if (page == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Próximamente'),
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !open,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) setMenu(false);
    },
    child: Scaffold(
      body: AppBackground(
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  HeaderCard(
                    pcName: widget.pcName,
                    onMenu: () => setMenu(true),
                  ),
                  const SizedBox(height: 12),
                  Expanded(child: widget.child),
                ],
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                ignoring: !open,
                child: GestureDetector(
                  onTap: () => setMenu(false),
                  child: AnimatedOpacity(
                    duration: speed,
                    opacity: open ? 1 : 0,
                    child: const ColoredBox(color: Colors.black54),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 12,
              top: 12,
              bottom: 12,
              width: 224,
              child: IgnorePointer(
                ignoring: !open,
                child: AnimatedSlide(
                  duration: speed,
                  curve: Curves.easeOutCubic,
                  offset: Offset(open ? 0 : -1.5, 0),
                  child: SideMenu(
                    open: open,
                    current: widget.current,
                    onSelect: select,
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
