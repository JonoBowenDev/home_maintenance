import 'due_rules.dart';
import 'local_date.dart';
import 'models.dart';

/// Where a starter job belongs. Matched to an existing category by its icon
/// key ("exterior"), or created with [name].
enum StarterPlace {
  systems('Systems & appliances', 'systems'),
  exterior('Exterior', 'exterior'),
  interior('Interior', 'interior'),
  garden('Garden', 'garden');

  const StarterPlace(this.name, this.iconKey);

  final String name;
  final String iconKey;
}

/// A common maintenance job with sensible timing, offered to new users so
/// the app is useful straight away. Timings suit a house in south-east
/// Queensland (storm season October to March).
final class StarterJob {
  const StarterJob(
    this.name,
    this.place, {
    this.interval,
    this.months,
    this.workType = WorkType.maintenance,
    this.notes = '',
  }) : assert((interval == null) != (months == null));

  final String name;
  final StarterPlace place;

  /// Repeats this often after each time it's done...
  final RepeatInterval? interval;

  /// ...or in these months each year.
  final List<int>? months;
  final WorkType workType;
  final String notes;

  /// The schedule for a job added on [today]. Repeating jobs are first due
  /// in a week, so a dozen added at once don't all land on today.
  Schedule scheduleFrom(LocalDate today) {
    final months = this.months;
    if (months != null) {
      return SeasonalSchedule(
        months: months,
        nextDue: firstSeasonDue(months, today),
      );
    }
    return RepeatingSchedule(interval: interval!, nextDue: today.addDays(7));
  }

  String get timing =>
      months != null ? 'Every ${describeMonths(months!)}' : interval.toString();
}

const _month = RepeatUnit.month;
const _year = RepeatUnit.year;

const starterJobs = <StarterJob>[
  // Systems and appliances.
  StarterJob(
    'Test smoke alarms',
    StarterPlace.systems,
    interval: RepeatInterval(1, _month),
    notes:
        'Press the test button on each alarm. Replace any alarm more than 10 '
        'years old. Queensland requires interconnected photoelectric alarms.',
  ),
  StarterJob(
    'Replace smoke alarm batteries',
    StarterPlace.systems,
    interval: RepeatInterval(1, _year),
    notes: 'Skip alarms with a sealed 10-year battery.',
  ),
  StarterJob(
    'Test safety switches',
    StarterPlace.systems,
    interval: RepeatInterval(3, _month),
    notes: 'Press the Test button on each safety switch in the switchboard.',
  ),
  StarterJob(
    'Clean air conditioner filters',
    StarterPlace.systems,
    interval: RepeatInterval(3, _month),
  ),
  StarterJob(
    'Service air conditioner',
    StarterPlace.systems,
    months: [9],
    notes: 'Before summer: gas check, coil clean and drain line.',
  ),
  StarterJob(
    'Lift hot water relief valve lever',
    StarterPlace.systems,
    interval: RepeatInterval(6, _month),
    notes: 'Water should flow freely and stop when released.',
  ),
  StarterJob(
    'Check hot water system anode',
    StarterPlace.systems,
    interval: RepeatInterval(3, _year),
    notes: 'A worn anode lets the tank rust out. Usually a plumber job.',
  ),
  StarterJob(
    'Clean dishwasher filter',
    StarterPlace.systems,
    interval: RepeatInterval(1, _month),
  ),
  StarterJob(
    'Clean range hood filter',
    StarterPlace.systems,
    interval: RepeatInterval(3, _month),
    notes: 'Grease build-up is a fire risk.',
  ),
  StarterJob(
    'Clean dryer vent duct',
    StarterPlace.systems,
    interval: RepeatInterval(1, _year),
    notes: 'Lint in the duct is a fire risk.',
  ),
  StarterJob(
    'Check fire extinguisher and blanket',
    StarterPlace.systems,
    interval: RepeatInterval(6, _month),
    notes: 'Gauge in the green, pin and seal in place.',
  ),

  // Exterior.
  StarterJob(
    'Clean gutters and downpipes',
    StarterPlace.exterior,
    months: [4, 10],
    notes: 'Before storm season, and again after it.',
  ),
  StarterJob(
    'Termite inspection',
    StarterPlace.exterior,
    interval: RepeatInterval(1, _year),
    notes:
        'By a licensed inspector. Yearly is the usual advice in Queensland; '
        'keep the report with the completion.',
  ),
  StarterJob(
    'Check roof for loose or broken tiles',
    StarterPlace.exterior,
    months: [9],
    notes: 'Before storm season. Use binoculars from the ground if unsure.',
  ),
  StarterJob(
    'Clear stormwater drains and grates',
    StarterPlace.exterior,
    months: [10],
  ),
  StarterJob(
    'Oil or seal timber deck',
    StarterPlace.exterior,
    months: [4],
    notes: 'Protects the timber from sun and rot.',
  ),
  StarterJob(
    'Check window and door seals',
    StarterPlace.exterior,
    interval: RepeatInterval(1, _year),
  ),
  StarterJob(
    'Pest control treatment',
    StarterPlace.exterior,
    interval: RepeatInterval(1, _year),
  ),
  StarterJob(
    'Check pool fence and gate latch',
    StarterPlace.exterior,
    interval: RepeatInterval(3, _month),
    notes: 'The gate must self-close and latch. Required by law.',
  ),

  // Interior.
  StarterJob(
    'Check silicone in showers and baths',
    StarterPlace.interior,
    interval: RepeatInterval(6, _month),
    notes: 'Gaps let water into the walls and floor.',
  ),
  StarterJob(
    'Check under sinks for leaks',
    StarterPlace.interior,
    interval: RepeatInterval(3, _month),
  ),
  StarterJob(
    'Clean bathroom exhaust fans',
    StarterPlace.interior,
    interval: RepeatInterval(6, _month),
    notes: 'A clogged fan lets mould grow.',
  ),

  // Garden.
  StarterJob(
    'Prune trees back from roof and power lines',
    StarterPlace.garden,
    months: [7],
    notes: 'In winter, before storm season.',
  ),
  StarterJob('Check irrigation system', StarterPlace.garden, months: [9]),
  StarterJob('Service lawn mower', StarterPlace.garden, months: [8]),
];
