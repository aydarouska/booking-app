import 'package:flutter/material.dart';

/// نوع المكان — كل نوع له اسم وأيقونة واسم المورد بتاعه (دكتور/كوافير/ملعب)
enum BusinessType {
  clinic('clinic', 'عيادات', Icons.local_hospital_outlined, 'الدكتور'),
  salon('salon', 'صالونات', Icons.content_cut, 'الكوافير'),
  court('court', 'ملاعب', Icons.sports_soccer, 'الملعب');

  const BusinessType(this.value, this.label, this.icon, this.resourceLabel);

  /// القيمة المتخزنة في قاعدة البيانات
  final String value;
  final String label;
  final IconData icon;
  final String resourceLabel;

  static BusinessType fromValue(String v) =>
      BusinessType.values.firstWhere((t) => t.value == v, orElse: () => BusinessType.clinic);
}

/// سياسة العربون (جزء من درع الغياب)
enum DepositPolicy {
  off('off', 'من غير عربون'),
  smart('smart', 'عربون ذكي حسب التزام العميل'),
  always('always', 'عربون ثابت على الكل');

  const DepositPolicy(this.value, this.label);
  final String value;
  final String label;

  static DepositPolicy fromValue(String v) =>
      DepositPolicy.values.firstWhere((p) => p.value == v, orElse: () => DepositPolicy.smart);
}

class Business {
  const Business({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.type,
    required this.city,
    required this.address,
    this.phone,
    this.imageUrl,
    required this.slotMinutes,
    required this.depositPolicy,
    required this.baseDeposit,
    this.depositInstructions,
    required this.ratingAvg,
    required this.ratingCount,
  });

  final String id;
  final String ownerId;
  final String name;
  final BusinessType type;
  final String city;
  final String address;
  final String? phone;
  final String? imageUrl;
  final int slotMinutes;
  final DepositPolicy depositPolicy;
  final double baseDeposit;
  final String? depositInstructions;
  final double ratingAvg;
  final int ratingCount;

  // Supabase بيرجع الأرقام أحياناً int وأحياناً double وأحياناً String (لعمود numeric)
  // فبنعدّيها على toDouble_ اللي بتتعامل مع الثلاث حالات
  factory Business.fromMap(Map<String, dynamic> m) => Business(
        id: m['id'] as String,
        ownerId: m['owner_id'] as String,
        name: m['name'] as String,
        type: BusinessType.fromValue(m['type'] as String),
        city: (m['city'] ?? '') as String,
        address: (m['address'] ?? '') as String,
        phone: m['phone'] as String?,
        imageUrl: m['image_url'] as String?,
        slotMinutes: (m['slot_minutes'] as num?)?.toInt() ?? 30,
        depositPolicy: DepositPolicy.fromValue((m['deposit_policy'] ?? 'smart') as String),
        baseDeposit: toDouble_(m['base_deposit']),
        depositInstructions: m['deposit_instructions'] as String?,
        ratingAvg: toDouble_(m['rating_avg']),
        ratingCount: (m['rating_count'] as num?)?.toInt() ?? 0,
      );
}

class Service {
  const Service({
    required this.id,
    required this.businessId,
    required this.name,
    required this.durationMinutes,
    required this.price,
  });

  final String id;
  final String businessId;
  final String name;
  final int durationMinutes;
  final double price;

  factory Service.fromMap(Map<String, dynamic> m) => Service(
        id: m['id'] as String,
        businessId: m['business_id'] as String,
        name: m['name'] as String,
        durationMinutes: (m['duration_minutes'] as num).toInt(),
        price: toDouble_(m['price']),
      );
}

/// المورد = الدكتور / الكوافير / الملعب
class Resource {
  const Resource({required this.id, required this.businessId, required this.name});

  final String id;
  final String businessId;
  final String name;

  factory Resource.fromMap(Map<String, dynamic> m) => Resource(
        id: m['id'] as String,
        businessId: m['business_id'] as String,
        name: m['name'] as String,
      );
}

/// تحويل آمن لأي رقم جاي من Supabase لـ double
// ignore: non_constant_identifier_names
double toDouble_(Object? v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? 0;
}
