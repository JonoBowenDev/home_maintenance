import 'package:flutter_test/flutter_test.dart';
import 'package:home_maintenance/features/common/category_icons.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('picks an icon from words in the category name', () {
    expect(iconForCategory('Bathroom'), Icons.shower);
    expect(iconForCategory('Ensuite bathroom'), Icons.shower);
    expect(iconForCategory('Electrical'), Icons.electric_bolt);
    expect(iconForCategory('Exterior'), Icons.house);
    expect(iconForCategory('Garden'), Icons.local_florist);
    expect(iconForCategory('Garden beds'), Icons.local_florist);
    expect(iconForCategory('Kitchen'), Icons.kitchen);
    expect(iconForCategory('Laundry'), Icons.local_laundry_service);
    expect(iconForCategory('Garage & shed'), Icons.garage);
    expect(iconForCategory('Roof and gutters'), Icons.roofing);
    expect(iconForCategory('Whole house'), Icons.home_repair_service);
    expect(iconForCategory('Solar panels'), Icons.solar_power);
  });

  test('short keywords only match whole words', () {
    // "air" must not match inside "stairs", or "car" inside "carpet".
    expect(iconForCategory('Stairs'), Icons.stairs);
    expect(iconForCategory('Carpet'), Icons.folder_outlined);
  });

  test('falls back to a folder for names it does not know', () {
    expect(iconForCategory(''), Icons.folder_outlined);
    expect(iconForCategory('Miscellaneous'), Icons.folder_outlined);
  });
}
