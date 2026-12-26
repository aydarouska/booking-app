import 'package:flutter/material.dart';

/// نوع المكان — كل نوع له أيقونة، والأسماء باللغتين في core/l10n
enum BusinessType {
  clinic('clinic', Icons.medical_services_outlined),
  salon('salon', Icons.content_cut),
  court('court', Icons.sports_soccer),
  spa('spa', Icons.spa_outlined),
  gym('gym', Icons.fitness_center);

  const BusinessType(this.value, this.icon);

  /// القيمة المتخزنة في قاعدة البيانات
  final String value;
  final IconData icon;

  static BusinessType fromValue(String v) =>
      BusinessType.values.firstWhere((t) => t.value == v, orElse: () => BusinessType.clinic);
}

/// سياسة العربون (جزء من درع الغياب)
enum DepositPolicy {
  off('off'),
  smart('smart'),
  always('always');

  const DepositPolicy(this.value);
  final String value;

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
    this.nameEn,
    this.cityEn,
    this.addressEn,
    this.depositInstructionsEn,
    this.minPrice,
    this.currency = defaultCurrency,
    this.timezone,
  });

  // نفس القيمه الافتراضيه لـ عمود currency فى قاعده البيانات
  static const defaultCurrency = 'EUR';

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

  // الترجمه الانجليزى اختياريه، و L10n.pick هى اللى بتختار حسب لغه التطبيق
  final String? nameEn;
  final String? cityEn;
  final String? addressEn;
  final String? depositInstructionsEn;

  // اقل سعر خدمه فى المكان، بيظهر على كارت المكان "from €25"
  final double? minPrice;

  final String currency; // كود العمله، يعنى مثلا EUR
  final String? timezone; // توقيت المكان، يعنى مثلا Europe/Madrid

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
        nameEn: m['name_en'] as String?,
        cityEn: m['city_en'] as String?,
        addressEn: m['address_en'] as String?,
        depositInstructionsEn: m['deposit_instructions_en'] as String?,
        minPrice: _minPrice(m['services']),
        currency: (m['currency'] ?? defaultCurrency) as String,
        timezone: m['timezone'] as String?,
      );
}

// هى داله لـ معرفه اقل سعر من الخدمات الشغاله، و لو الطلب مافيهوش خدمات بترجع null
double? _minPrice(Object? services) {
  if (services is! List) return null;
  final prices = [
    for (final s in services.cast<Map>())
      if (s['active'] != false) toDouble_(s['price']),
  ];
  return prices.isEmpty ? null : prices.reduce((a, b) => a < b ? a : b);
}

class Service {
  const Service({
    required this.id,
    required this.businessId,
    required this.name,
    required this.durationMinutes,
    required this.price,
    this.nameEn,
  });

  final String id;
  final String businessId;
  final String name;
  final int durationMinutes;
  final double price;
  final String? nameEn;

  factory Service.fromMap(Map<String, dynamic> m) => Service(
        id: m['id'] as String,
        businessId: m['business_id'] as String,
        name: m['name'] as String,
        durationMinutes: (m['duration_minutes'] as num).toInt(),
        price: toDouble_(m['price']),
        nameEn: m['name_en'] as String?,
      );
}

/// المورد = الدكتور / الكوافير / الملعب
class Resource {
  const Resource({required this.id, required this.businessId, required this.name, this.nameEn});

  final String id;
  final String businessId;
  final String name;
  final String? nameEn;

  factory Resource.fromMap(Map<String, dynamic> m) => Resource(
        id: m['id'] as String,
        businessId: m['business_id'] as String,
        name: m['name'] as String,
        nameEn: m['name_en'] as String?,
      );
}

/// تحويل آمن لأي رقم جاي من Supabase لـ double
// ignore: non_constant_identifier_names
double toDouble_(Object? v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? 0;
}
