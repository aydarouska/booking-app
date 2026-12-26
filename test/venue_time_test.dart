// هو ملف لـ اختبار ان المواعيد بتتعرض بتوقيت المكان مش بتوقيت الموبايل
import 'package:flutter_test/flutter_test.dart';
import 'package:hagzy/core/utils/venue_time.dart';
import 'package:hagzy/data/models/booking.dart';

void main() {
  test('الميعاد بيتعرض بتوقيت المكان فى الشتا و الصيف', () {
    expect(parseVenueTime('2026-12-28T08:00:00Z', 'Europe/Madrid').hour, 9); // الشتا UTC+1
    expect(parseVenueTime('2026-07-01T08:00:00Z', 'Europe/Madrid').hour, 10); // الصيف UTC+2
  });

  test('اللحظه نفسها مابتتغيرش لما تتبعت لـ السيرفر', () {
    final slot = Slot.fromMap(
      {'starts_at': '2026-12-28T08:00:00+00:00', 'ends_at': '2026-12-28T08:30:00+00:00'},
      timezone: 'Europe/Madrid',
    );
    expect(slot.startsAt.toUtc().toIso8601String(), '2026-12-28T08:00:00.000Z');
  });

  test('بدايه اليوم بتوقيت المكان', () {
    expect(venueDayStart(DateTime(2026, 12, 28), 'Europe/Madrid').toUtc(), DateTime.utc(2026, 12, 27, 23));
  });

  test('لو التوقيت فاضى او غلط بنستخدم توقيت الموبايل', () {
    final at = DateTime.utc(2026, 12, 28, 8);
    expect(venueTime(at, null), at.toLocal());
    expect(venueTime(at, 'Wrong/Zone'), at.toLocal());
  });
}
