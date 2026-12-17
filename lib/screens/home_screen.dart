import 'package:material_ui/material_ui.dart';

import '../widgets/app_background.dart';
import '../widgets/side_menu.dart';
import '../widgets/home/clock_card.dart';
import '../widgets/home/header_card.dart';
import '../widgets/home/media_card.dart';
import '../widgets/home/stats_row.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.pcName});
  final String pcName;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const speed = Duration(milliseconds: 220);
  bool open = false;

  void setMenu(bool value) => setState(() => open = value);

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
                  const Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: ClockCard()),
                              SizedBox(height: 12),
                              Expanded(child: StatsRow()),
                            ],
                          ),
                        ),
                        SizedBox(width: 12),
                        Expanded(child: MediaCard()),
                      ],
                    ),
                  ),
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
                  child: SideMenu(open: open, onClose: () => setMenu(false)),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
