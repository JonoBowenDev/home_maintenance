import 'package:material_ui/material_ui.dart';

import '../../domain/local_date.dart';

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const _weekdayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

/// A small two-week calendar: today is filled in, days with jobs due get a
/// dot (red when overdue), and tapping a day picks it. The arrows move a
/// fortnight at a time.
///
/// This is a glance at the next fortnight, not a full calendar view; the
/// list below stays the main way to see what's due.
class CalendarStrip extends StatefulWidget {
  const CalendarStrip({
    super.key,
    required this.today,
    required this.dueCounts,
    required this.selected,
    required this.onSelected,
  });

  final LocalDate today;

  /// How many active jobs are due on each date.
  final Map<LocalDate, int> dueCounts;

  final LocalDate? selected;

  /// Called with the tapped day, or null when the picked day is tapped again.
  final ValueChanged<LocalDate?> onSelected;

  @override
  State<CalendarStrip> createState() => _CalendarStripState();
}

class _CalendarStripState extends State<CalendarStrip> {
  /// How many fortnights away from the current one are shown.
  int _page = 0;

  LocalDate get _thisMonday =>
      widget.today.addDays(1 - widget.today.toDateTime().weekday);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final start = _thisMonday.addDays(14 * _page);
    final end = start.addDays(13);
    final title = start.month == end.month
        ? '${_months[start.month - 1]} ${start.year}'
        : start.year == end.year
        ? '${_months[start.month - 1]} – ${_months[end.month - 1]} ${end.year}'
        : '${_months[start.month - 1]} ${start.year} – '
              '${_months[end.month - 1]} ${end.year}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Previous two weeks',
                icon: const Icon(Icons.chevron_left),
                onPressed: () => setState(() => _page--),
              ),
              Expanded(
                child: Text(
                  title,
                  textAlign: .center,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              IconButton(
                tooltip: 'Next two weeks',
                icon: const Icon(Icons.chevron_right),
                onPressed: () => setState(() => _page++),
              ),
              // Back to this fortnight, when looking at another one.
              if (_page != 0)
                TextButton(
                  onPressed: () => setState(() => _page = 0),
                  child: const Text('Today'),
                ),
            ],
          ),
          Row(
            children: [
              for (final letter in _weekdayLetters)
                Expanded(
                  child: Text(
                    letter,
                    textAlign: .center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
          for (var week = 0; week < 2; week++)
            Row(
              children: [
                for (var d = 0; d < 7; d++)
                  Expanded(child: _day(context, start.addDays(week * 7 + d))),
              ],
            ),
        ],
      ),
    );
  }

  Widget _day(BuildContext context, LocalDate date) {
    final scheme = Theme.of(context).colorScheme;
    final isToday = date == widget.today;
    final isSelected = date == widget.selected;
    final count = widget.dueCounts[date] ?? 0;
    final overdue = count > 0 && date < widget.today;

    final label = StringBuffer('${date.day} ${_months[date.month - 1]}');
    if (isToday) label.write(', today');
    if (count > 0) label.write(', $count ${count == 1 ? 'job' : 'jobs'} due');

    return Semantics(
      button: true,
      selected: isSelected,
      label: label.toString(),
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => widget.onSelected(isSelected ? null : date),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: .center,
                decoration: BoxDecoration(
                  shape: .circle,
                  color: isToday
                      ? scheme.primary
                      : isSelected
                      ? scheme.secondaryContainer
                      : null,
                  border: isSelected
                      ? Border.all(color: scheme.primary, width: 2)
                      : null,
                ),
                child: Text(
                  '${date.day}',
                  style: TextStyle(
                    color: isToday
                        ? scheme.onPrimary
                        : date < widget.today
                        ? scheme.onSurfaceVariant
                        : null,
                    fontWeight: isToday || isSelected ? .bold : null,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              SizedBox(
                height: 6,
                child: count == 0
                    ? null
                    : Row(
                        mainAxisAlignment: .center,
                        children: [
                          for (var i = 0; i < (count > 3 ? 3 : count); i++)
                            Container(
                              width: 5,
                              height: 5,
                              margin: const EdgeInsets.symmetric(horizontal: 1),
                              decoration: BoxDecoration(
                                shape: .circle,
                                color: overdue ? scheme.error : scheme.primary,
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
