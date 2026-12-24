import 'package:material_ui/material_ui.dart';

import '../../domain/models.dart';

/// One icon a category can use: a stable [key] saved in the database, a
/// [label] for the picker, and the words in a category name that choose it
/// automatically.
final class CategoryIconOption {
  const CategoryIconOption(this.key, this.icon, this.label, this.keywords);

  final String key;
  final IconData icon;
  final String label;
  final List<String> keywords;
}

/// Every icon a category can have, in the order they're tried when guessing
/// from a name: more specific words come first ("solar panels" before
/// "panels", "whole house" before "house").
///
/// This is a large word list rather than AI: it is instant, works offline,
/// costs nothing, and gives the same answer every time. When it doesn't
/// recognise a name, the person picks an icon instead.
const categoryIconOptions = <CategoryIconOption>[
  CategoryIconOption('solar', Icons.solar_power, 'Solar', [
    'solar', 'panel', 'panels', 'inverter', 'battery', 'batteries', //
  ]),
  CategoryIconOption('pool', Icons.pool, 'Pool', ['pool', 'pools', 'swimming']),
  CategoryIconOption('spa', Icons.hot_tub, 'Spa', [
    'spa', 'hottub', 'jacuzzi', 'sauna', //
  ]),
  CategoryIconOption('systems', Icons.heat_pump, 'Systems & appliances', [
    'systems',
    'system',
    'appliance',
    'appliances',
    'hotwater',
    'services',
    'utilities',
  ]),
  CategoryIconOption('renovation', Icons.construction, 'Renovation', [
    'renovation',
    'renovations',
    'renovate',
    'reno',
    'renos',
    'remodel',
    'remodelling',
    'remodeling',
    'construction',
    'build',
    'builds',
    'building',
    'extension',
    'extensions',
    'project',
    'projects',
    'upgrade',
    'upgrades',
    'improvement',
    'improvements',
    'diy',
  ]),
  CategoryIconOption('repairs', Icons.handyman, 'Repairs', [
    'repair',
    'repairs',
    'fix',
    'fixes',
    'fixing',
    'handyman',
    'maintenance',
    'odd',
    'tools',
  ]),
  CategoryIconOption('painting', Icons.format_paint, 'Painting', [
    'paint', 'painting', 'paintwork', 'decorating', 'decor', 'wallpaper', //
  ]),
  CategoryIconOption('carpentry', Icons.carpenter, 'Carpentry', [
    'carpentry',
    'carpenter',
    'timber',
    'wood',
    'woodwork',
    'joinery',
    'cabinets',
    'cabinetry',
  ]),
  CategoryIconOption('flooring', Icons.grid_on, 'Floors', [
    'floor',
    'floors',
    'flooring',
    'carpet',
    'carpets',
    'tile',
    'tiles',
    'tiling',
    'grout',
  ]),
  CategoryIconOption('bathroom', Icons.shower, 'Bathroom', [
    'bath',
    'bathroom',
    'bathrooms',
    'shower',
    'showers',
    'toilet',
    'toilets',
    'ensuite',
    'wc',
    'powder',
    'vanity',
  ]),
  CategoryIconOption('laundry', Icons.local_laundry_service, 'Laundry', [
    'laundry', 'washing', 'washer', 'dryer', //
  ]),
  CategoryIconOption('kitchen', Icons.kitchen, 'Kitchen', [
    'kitchen',
    'kitchens',
    'pantry',
    'fridge',
    'oven',
    'dishwasher',
    'cooking',
  ]),
  CategoryIconOption('dining', Icons.dining, 'Dining', ['dining', 'meals']),
  CategoryIconOption('bedroom', Icons.bed, 'Bedroom', [
    'bed', 'bedroom', 'bedrooms', 'nursery', 'guest', 'master', //
  ]),
  CategoryIconOption('living', Icons.weekend, 'Living', [
    'living', 'lounge', 'family', 'rumpus', 'theatre', 'theater', 'media', //
  ]),
  CategoryIconOption('office', Icons.desk, 'Office', [
    'office', 'study', 'desk', 'workspace', //
  ]),
  CategoryIconOption('tech', Icons.router, 'Tech', [
    'internet',
    'wifi',
    'network',
    'networking',
    'tech',
    'computer',
    'computers',
    'nbn',
    'modem',
    'tv',
    'cctv',
    'camera',
    'cameras',
  ]),
  CategoryIconOption('garage', Icons.garage, 'Garage', [
    'garage',
    'carport',
    'car',
    'cars',
    'driveway',
    'vehicle',
    'vehicles',
    'parking',
  ]),
  CategoryIconOption('shed', Icons.home_work, 'Shed', [
    'shed',
    'sheds',
    'storage',
    'workshop',
    'outbuilding',
    'studio',
    'granny',
  ]),
  CategoryIconOption('electrical', Icons.electric_bolt, 'Electrical', [
    'electric',
    'electrical',
    'electrics',
    'power',
    'wiring',
    'switchboard',
    'outlets',
    'sockets',
    'powerpoints',
  ]),
  CategoryIconOption('lighting', Icons.lightbulb, 'Lighting', [
    'light', 'lights', 'lighting', 'lamps', 'globes', //
  ]),
  CategoryIconOption('plumbing', Icons.plumbing, 'Plumbing', [
    'plumbing',
    'pipes',
    'pipe',
    'taps',
    'drain',
    'drains',
    'sewer',
    'septic',
  ]),
  CategoryIconOption('water', Icons.water_drop, 'Water', [
    'water',
    'tank',
    'tanks',
    'rainwater',
    'irrigation',
    'sprinkler',
    'sprinklers',
    'hws',
  ]),
  CategoryIconOption('climate', Icons.ac_unit, 'Heating & cooling', [
    'hvac',
    'air',
    'aircon',
    'airconditioning',
    'heating',
    'heater',
    'cooling',
    'ac',
    'fans',
    'ventilation',
    'climate',
  ]),
  CategoryIconOption('fireplace', Icons.fireplace, 'Fireplace', [
    'fireplace', 'chimney', 'woodfire', 'flue', //
  ]),
  CategoryIconOption('safety', Icons.local_fire_department, 'Safety', [
    'fire',
    'smoke',
    'alarm',
    'alarms',
    'detector',
    'detectors',
    'safety',
    'extinguisher',
  ]),
  CategoryIconOption('security', Icons.lock, 'Security', [
    'security', 'locks', 'lock', 'keys', 'doorbell', //
  ]),
  CategoryIconOption('roof', Icons.roofing, 'Roof', [
    'roof', 'roofs', 'roofing', 'gutter', 'gutters', 'downpipes', 'eaves', //
  ]),
  CategoryIconOption('deck', Icons.deck, 'Deck & patio', [
    'deck',
    'decks',
    'decking',
    'patio',
    'veranda',
    'verandah',
    'balcony',
    'pergola',
    'porch',
  ]),
  CategoryIconOption('fence', Icons.fence, 'Fences', [
    'fence', 'fences', 'fencing', 'gate', 'gates', 'retaining', //
  ]),
  CategoryIconOption('bbq', Icons.outdoor_grill, 'BBQ', [
    'bbq', 'barbecue', 'grill', //
  ]),
  CategoryIconOption('garden', Icons.local_florist, 'Garden', [
    'garden',
    'gardens',
    'gardening',
    'plants',
    'flowers',
    'beds',
    'landscaping',
    'veggie',
    'vegetable',
    'herbs',
  ]),
  CategoryIconOption('lawn', Icons.grass, 'Lawn', [
    'lawn',
    'lawns',
    'grass',
    'yard',
    'yards',
    'backyard',
    'frontyard',
    'turf',
    'mowing',
  ]),
  CategoryIconOption('trees', Icons.park, 'Trees', [
    'tree', 'trees', 'hedge', 'hedges', 'shrubs', //
  ]),
  CategoryIconOption('pests', Icons.pest_control, 'Pests', [
    'pest', 'pests', 'termite', 'termites', 'insects', 'rodents', //
  ]),
  CategoryIconOption('windows', Icons.window, 'Windows', [
    'window',
    'windows',
    'glass',
    'screens',
    'flyscreens',
    'blinds',
    'curtains',
  ]),
  CategoryIconOption('doors', Icons.door_sliding, 'Doors', [
    'door', 'doors', 'doorway', //
  ]),
  CategoryIconOption('stairs', Icons.stairs, 'Stairs', [
    'stairs', 'stair', 'staircase', 'steps', //
  ]),
  CategoryIconOption('structure', Icons.foundation, 'Structure', [
    'foundation',
    'foundations',
    'structure',
    'structural',
    'walls',
    'brickwork',
    'concrete',
    'stumps',
  ]),
  CategoryIconOption('waste', Icons.recycling, 'Bins & waste', [
    'bin', 'bins', 'rubbish', 'waste', 'recycling', 'compost', //
  ]),
  CategoryIconOption('pets', Icons.pets, 'Pets', [
    'pet', 'pets', 'dog', 'dogs', 'cat', 'cats', 'chickens', 'aquarium', //
  ]),
  CategoryIconOption('kids', Icons.toys, 'Kids', [
    'kids', 'children', 'child', 'playroom', 'toys', 'playground', //
  ]),
  CategoryIconOption('cleaning', Icons.cleaning_services, 'Cleaning', [
    'cleaning', 'clean', 'cleaner', //
  ]),
  CategoryIconOption('paperwork', Icons.receipt_long, 'Paperwork', [
    'paperwork',
    'documents',
    'warranty',
    'warranties',
    'insurance',
    'bills',
    'admin',
  ]),
  CategoryIconOption('exterior', Icons.house, 'Exterior', [
    'exterior',
    'exteriors',
    'outside',
    'outdoor',
    'outdoors',
    'external',
    'facade',
    'cladding',
  ]),
  CategoryIconOption('whole_house', Icons.home_repair_service, 'Whole house', [
    'whole',
    'general',
    'house',
    'home',
    'everything',
    'misc',
    'miscellaneous',
    'other',
  ]),
  CategoryIconOption('interior', Icons.chair, 'Interior', [
    'interior',
    'interiors',
    'inside',
    'indoor',
    'indoors',
    'internal',
    'rooms',
    'furniture',
  ]),
  CategoryIconOption('folder', Icons.folder_outlined, 'Folder', []),
];

