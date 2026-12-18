import 'package:material_ui/material_ui.dart';

import '../widgets/page_shell.dart';
import '../widgets/transfers/phone_card.dart';
import '../widgets/transfers/manager_card.dart';

class TransfersScreen extends StatelessWidget {
  const TransfersScreen({super.key, required this.pcName});
  final String pcName;

  @override
  Widget build(BuildContext context) => PageShell(
    pcName: pcName,
    current: 'Transferencias',
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: 5, child: PhoneCard(pcName: pcName)),
        const SizedBox(width: 12),
        const Expanded(flex: 7, child: ManagerCard()),
      ],
    ),
  );
}
