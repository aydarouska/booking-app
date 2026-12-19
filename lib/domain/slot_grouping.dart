import '../data/models/booking.dart';

/// فترات اليوم اللي بنقسم عليها المواعيد في شاشة الحجز (أسهل للعين من قايمة طويلة)
enum DayPeriod {
  morning('الصبح'),
  afternoon('الضهر'),
  evening('بالليل'),
  lateNight('بعد نص الليل');

  const DayPeriod(this.label);
  final String label;
}

DayPeriod periodOf(DateTime t) {
  final h = t.hour;
  // من 12 بالليل لـ 5 الفجر = "بعد نص الليل" (مهمة للملاعب اللي بتسهر)
  if (h < 5) return DayPeriod.lateNight;
  if (h < 12) return DayPeriod.morning;
  if (h < 17) return DayPeriod.afternoon;
  return DayPeriod.evening;
}

/// بيرجع Map مرتبة بترتيب الفترات، وكل فترة فيها مواعيدها مرتبة بالوقت
/// الفترات الفاضية مابتظهرش
Map<DayPeriod, List<Slot>> groupSlotsByPeriod(List<Slot> slots) {
  final sorted = [...slots]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  final result = <DayPeriod, List<Slot>>{};
  // نمشي على الفترات بالترتيب عشان ترتيب المفاتيح في الـ Map يفضل ثابت
  // (الصبح ← الضهر ← بالليل ← بعد نص الليل)
  for (final p in DayPeriod.values) {
    final inPeriod = sorted.where((s) => periodOf(s.startsAt) == p).toList();
    if (inPeriod.isNotEmpty) result[p] = inPeriod;
  }
  return result;
}
