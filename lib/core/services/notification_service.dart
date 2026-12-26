import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../l10n/l10n.dart';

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

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      // تم تعديلها لـ false لانها كانت بتوقف فتح التطبيق على الايفون لحد ما المستخدم يرد على طلب الاذن
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );
    await _plugin.initialize(settings);
  }

  // هذا يقوم بـ طلب اذن الاشعارات بعد الحجز مش مع اول فتحه، عشان المستخدم يبقى فاهم الاذن ده لازمته ايه
  // النظام بيسال مره واحده بس، و بعدها بيرجع نفس الرد من غير ما يسال تانى
  Future<void> _askPermission() async {
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  // تم تعديلها من const الى داله عشان اسم القناه يتكتب بلغه المستخدم
  NotificationDetails _details(L10n l) => NotificationDetails(
    android: AndroidNotificationDetails(
      'booking_reminders',
      l.reminderChannel,
      channelDescription: l.reminderChannelHint,
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: const DarwinNotificationDetails(),
  );

  /// رقم الإشعار لازم يكون int، فبنطلعه من رقم الحجز (uuid نص)
  /// hashCode & 0x7FFFFFFF = نخليه موجب وفي حدود 32 bit (أندرويد بيرفض الأرقام السالبة/الكبيرة)
  /// وبنضرب في 10 ونزود 1 أو 2 عشان يبقى لكل حجز رقمين مختلفين (تذكير يوم + تذكير ساعتين)
  int _id(String bookingId, int which) => ((bookingId.hashCode & 0x0FFFFFFF) * 10) + which;

  Future<void> scheduleBookingReminders({
    required L10n l10n,
    required String bookingId,
    required String placeName,
    required DateTime startsAt,
  }) async {
    if (kIsWeb) return;
    await _askPermission();
    final reminders = <(int, Duration, String)>[
      (1, const Duration(days: 1), l10n.reminderDay(placeName)),
      (2, const Duration(hours: 2), l10n.reminderHours(placeName)),
    ];
    for (final (which, before, title) in reminders) {
      final at = startsAt.subtract(before);
      // لو وقت التذكير عدّى خلاص (حجز قريب) مانعملوش
      if (at.isBefore(DateTime.now())) continue;
      await _plugin.zonedSchedule(
        _id(bookingId, which),
        title,
        l10n.reminderBody,
        // UTC كفايه هنا لان التذكير لحظه واحده، فبيطلع فى وقته الصح مهما كان توقيت الموبايل
        tz.TZDateTime.from(at, tz.UTC),
        _details(l10n),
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
