import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'business.dart';

enum BookingStatus {
  pendingDeposit('pending_deposit', 'مستني العربون', StatusColors.pending),
  confirmed('confirmed', 'مؤكد', StatusColors.confirmed),
  cancelled('cancelled', 'ملغي', StatusColors.cancelled),
  completed('completed', 'تم', StatusColors.completed),
  noShow('no_show', 'ماجاش', StatusColors.noShow);

  const BookingStatus(this.value, this.label, this.color);
  final String value;
  final String label;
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

  // toLocal(): السيرفر بيرجع الوقت UTC، وإحنا عايزين نعرضه بتوقيت الموبايل
  factory Slot.fromMap(Map<String, dynamic> m) => Slot(
        startsAt: DateTime.parse(m['starts_at'] as String).toLocal(),
        endsAt: DateTime.parse(m['ends_at'] as String).toLocal(),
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
    this.depositInstructions,
    this.hasReview = false,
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
  final String? depositInstructions;
  final bool hasReview;

  bool get isUpcoming => startsAt.isAfter(DateTime.now()) && status.isActive;

  /// الإلغاء متأخر لو فاضل أقل من 3 ساعات (نفس الحد اللي في SQL — بيقلل درجة الالتزام)
  bool get isLateCancellation => startsAt.difference(DateTime.now()) < const Duration(hours: 3);

  /// select اللي بيجيب الحجز ومعاه اسم المكان والخدمة والمورد والعميل والتقييم في طلب واحد
  /// (Supabase بيعمل join أوتوماتيك من خلال الـ foreign keys)
  ///
  /// ⚠️ profiles!bookings_customer_id_fkey: جدول bookings مربوط بـ profiles مرتين
  /// (customer_id و cancelled_by)، فلازم نقول لـ Supabase أنهي ربط نقصد وإلا هيرجع خطأ "ambiguous"
  /// وبنسميها profiles: قبلها عشان المفتاح في الـ Map يفضل اسمه profiles
  static const selectWithRelations = '*, businesses(name, deposit_instructions), services(name), '
      'resources(name), profiles:profiles!bookings_customer_id_fkey(full_name, phone), reviews(id)';

  factory Booking.fromMap(Map<String, dynamic> m) {
    // reviews ممكن ترجع object أو list حسب Supabase شايف العلاقة one-to-one ولا لأ
    // فبنتعامل مع الحالتين
    final reviews = m['reviews'];
    final hasReview = reviews is List ? reviews.isNotEmpty : reviews != null;

    final business = m['businesses'] as Map<String, dynamic>?;
    return Booking(
      id: m['id'] as String,
      businessId: m['business_id'] as String,
      startsAt: DateTime.parse(m['starts_at'] as String).toLocal(),
      endsAt: DateTime.parse(m['ends_at'] as String).toLocal(),
      status: BookingStatus.fromValue(m['status'] as String),
      price: toDouble_(m['price']),
      depositAmount: toDouble_(m['deposit_amount']),
      depositPaid: (m['deposit_paid'] ?? false) as bool,
      source: (m['source'] ?? 'app') as String,
      notes: m['notes'] as String?,
      businessName: business?['name'] as String?,
      depositInstructions: business?['deposit_instructions'] as String?,
      serviceName: (m['services'] as Map<String, dynamic>?)?['name'] as String?,
      resourceName: (m['resources'] as Map<String, dynamic>?)?['name'] as String?,
      customerName: (m['profiles'] as Map<String, dynamic>?)?['full_name'] as String?,
      customerPhone: (m['profiles'] as Map<String, dynamic>?)?['phone'] as String?,
      hasReview: hasReview,
    );
  }
}
