import 'package:flutter_test/flutter_test.dart';
import 'package:hagzy/data/models/booking.dart';
import 'package:hagzy/data/models/business.dart';
import 'package:hagzy/data/models/misc_models.dart';

/// تيستات قراية البيانات اللي راجعة من Supabase (أشكال حقيقية من الـ API)
void main() {
  test('Booking بيقرا العلاقات والتقييم سواء list أو object', () {
    final base = {
      'id': 'b1',
      'business_id': 'x',
      'starts_at': '2026-12-07T14:00:00+00:00',
      'ends_at': '2026-12-07T15:00:00+00:00',
      'status': 'pending_deposit',
      'price': '400.00', // numeric بيرجع String أحياناً
      'deposit_amount': 100,
      'deposit_paid': false,
      'source': 'waitlist',
      'businesses': {'name': 'ملعب النجوم', 'deposit_instructions': 'InstaPay'},
      'services': {'name': 'ساعة ملعب'},
      'resources': {'name': 'ملعب 1'},
      'profiles': {'full_name': 'أحمد', 'phone': '01000000000'},
    };

    final withList = Booking.fromMap({...base, 'reviews': [{'id': 'r'}]});
    expect(withList.hasReview, isTrue);
    expect(withList.price, 400);
    expect(withList.status, BookingStatus.pendingDeposit);
    expect(withList.businessName, 'ملعب النجوم');

    final withNull = Booking.fromMap({...base, 'reviews': null});
    expect(withNull.hasReview, isFalse);
  });

  test('BusinessStats ونسبة الغياب', () {
    final s = BusinessStats.fromMap({
      'total': 10, 'completed': 6, 'no_show': 2, 'cancelled': 2,
      'revenue': 2400, 'saved_by_waitlist': 1, 'saved_revenue': 400,
      'daily': [{'day': '2026-12-01', 'count': 3}],
      'peak_hours': [{'hour': 20, 'count': 4}],
      'by_service': [{'name': 'كشف', 'count': 8}],
    });
    expect(s.noShowRate, 0.25); // 2 من 8 حصلوا فعلاً
    expect(s.daily.single.count, 3);
  });

  test('نسبة الغياب صفر لو مفيش حجوزات خلصت (من غير قسمة على صفر)', () {
    final s = BusinessStats.fromMap({'total': 0});
    expect(s.noShowRate, 0);
  });

  test('toDouble_ بتتعامل مع كل الأشكال', () {
    expect(toDouble_(null), 0);
    expect(toDouble_(5), 5.0);
    expect(toDouble_('12.5'), 12.5);
  });
}
