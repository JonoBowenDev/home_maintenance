import 'package:flutter_test/flutter_test.dart';
import 'package:home_maintenance/domain/local_date.dart';

void main() {
  group('LocalDate', () {
    test('parses and prints YYYY-MM-DD', () {
      final date = LocalDate.parse('2026-05-01');
      expect(date, LocalDate(2026, 5, 1));
      expect(date.toIso(), '2026-05-01');
    });

    test('rejects dates that do not exist', () {
      expect(() => LocalDate.parse('2026-02-30'), throwsFormatException);
      expect(() => LocalDate.parse('1 May 2026'), throwsFormatException);
    });

    test('adds days across months and years', () {
      expect(LocalDate(2026, 12, 30).addDays(3), LocalDate(2027, 1, 2));
      expect(LocalDate(2026, 3, 1).addDays(-1), LocalDate(2026, 2, 28));
    });

    test('adding a month clamps to the end of a shorter month', () {
      expect(LocalDate(2026, 1, 31).addMonths(1), LocalDate(2026, 2, 28));
      expect(LocalDate(2028, 1, 31).addMonths(1), LocalDate(2028, 2, 29));
      expect(LocalDate(2026, 3, 31).addMonths(1), LocalDate(2026, 4, 30));
      expect(LocalDate(2026, 11, 15).addMonths(3), LocalDate(2027, 2, 15));
    });

    test('adding a year to 29 February gives 28 February', () {
      expect(LocalDate(2028, 2, 29).addYears(1), LocalDate(2029, 2, 28));
    });

    test('counts days between dates, ignoring daylight saving', () {
      // Sydney's clocks change in early April and October.
      expect(LocalDate(2026, 4, 1).daysUntil(LocalDate(2026, 4, 10)), 9);
      expect(LocalDate(2026, 10, 10).daysUntil(LocalDate(2026, 10, 1)), -9);
    });

    test('compares by calendar date', () {
      final a = LocalDate(2026, 5, 1);
      final b = LocalDate(2026, 5, 2);
      expect(a < b, isTrue);
      expect(b > a, isTrue);
      expect(a == LocalDate(2026, 5, 1), isTrue);
      expect(a.hashCode, LocalDate(2026, 5, 1).hashCode);
    });
  });
}
