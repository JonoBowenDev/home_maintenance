import 'package:material_ui/material_ui.dart';

/// Picks an icon for a category from words in its name: "Bathroom" gets a
/// shower, "Garden" a flower, "Electrical" a lightning bolt.
///
/// This is a small keyword matcher rather than an AI image generator. It
/// runs instantly, offline and for free, and gives the same result every
/// time. The first rule with a matching word wins, so more specific words
/// come first.
IconData iconForCategory(String name) {
  final words = name
      .toLowerCase()
      .split(RegExp(r'[^a-z]+'))
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty) return Icons.folder_outlined;
  for (final (keywords, icon) in _rules) {
    for (final word in words) {
      for (final keyword in keywords) {
        // "bathrooms" matches "bathroom"; short words must match exactly so
        // "air" doesn't match "stairs".
        final matches = keyword.length <= 3
            ? word == keyword
            : word == keyword ||
                  word.startsWith(keyword) ||
                  (keyword.length >= 5 && word.contains(keyword));
        if (matches) return icon;
      }
    }
  }
  return Icons.folder_outlined;
}

const List<(List<String>, IconData)> _rules = [
  (['solar', 'panel', 'panels'], Icons.solar_power),
  (['pool', 'spa'], Icons.pool),
  (['bath', 'bathroom', 'shower', 'toilet', 'ensuite', 'wc'], Icons.shower),
  (['laundry'], Icons.local_laundry_service),
  (['kitchen', 'pantry', 'appliance', 'appliances'], Icons.kitchen),
  (['dining'], Icons.dining),
  (['bed', 'bedroom', 'bedrooms', 'nursery'], Icons.bed),
  (['living', 'lounge', 'family', 'rumpus'], Icons.weekend),
  (['office', 'study'], Icons.desk),
  (['garage', 'carport', 'car', 'driveway'], Icons.garage),
  (['shed', 'storage', 'workshop'], Icons.home_work),
  (
    ['electric', 'electrical', 'power', 'wiring', 'lights'],
    Icons.electric_bolt,
  ),
  (['plumbing', 'pipes', 'water', 'tank', 'tanks', 'drains'], Icons.plumbing),
  (['hvac', 'air', 'aircon', 'heating', 'cooling', 'ac'], Icons.ac_unit),
  (['fire', 'smoke', 'alarm', 'alarms', 'safety', 'security'], Icons.security),
  (['roof', 'gutter', 'gutters'], Icons.roofing),
  (['deck', 'patio', 'veranda', 'verandah', 'balcony'], Icons.deck),
  (['fence', 'fences', 'gate', 'gates'], Icons.fence),
  (['bbq', 'barbecue', 'grill'], Icons.outdoor_grill),
  (['garden', 'gardens', 'plants', 'flowers', 'beds'], Icons.local_florist),
  (['lawn', 'grass', 'yard', 'backyard', 'frontyard'], Icons.grass),
  (['tree', 'trees'], Icons.park),
  (['pest', 'pests', 'termite', 'termites'], Icons.pest_control),
  (['window', 'windows', 'glass'], Icons.window),
  (['stairs', 'stair', 'steps'], Icons.stairs),
  (['foundation', 'structure', 'structural'], Icons.foundation),
  (['internet', 'wifi', 'network', 'tech'], Icons.wifi),
  (['pet', 'pets', 'dog', 'cat'], Icons.pets),
  (['exterior', 'outside', 'outdoor', 'outdoors', 'external'], Icons.house),
  (
    [
      'interior',
      'inside',
      'indoor',
      'indoors',
      'whole',
      'house',
      'home',
      'general',
      'systems',
    ],
    Icons.home_repair_service,
  ),
];

/// A category's icon in a tinted circle, for lists.
class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar(this.name, {super.key, this.radius = 20});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: radius,
      backgroundColor: scheme.secondaryContainer,
      child: Icon(
        iconForCategory(name),
        size: radius,
        color: scheme.onSecondaryContainer,
      ),
    );
  }
}
