import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/utils/formatters.dart';
import '../../core/utils/venue_time.dart';
import '../models/booking.dart';
import '../models/business.dart';
import '../models/misc_models.dart';

/// =====================================================================
/// طبقة البيانات: كل الكلام مع Supabase هنا بس
/// الشاشات مابتعرفش حاجة عن Supabase — بتتعامل مع الـ Repositories دي
/// ده بيخلي تغيير الباك إند بعدين (أو عمل Mock للتيست) سهل
/// =====================================================================

class AuthRepository {
  AuthRepository(this._db);
  final SupabaseClient _db;

  String? get currentUserId => _db.auth.currentUser?.id;

  Future<void> signIn(String email, String password) =>
      _db.auth.signInWithPassword(email: email.trim(), password: password);

  /// data: بيتحفظ في raw_user_meta_data، والتريجر handle_new_user بيعمل منه profile
  Future<void> signUp({
    required String email,
    required String password,
    required String fullName,
    required String phone,
    required bool isOwner,
  }) =>
      _db.auth.signUp(
        email: email.trim(),
        password: password,
        data: {'full_name': fullName, 'phone': phone, 'role': isOwner ? 'owner' : 'customer'},
      );

  Future<void> signOut() => _db.auth.signOut();

  Future<Profile?> myProfile() async {
    final id = currentUserId;
    if (id == null) return null;
    final row = await _db.from('profiles').select().eq('id', id).maybeSingle();
    return row == null ? null : Profile.fromMap(row);
  }
}

class BusinessRepository {
  BusinessRepository(this._db);
  final SupabaseClient _db;

  /// type = null يعني كل الأنواع
  /// الترتيب: الأعلى تقييماً الأول
  Future<List<Business>> list({BusinessType? type}) async {
    var query = _db.from('businesses').select('*, services(price, active)');
    if (type != null) query = query.eq('type', type.value);
    // لو التقييم متساوى بنرتب بالاقدم عشان الترتيب يفضل ثابت كل مره
    final rows = await query.order('rating_avg', ascending: false).order('created_at', ascending: true);
    return rows.map(Business.fromMap).toList();
  }

  Future<Business> get(String id) async =>
      Business.fromMap(await _db.from('businesses').select().eq('id', id).single());

  Future<List<Service>> services(String businessId) async {
    final rows = await _db
        .from('services')
        .select()
        .eq('business_id', businessId)
        .eq('active', true)
        .order('price', ascending: true);
    return rows.map(Service.fromMap).toList();
  }

  Future<List<Resource>> resources(String businessId) async {
    final rows = await _db
        .from('resources')
        .select()
        .eq('business_id', businessId)
        .eq('active', true)
        .order('created_at', ascending: true);
    return rows.map(Resource.fromMap).toList();
  }

  Future<List<Review>> reviews(String businessId) async {
    final rows = await _db
        .from('reviews')
        .select('*, profiles(full_name, full_name_en)')
        .eq('business_id', businessId)
        .order('created_at', ascending: false)
        .limit(30);
    return rows.map(Review.fromMap).toList();
  }

  Future<void> addReview({
    required String bookingId,
    required String businessId,
    required int rating,
    String? comment,
  }) =>
      _db.from('reviews').insert({
        'booking_id': bookingId,
        'business_id': businessId,
        'customer_id': _db.auth.currentUser!.id,
        'rating': rating,
        if (comment != null && comment.trim().isNotEmpty) 'comment': comment.trim(),
      });
}

class SlotTakenException implements Exception {
  @override
  String toString() => 'SLOT_TAKEN';
}

class BookingRepository {
  BookingRepository(this._db);
  final SupabaseClient _db;

  Future<List<Slot>> availableSlots({
    required String resourceId,
    required String serviceId,
    required DateTime date,
    String? timezone,
  }) async {
    final rows = await _db.rpc('get_available_slots', params: {
      'p_resource': resourceId,
      'p_service': serviceId,
      'p_date': Fmt.isoDate(date),
    }) as List;
    return rows.cast<Map<String, dynamic>>().map((m) => Slot.fromMap(m, timezone: timezone)).toList();
  }

  Future<DepositPreview> previewDeposit(String businessId, double price) async {
    final res = await _db.rpc('preview_deposit', params: {'p_business': businessId, 'p_price': price});
    return DepositPreview.fromMap((res as Map).cast<String, dynamic>());
  }

  /// الحجز نفسه — لو الميعاد اتاخد في نفس اللحظة السيرفر بيرجع SLOT_TAKEN
  Future<Map<String, dynamic>> book({
    required String resourceId,
    required String serviceId,
    required DateTime startsAt,
    String? notes,
  }) async {
    try {
      final res = await _db.rpc('book_slot', params: {
        'p_resource': resourceId,
        'p_service': serviceId,
        // toUtc().toIso8601String(): لازم نبعت نفس اللحظة بالظبط اللي السيرفر رجّعها
        // عشان المقارنة sl.starts_at = p_starts_at في SQL تنجح
        'p_starts_at': startsAt.toUtc().toIso8601String(),
        'p_notes': notes,
      });
      return (res as Map).cast<String, dynamic>();
    } on PostgrestException catch (e) {
      if (e.message.contains('SLOT_TAKEN')) throw SlotTakenException();
      rethrow;
    }
  }

