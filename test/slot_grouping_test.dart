import 'package:flutter_test/flutter_test.dart';
import 'package:hagzy/data/models/booking.dart';
import 'package:hagzy/domain/slot_grouping.dart';

Slot _at(int day, int hour, [int minute = 0]) {
  final start = DateTime(2026, 12, day, hour, minute);
  return Slot(startsAt: start, endsAt: start.add(const Duration(minutes: 30)));
}

void main() {
  test('بيقسم المواعيد على فترات اليوم بالترتيب', () {
    final groups = groupSlotsByPeriod([
      _at(7, 18), // بالليل
      _at(7, 10), // الصبح
      _at(8, 1), // بعد نص الليل (اليوم اللي بعده)
      _at(7, 14), // الضهر
      _at(7, 9, 30), // الصبح
    ]);

    expect(groups.keys.toList(), [DayPeriod.morning, DayPeriod.afternoon, DayPeriod.evening, DayPeriod.lateNight]);
    // جوه الفترة المواعيد مترتبة بالوقت: 9:30 قبل 10:00
    expect(groups[DayPeriod.morning]!.first.startsAt.hour, 9);
  });

  test('الفترات الفاضية مابتظهرش', () {
    final groups = groupSlotsByPeriod([_at(7, 10)]);
    expect(groups.keys, [DayPeriod.morning]);
  });

  test('حدود الفترات', () {
    expect(periodOf(DateTime(2026, 1, 1, 4, 59)), DayPeriod.lateNight);
    expect(periodOf(DateTime(2026, 1, 1, 5)), DayPeriod.morning);
    expect(periodOf(DateTime(2026, 1, 1, 12)), DayPeriod.afternoon);
    expect(periodOf(DateTime(2026, 1, 1, 17)), DayPeriod.evening);
  });
}
