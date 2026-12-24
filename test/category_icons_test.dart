import 'package:flutter_test/flutter_test.dart';
import 'package:home_maintenance/domain/models.dart';
import 'package:home_maintenance/features/common/category_icons.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('picks an icon from words in the category name', () {
    expect(iconForCategory('Bathroom'), Icons.shower);
    expect(iconForCategory('Ensuite bathroom'), Icons.shower);
    expect(iconForCategory('Electrical'), Icons.electric_bolt);
    expect(iconForCategory('Exterior'), Icons.house);
    expect(iconForCategory('Interior'), Icons.chair);
    expect(iconForCategory('Garden'), Icons.local_florist);
    expect(iconForCategory('Garden beds'), Icons.local_florist);
    expect(iconForCategory('Renovation'), Icons.construction);
    expect(iconForCategory('Renovations'), Icons.construction);
    expect(iconForCategory('Kitchen'), Icons.kitchen);
    expect(iconForCategory('Laundry'), Icons.local_laundry_service);
    expect(iconForCategory('Garage & shed'), Icons.garage);
    expect(iconForCategory('Roof and gutters'), Icons.roofing);
    expect(iconForCategory('Whole house'), Icons.home_repair_service);
    expect(iconForCategory('Systems & appliances'), Icons.heat_pump);
    expect(iconForCategory('Solar panels'), Icons.solar_power);
    expect(iconForCategory('Pool'), Icons.pool);
    expect(iconForCategory('Air conditioning'), Icons.ac_unit);
    expect(iconForCategory('Smoke alarms'), Icons.local_fire_department);
  });

  test('short keywords only match whole words', () {
    // "air" must not match inside "stairs", or "car" inside "carpet".
    expect(iconForCategory('Stairs'), Icons.stairs);
    expect(iconForCategory('Carpet'), Icons.grid_on);
  });

  test('falls back to a folder for names it does not know', () {
    expect(iconForCategory(''), Icons.folder_outlined);
    expect(iconForCategory('Zzz'), Icons.folder_outlined);
  });

  test('an icon picked for a category wins over the guess', () {
    const picked = Category(id: 'a', name: 'Bathroom', iconKey: 'pool');
    const unknownKey = Category(id: 'b', name: 'Bathroom', iconKey: 'gone');
    const automatic = Category(id: 'c', name: 'Bathroom');
    expect(iconFor(picked), Icons.pool);
    expect(iconFor(unknownKey), Icons.shower);
    expect(iconFor(automatic), Icons.shower);
  });

  test('every icon key is unique and fits the database check', () {
    final keys = categoryIconOptions.map((o) => o.key).toList();
    expect(keys.toSet().length, keys.length);
    for (final key in keys) {
      expect(RegExp(r'^[a-z_]{1,40}$').hasMatch(key), isTrue, reason: key);
    }
  });
}
