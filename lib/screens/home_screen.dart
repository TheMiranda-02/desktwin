import 'package:material_ui/material_ui.dart';

import '../widgets/page_shell.dart';
import '../widgets/home/clock_card.dart';
import '../widgets/home/media_card.dart';
import '../widgets/home/stats_row.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.pcName});
  final String pcName;

  @override
  Widget build(BuildContext context) => PageShell(
    pcName: pcName,
    current: 'Inicio',
    child: const Row(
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
  );
}
