import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import 'aura_border.dart';

class SideMenu extends StatelessWidget {
  const SideMenu({
    super.key,
    required this.open,
    required this.current,
    required this.onSelect,
  });
  final bool open;
  final String current;
  final void Function(String label) onSelect;

  static const items = [
    (Icons.home, 'Inicio'),
    (Icons.widgets, 'Widgets'),
    (Icons.calendar_today, 'Calendario'),
    (Icons.edit_note, 'Notas'),
    (Icons.swap_horiz, 'Transferencias'),
    (Icons.music_note, 'Multimedia'),
    (Icons.computer, 'Conexión PC'),
    (Icons.settings, 'Ajustes'),
    (Icons.info_outline, 'Acerca de'),
  ];

  @override
  Widget build(BuildContext context) => AuraBorder(
    active: open,
    child: Material(
      color: card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: silver.withAlpha(50)),
      ),
      clipBehavior: Clip.antiAlias,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: ListView(
          padding: const EdgeInsets.all(6),
          children: [
            for (final (icon, label) in items)
              ListTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                selected: label == current,
                selectedColor: text,
                selectedTileColor: silver.withAlpha(35),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: Icon(icon, size: 20),
                title: Text(label),
                onTap: () => onSelect(label),
              ),
          ],
        ),
      ),
    ),
  );
}
