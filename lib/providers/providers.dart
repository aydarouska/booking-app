import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/models/booking.dart';
import '../data/models/business.dart';
import '../data/models/misc_models.dart';
import '../data/repositories/repositories.dart';

/// =====================================================================
/// كل الـ Providers في مكان واحد
/// Provider = بيدي نسخة واحدة من حاجة (زي Repository)
/// FutureProvider = بيجيب بيانات مرة ويحفظها (cache) لحد ما نعمل invalidate
/// StreamProvider = بيتحدث لايف
/// family = نفس الـ provider بس بباراميتر (زي رقم المكان)
/// autoDispose = يتمسح من الذاكرة لما الشاشة تتقفل
/// =====================================================================

final supabaseProvider = Provider<SupabaseClient>((ref) => Supabase.instance.client);

final authRepoProvider = Provider((ref) => AuthRepository(ref.watch(supabaseProvider)));
final businessRepoProvider = Provider((ref) => BusinessRepository(ref.watch(supabaseProvider)));
final bookingRepoProvider = Provider((ref) => BookingRepository(ref.watch(supabaseProvider)));
final notificationRepoProvider = Provider((ref) => NotificationRepository(ref.watch(supabaseProvider)));
final ownerRepoProvider = Provider((ref) => OwnerRepository(ref.watch(supabaseProvider)));

/// بيتغير مع كل تسجيل دخول/خروج — أي provider بيعمل watch عليه بيتحدث لوحده
final authStateProvider = StreamProvider<AuthState>(
  (ref) => ref.watch(supabaseProvider).auth.onAuthStateChange,
);

final myProfileProvider = FutureProvider<Profile?>((ref) {
  ref.watch(authStateProvider); // لو المستخدم اتغير نجيب البروفايل من جديد
  return ref.read(authRepoProvider).myProfile();
});

// ---------------- الأماكن ----------------
final businessesProvider = FutureProvider.autoDispose.family<List<Business>, BusinessType?>(
  (ref, type) => ref.read(businessRepoProvider).list(type: type),
);

final businessProvider = FutureProvider.autoDispose.family<Business, String>(
  (ref, id) => ref.read(businessRepoProvider).get(id),
);

final servicesProvider = FutureProvider.autoDispose.family<List<Service>, String>(
  (ref, businessId) => ref.read(businessRepoProvider).services(businessId),
);

final resourcesProvider = FutureProvider.autoDispose.family<List<Resource>, String>(
  (ref, businessId) => ref.read(businessRepoProvider).resources(businessId),
);

final reviewsProvider = FutureProvider.autoDispose.family<List<Review>, String>(
  (ref, businessId) => ref.read(businessRepoProvider).reviews(businessId),
);

// ---------------- الحجز ----------------
/// الباراميتر Record (resourceId, serviceId, date) — الـ Records في Dart بتتقارن بالقيمة
/// فلو نفس الباراميترز اتطلبت تاني بيرجع نفس النتيجة من الـ cache
typedef SlotQuery = ({String resourceId, String serviceId, DateTime date, String? timezone});

final slotsProvider = FutureProvider.autoDispose.family<List<Slot>, SlotQuery>(
  (ref, q) => ref.read(bookingRepoProvider).availableSlots(
        resourceId: q.resourceId,
        serviceId: q.serviceId,
        date: q.date,
        timezone: q.timezone,
      ),
);

final myBookingsProvider = FutureProvider.autoDispose<List<Booking>>(
  (ref) => ref.read(bookingRepoProvider).myBookings(),
);

final notificationsProvider = StreamProvider.autoDispose<List<AppNotification>>(
  (ref) => ref.read(notificationRepoProvider).watchMine(),
);

/// عدد الإشعارات اللي مااتقريتش (للنقطة الحمرا على الجرس)
final unreadCountProvider = Provider.autoDispose<int>((ref) {
  final list = ref.watch(notificationsProvider).valueOrNull ?? const [];
  return list.where((n) => !n.read).length;
});

// ---------------- صاحب المكان ----------------
final ownerBusinessesProvider = FutureProvider.autoDispose<List<Business>>(
  (ref) => ref.read(ownerRepoProvider).myBusinesses(),
);

typedef DayQuery = ({String businessId, DateTime day, String? timezone});

final ownerDayBookingsProvider = FutureProvider.autoDispose.family<List<Booking>, DayQuery>(
  (ref, q) => ref.read(ownerRepoProvider).bookingsForDay(q.businessId, q.day, timezone: q.timezone),
);

typedef StatsQuery = ({String businessId, int days});

final statsProvider = FutureProvider.autoDispose.family<BusinessStats, StatsQuery>((ref, q) {
  final today = DateTime.now();
  // آخر X يوم لحد النهارده + أسبوع قدام (عشان الحجوزات الجاية تبان في الرسم)
  return ref.read(ownerRepoProvider).stats(
        q.businessId,
        today.subtract(Duration(days: q.days - 1)),
        today.add(const Duration(days: 7)),
      );
});
