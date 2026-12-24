import 'package:material_ui/material_ui.dart';

import '../../domain/models.dart';

/// Chips to show every kind of work, or only maintenance, repairs or
/// projects.
class WorkTypeFilter extends StatelessWidget {
  const WorkTypeFilter({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  /// Null shows everything.
  final WorkType? selected;
  final ValueChanged<WorkType?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        ChoiceChip(
          label: const Text('All'),
          selected: selected == null,
          onSelected: (_) => onChanged(null),
        ),
        for (final type in WorkType.values)
          ChoiceChip(
            label: Text(type.plural),
            selected: selected == type,
            onSelected: (_) => onChanged(selected == type ? null : type),
          ),
      ],
    );
  }
}