final _byKey = {for (final o in categoryIconOptions) o.key: o};

/// The option saved under [key], or null for an unknown or missing key.
CategoryIconOption? categoryIconOptionFor(String? key) =>
    key == null ? null : _byKey[key];

/// Guesses an icon from words in a category name: "Bathroom" gets a shower,
/// "Garden" a flower, "Renovation" a hard hat and tools. Falls back to a
/// folder for names it doesn't know.
CategoryIconOption guessCategoryIcon(String name) {
  final words = name
      .toLowerCase()
      .split(RegExp(r'[^a-z]+'))
      .where((w) => w.isNotEmpty)
      .toList();
  for (final option in categoryIconOptions) {
    for (final word in words) {
      for (final keyword in option.keywords) {
        if (_matches(word, keyword)) return option;
      }
    }
  }
  return _byKey['folder']!;
}

/// "bathrooms" matches "bathroom" and "gardening" matches "garden". Short
/// keywords must match exactly, so "air" doesn't match "stairs" and "car"
/// doesn't match "carpet".
bool _matches(String word, String keyword) {
  if (word == keyword) return true;
  if (keyword.length <= 3) return false;
  if (word.startsWith(keyword)) return true;
  return keyword.length >= 6 && word.contains(keyword);
}

/// The icon guessed from a name, such as while it's being typed.
IconData iconForCategory(String name) => guessCategoryIcon(name).icon;

/// The icon to show for a category: the one picked for it, or else one
/// guessed from its name.
IconData iconFor(Category category) =>
    (categoryIconOptionFor(category.iconKey) ??
            guessCategoryIcon(category.name))
        .icon;

/// A category's icon in a tinted circle, for lists.
class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar(this.category, {super.key, this.radius = 20});

  final Category category;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: radius,
      backgroundColor: scheme.secondaryContainer,
      child: Icon(
        iconFor(category),
        size: radius,
        color: scheme.onSecondaryContainer,
      ),
    );
  }
}
