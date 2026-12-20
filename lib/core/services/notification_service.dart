import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// =====================================================================
/// التذكير قبل الميعاد
/// =====================================================================
/// اخترنا إشعارات محلية (على الموبايل نفسه) بدل Firebase Push:
///   ✅ مش محتاج إعداد Firebase ولا سيرفر
///   ✅ بيشتغل حتى لو النت فاصل وقت التذكير
/// التذكير بيتعمل مرتين: قبل الميعاد بيوم، وقبله بساعتين
class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    // kIsWeb: الإشعارات المحلية مش مدعومة في نسخة الويب (صفحة التجربة)، فبنتجاهلها هناك
    if (kIsWeb) return;
    tzdata.initializeTimeZones();
    // توقيت القاهرة افتراضي — لو هتنشره برا مصر استخدم package:flutter_timezone عشان تجيب توقيت الموبايل
    tz.setLocalLocation(tz.getLocation('Africa/Cairo'));

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );
    await _plugin.initialize(settings);

    // أندرويد 13+ لازم يطلب إذن الإشعارات من المستخدم
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'booking_reminders',
      'تذكير المواعيد',
      channelDescription: 'تذكير قبل ميعاد الحجز',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  /// رقم الإشعار لازم يكون int، فبنطلعه من رقم الحجز (uuid نص)
  /// hashCode & 0x7FFFFFFF = نخليه موجب وفي حدود 32 bit (أندرويد بيرفض الأرقام السالبة/الكبيرة)
  /// وبنضرب في 10 ونزود 1 أو 2 عشان يبقى لكل حجز رقمين مختلفين (تذكير يوم + تذكير ساعتين)
  int _id(String bookingId, int which) => ((bookingId.hashCode & 0x0FFFFFFF) * 10) + which;

  Future<void> scheduleBookingReminders({
    required String bookingId,
    required String placeName,
    required DateTime startsAt,
  }) async {
    if (kIsWeb) return;
    final reminders = <(int, Duration, String)>[
      (1, const Duration(days: 1), 'عندك ميعاد بكرة في $placeName'),
      (2, const Duration(hours: 2), 'ميعادك في $placeName كمان ساعتين ⏰'),
    ];
    for (final (which, before, title) in reminders) {
      final at = startsAt.subtract(before);
      // لو وقت التذكير عدّى خلاص (حجز قريب) مانعملوش
      if (at.isBefore(DateTime.now())) continue;
      await _plugin.zonedSchedule(
        _id(bookingId, which),
        title,
        'لو مش هتقدر تيجي، الغي من التطبيق عشان حد تاني ياخد الميعاد 🙏',
        tz.TZDateTime.from(at, tz.local),
        _details,
        // inexact = مش محتاج إذن "المنبه الدقيق" في أندرويد 14 — فرق دقيقة أو اتنين مش مشكلة
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }

  Future<void> cancelBookingReminders(String bookingId) async {
    if (kIsWeb) return;
    await _plugin.cancel(_id(bookingId, 1));
    await _plugin.cancel(_id(bookingId, 2));
  }
}
