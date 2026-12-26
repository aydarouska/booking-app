import '../../core/utils/venue_time.dart';
import 'business.dart';

class Review {
  const Review({required this.rating, this.comment, required this.createdAt, this.customerName, this.customerNameEn});

  final int rating;
  final String? comment;
  final DateTime createdAt;
  final String? customerName;
  final String? customerNameEn;

  factory Review.fromMap(Map<String, dynamic> m) => Review(
        rating: (m['rating'] as num).toInt(),
        comment: m['comment'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String).toLocal(),
        customerName: (m['profiles'] as Map<String, dynamic>?)?['full_name'] as String?,
        customerNameEn: (m['profiles'] as Map<String, dynamic>?)?['full_name_en'] as String?,
      );
}

class Profile {
  const Profile({required this.id, required this.fullName, this.fullNameEn, this.phone, required this.isOwner});

  final String id;
  final String fullName;
  final String? fullNameEn;
  final String? phone;
  final bool isOwner;

  factory Profile.fromMap(Map<String, dynamic> m) => Profile(
        id: m['id'] as String,
        fullName: (m['full_name'] ?? '') as String,
        fullNameEn: m['full_name_en'] as String?,
        phone: m['phone'] as String?,
        isOwner: m['role'] == 'owner',
      );
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.payload,
    required this.read,
    required this.createdAt,
  });

  final String id;
  final String kind;
  final String title;
  final String body;
  final Map<String, dynamic> payload;
  final bool read;
  final DateTime createdAt;

  bool get isWaitlistOffer => kind == 'waitlist_offer';
  String? get waitlistId => payload['waitlist_id'] as String?;

  // ميعاد الحجز لو موجود فى ال payload، الاشعارات القديمه مفيهاش الحقل ده
  DateTime? get startsAt {
    final at = DateTime.tryParse('${payload['starts_at']}');
    return at == null ? null : venueTime(at, payload['timezone'] as String?);
  }

  factory AppNotification.fromMap(Map<String, dynamic> m) => AppNotification(
        id: m['id'] as String,
        kind: (m['kind'] ?? 'info') as String,
        title: m['title'] as String,
        body: (m['body'] ?? '') as String,
        payload: (m['payload'] as Map?)?.cast<String, dynamic>() ?? const {},
        read: (m['read'] ?? false) as bool,
        createdAt: DateTime.parse(m['created_at'] as String).toLocal(),
      );
}

/// نتيجة preview_deposit: درجة الالتزام + العربون المطلوب
class DepositPreview {
  const DepositPreview({required this.score, required this.deposit, this.instructions});

  final int score;
  final double deposit;
  final String? instructions;

  factory DepositPreview.fromMap(Map<String, dynamic> m) => DepositPreview(
        score: (m['score'] as num).toInt(),
        deposit: toDouble_(m['deposit']),
        instructions: m['instructions'] as String?,
      );
}

/// إحصائيات لوحة التحكم (جاية JSON واحد من business_stats)
class BusinessStats {
  const BusinessStats({
    required this.total,
    required this.completed,
    required this.noShow,
    required this.cancelled,
    required this.revenue,
    required this.savedByWaitlist,
    required this.savedRevenue,
    required this.daily,
    required this.peakHours,
    required this.byService,
  });

  final int total;
  final int completed;
  final int noShow;
  final int cancelled;
  final double revenue;
  final int savedByWaitlist;
  final double savedRevenue;
  final List<({DateTime day, int count})> daily;
  final List<({int hour, int count})> peakHours;
  final List<({String name, String? nameEn, int count})> byService;

  /// نسبة الغياب من الحجوزات اللي ميعادها جه فعلاً (completed + no_show)
  /// لو مفيش ولا واحدة، النسبة صفر بدل القسمة على صفر
  double get noShowRate {
    final happened = completed + noShow;
    return happened == 0 ? 0 : noShow / happened;
  }

  factory BusinessStats.fromMap(Map<String, dynamic> m) {
    int i(String k) => (m[k] as num?)?.toInt() ?? 0;
    List<Map<String, dynamic>> list(String k) =>
        ((m[k] as List?) ?? const []).cast<Map>().map((e) => e.cast<String, dynamic>()).toList();

    return BusinessStats(
      total: i('total'),
      completed: i('completed'),
      noShow: i('no_show'),
      cancelled: i('cancelled'),
      revenue: toDouble_(m['revenue']),
      savedByWaitlist: i('saved_by_waitlist'),
      savedRevenue: toDouble_(m['saved_revenue']),
      daily: list('daily')
          .map((e) => (day: DateTime.parse(e['day'] as String), count: (e['count'] as num).toInt()))
          .toList(),
      peakHours: list('peak_hours')
          .map((e) => (hour: (e['hour'] as num).toInt(), count: (e['count'] as num).toInt()))
          .toList(),
      byService: list('by_service')
          .map((e) => (name: e['name'] as String, nameEn: e['name_en'] as String?, count: (e['count'] as num).toInt()))
          .toList(),
    );
  }
}
