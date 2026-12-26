// هو ملف لـ تحويل المواعيد لـ توقيت المكان نفسه و هو خاص بـ المواعيد اللى جايه من السيرفر UTC
// يعنى مثلا ميعاد 10:00 فى مدريد يفضل 10:00 حتى لو العميل فاتح التطبيق من القاهره
import 'package:timezone/data/latest_10y.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

bool _ready = false;

// هى داله لـ معرفه بيانات التوقيت باسمه، و لو الاسم فاضى او غلط بترجع null
tz.Location? _location(String? zone) {
  if (!_ready) {
    tzdata.initializeTimeZones();
    _ready = true;
  }
  if (zone == null) return null;
  try {
    return tz.getLocation(zone);
  } on tz.LocationNotFoundException {
    return null;
  }
}

// TZDateTime نوع من DateTime، فالمقارنه و التحويل لـ UTC شغالين عادى و الساعه بتبقى بتوقيت المكان
DateTime venueTime(DateTime instant, String? zone) {
  final location = _location(zone);
  return location == null ? instant.toLocal() : tz.TZDateTime.from(instant, location);
}

// هى داله لـ قرايه وقت السيرفر و تحويله لـ توقيت المكان
DateTime parseVenueTime(String iso, String? zone) => venueTime(DateTime.parse(iso), zone);

// هى داله لـ معرفه لحظه بدايه اليوم بتوقيت المكان، و بنستخدمها عشان نجيب حجوزات يوم معين
DateTime venueDayStart(DateTime day, String? zone) {
  final location = _location(zone);
  return location == null
      ? DateTime(day.year, day.month, day.day)
      : tz.TZDateTime(location, day.year, day.month, day.day);
}
