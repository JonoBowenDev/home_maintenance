import 'package:material_ui/material_ui.dart';

import '../../domain/local_date.dart';
import '../common/job_tile.dart';

/// An optional date in a form: "Not set" until picked, with a way to clear
/// it again.
class DateFieldTile extends StatelessWidget {
  const DateFieldTile({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final LocalDate? value;
  final ValueChanged<LocalDate?> onChanged;

  Future<void> _pick(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: (value ?? LocalDate.fromDateTime(DateTime.now()))
          .toDateTime(),
      firstDate: DateTime(1950),
      lastDate: DateTime(2100),
      helpText: label,
    );
    if (picked != null) onChanged(LocalDate.fromDateTime(picked));
  }

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    return ListTile(
      contentPadding: .zero,
      leading: const Icon(Icons.event_outlined),
      title: Text(label),
      subtitle: Text(value == null ? 'Not set' : formatShortDate(value)),
      trailing: Row(
        mainAxisSize: .min,
        children: [
          if (value != null)
            IconButton(
              tooltip: 'Clear $label',
              icon: const Icon(Icons.close),
              onPressed: () => onChanged(null),
            ),
          TextButton(
            onPressed: () => _pick(context),
            child: Text(value == null ? 'Set' : 'Change'),
          ),
        ],
      ),
    );
  }
}
