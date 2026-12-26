import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/venue_time.dart';
import 'business.dart';

enum BookingStatus {
  pendingDeposit('pending_deposit', StatusColors.pending),
  confirmed('confirmed', StatusColors.confirmed),
  cancelled('cancelled', StatusColors.cancelled),
  completed('completed', StatusColors.completed),
  noShow('no_show', StatusColors.noShow);

  const BookingStatus(this.value, this.color);
  final String value;
  final Color color;

  /// الحجز لسه "شغال" (بيحجز الميعاد ومينفعش حد تاني ياخده)
  bool get isActive => this == pendingDeposit || this == confirmed;

  static BookingStatus fromValue(String v) =>
      BookingStatus.values.firstWhere((s) => s.value == v, orElse: () => BookingStatus.confirmed);
}

/// ميعاد متاح (جاي من دالة get_available_slots)
class Slot {
  const Slot({required this.startsAt, required this.endsAt});

  final DateTime startsAt;
  final DateTime endsAt;

  // السيرفر بيرجع الوقت UTC، و احنا بنعرضه بتوقيت المكان وده بيتم عن طريق ال parseVenueTime
  factory Slot.fromMap(Map<String, dynamic> m, {String? timezone}) => Slot(
        startsAt: parseVenueTime(m['starts_at'] as String, timezone),
        endsAt: parseVenueTime(m['ends_at'] as String, timezone),
      );
}

class Booking {
  const Booking({
    required this.id,
    required this.businessId,
    required this.startsAt,
    required this.endsAt,
    required this.status,
    required this.price,
    required this.depositAmount,
    required this.depositPaid,
    required this.source,
    this.notes,
    this.businessName,
    this.serviceName,
    this.resourceName,
    this.customerName,
    this.customerPhone,
    this.businessNameEn,
    this.serviceNameEn,
    this.resourceNameEn,
    this.customerNameEn,
    this.depositInstructionsEn,
    this.businessImageUrl,
    this.businessType = BusinessType.clinic,
    this.depositInstructions,
    this.hasReview = false,
    this.currency = Business.defaultCurrency,
  });

  final String id;
  final String businessId;
  final DateTime startsAt;
  final DateTime endsAt;
  final BookingStatus status;
  final double price;
  final double depositAmount;
  final bool depositPaid;
  final String source;
  final String? notes;
  final String? businessName;
  final String? serviceName;
  final String? resourceName;
  final String? customerName;
  final String? customerPhone;

  // الاسماء الانجليزى اختياريه، و L10n.pick هى اللى بتختار حسب لغه التطبيق
  final String? businessNameEn;
  final String? serviceNameEn;
  final String? resourceNameEn;
  final String? customerNameEn;
  final String? depositInstructionsEn;
  final String? businessImageUrl;
  final BusinessType businessType;
  final String? depositInstructions;
  final bool hasReview;
  final String currency;

  bool get isUpcoming => startsAt.isAfter(DateTime.now()) && status.isActive;

  /// الإلغاء متأخر لو فاضل أقل من 3 ساعات (نفس الحد اللي في SQL — بيقلل درجة الالتزام)
  bool get isLateCancellation => startsAt.difference(DateTime.now()) < const Duration(hours: 3);

  /// select اللي بيجيب الحجز ومعاه اسم المكان والخدمة والمورد والعميل والتقييم في طلب واحد
  /// (Supabase بيعمل join أوتوماتيك من خلال الـ foreign keys)
  ///
  /// ⚠️ profiles!bookings_customer_id_fkey: جدول bookings مربوط بـ profiles مرتين
  /// (customer_id و cancelled_by)، فلازم نقول لـ Supabase أنهي ربط نقصد وإلا هيرجع خطأ "ambiguous"
  /// وبنسميها profiles: قبلها عشان المفتاح في الـ Map يفضل اسمه profiles
  static const selectWithRelations = '*, '
      'businesses(name, name_en, type, image_url, deposit_instructions, deposit_instructions_en, '
      'currency, timezone), '
      'services(name, name_en), resources(name, name_en), '
      'profiles:profiles!bookings_customer_id_fkey(full_name, full_name_en, phone), reviews(id)';

  factory Booking.fromMap(Map<String, dynamic> m) {
    // reviews ممكن ترجع object أو list حسب Supabase شايف العلاقة one-to-one ولا لأ
    // فبنتعامل مع الحالتين
    final reviews = m['reviews'];
    final hasReview = reviews is List ? reviews.isNotEmpty : reviews != null;

    final business = m['businesses'] as Map<String, dynamic>?;
    final service = m['services'] as Map<String, dynamic>?;
    final resource = m['resources'] as Map<String, dynamic>?;
    final customer = m['profiles'] as Map<String, dynamic>?;
    final timezone = business?['timezone'] as String?;
    return Booking(
      id: m['id'] as String,
      businessId: m['business_id'] as String,
      startsAt: parseVenueTime(m['starts_at'] as String, timezone),
      endsAt: parseVenueTime(m['ends_at'] as String, timezone),
      status: BookingStatus.fromValue(m['status'] as String),
      price: toDouble_(m['price']),
      depositAmount: toDouble_(m['deposit_amount']),
      depositPaid: (m['deposit_paid'] ?? false) as bool,
      source: (m['source'] ?? 'app') as String,
      notes: m['notes'] as String?,
      businessName: business?['name'] as String?,
      depositInstructions: business?['deposit_instructions'] as String?,
      depositInstructionsEn: business?['deposit_instructions_en'] as String?,
      businessNameEn: business?['name_en'] as String?,
      businessImageUrl: business?['image_url'] as String?,
      businessType: BusinessType.fromValue((business?['type'] ?? 'clinic') as String),
      serviceName: service?['name'] as String?,
      serviceNameEn: service?['name_en'] as String?,
      resourceName: resource?['name'] as String?,
      resourceNameEn: resource?['name_en'] as String?,
      customerName: customer?['full_name'] as String?,
      customerNameEn: customer?['full_name_en'] as String?,
      customerPhone: customer?['phone'] as String?,
      hasReview: hasReview,
      currency: (business?['currency'] ?? Business.defaultCurrency) as String,
    );
  }
}