  Future<List<Booking>> myBookings() async {
    final rows = await _db
        .from('bookings')
        .select(Booking.selectWithRelations)
        .eq('customer_id', _db.auth.currentUser!.id)
        .order('starts_at', ascending: false)
        .limit(100);
    return rows.map(Booking.fromMap).toList();
  }

  Future<void> cancel(String bookingId) => _db.rpc('cancel_booking', params: {'p_booking': bookingId});

  Future<void> joinWaitlist({
    required String businessId,
    required String serviceId,
    String? resourceId,
    required DateTime date,
  }) =>
      _db.from('waitlist').insert({
        'business_id': businessId,
        'service_id': serviceId,
        'resource_id': resourceId,
        'customer_id': _db.auth.currentUser!.id,
        'desired_date': Fmt.isoDate(date),
      });

  Future<Map<String, dynamic>> acceptWaitlistOffer(String waitlistId) async {
    final res = await _db.rpc('accept_waitlist_offer', params: {'p_waitlist': waitlistId});
    return (res as Map).cast<String, dynamic>();
  }
}

class NotificationRepository {
  NotificationRepository(this._db);
  final SupabaseClient _db;

  /// Stream = بيتحدث لايف أول ما إشعار جديد يتضاف (Supabase Realtime)
  Stream<List<AppNotification>> watchMine() {
    final uid = _db.auth.currentUser!.id;
    return _db
        .from('notifications')
        .stream(primaryKey: ['id'])
        .eq('user_id', uid)
        .order('created_at', ascending: false)
        .limit(50)
        .map((rows) => rows.map(AppNotification.fromMap).toList());
  }

  Future<void> markAllRead() => _db
      .from('notifications')
      .update({'read': true})
      .eq('user_id', _db.auth.currentUser!.id)
      .eq('read', false);
}

class OwnerRepository {
  OwnerRepository(this._db);
  final SupabaseClient _db;

  Future<List<Business>> myBusinesses() async {
    final rows = await _db
        .from('businesses')
        .select()
        .eq('owner_id', _db.auth.currentUser!.id)
        .order('created_at', ascending: true);
    return rows.map(Business.fromMap).toList();
  }

  /// إنشاء مكان جديد + تجهيزه بمورد ومواعيد عمل وخدمات افتراضية
  Future<String> createBusiness({
    required String name,
    required BusinessType type,
    required String city,
    required String address,
    required String phone,
    required int slotMinutes,
    required DepositPolicy depositPolicy,
    required double baseDeposit,
    String? depositInstructions,
  }) async {
    final row = await _db
        .from('businesses')
        .insert({
          'owner_id': _db.auth.currentUser!.id,
          'name': name,
          'type': type.value,
          'city': city,
          'address': address,
          'phone': phone,
          'slot_minutes': slotMinutes,
          'deposit_policy': depositPolicy.value,
          'base_deposit': baseDeposit,
          'deposit_instructions': depositInstructions,
        })
        .select('id')
        .single();
    final id = row['id'] as String;
    await _db.rpc('setup_default_business', params: {'p_business': id});
    return id;
  }

  Future<void> addService({
    required String businessId,
    required String name,
    required int durationMinutes,
    required double price,
  }) =>
      _db.from('services').insert({
        'business_id': businessId,
        'name': name,
        'duration_minutes': durationMinutes,
        'price': price,
      });

  /// حجوزات يوم معين — بنحسب بداية اليوم ونهايته بتوقيت المكان ونحولهم UTC
  Future<List<Booking>> bookingsForDay(String businessId, DateTime day, {String? timezone}) async {
    final start = venueDayStart(day, timezone);
    // اليوم اللى بعده من التاريخ نفسه مش 24 ساعه، عشان يوم تغيير التوقيت الصيفى بيبقى 23 او 25 ساعه
    final end = venueDayStart(DateTime(day.year, day.month, day.day + 1), timezone);
    final rows = await _db
        .from('bookings')
        .select(Booking.selectWithRelations)
        .eq('business_id', businessId)
        .gte('starts_at', start.toUtc().toIso8601String())
        .lt('starts_at', end.toUtc().toIso8601String())
        .order('starts_at', ascending: true);
    return rows.map(Booking.fromMap).toList();
  }

  Future<void> setStatus(String bookingId, BookingStatus status) =>
      _db.rpc('owner_set_status', params: {'p_booking': bookingId, 'p_status': status.value});

  Future<void> confirmDeposit(String bookingId) =>
      _db.rpc('confirm_deposit', params: {'p_booking': bookingId});

  Future<BusinessStats> stats(String businessId, DateTime from, DateTime to) async {
    final res = await _db.rpc('business_stats', params: {
      'p_business': businessId,
      'p_from': Fmt.isoDate(from),
      'p_to': Fmt.isoDate(to),
    });
    return BusinessStats.fromMap((res as Map).cast<String, dynamic>());
  }
}
