import 'package:flutter_test/flutter_test.dart';
import 'package:hagzy/domain/reliability.dart';

/// تيستات معادلة "درع الغياب" — لازم تفضل مطابقة لدوال SQL
/// (customer_reliability و deposit_for في supabase/migrations/0002_functions.sql)
void main() {
  group('درجة الالتزام', () {
    test('العميل الجديد بياخد 70', () {
      expect(reliabilityScore(completed: 0, noShows: 0, lateCancels: 0), 70);
    });

    test('كل حجز خلص بيزود 2 لحد 15 حجز بس', () {
      expect(reliabilityScore(completed: 5, noShows: 0, lateCancels: 0), 80);
      expect(reliabilityScore(completed: 15, noShows: 0, lateCancels: 0), 100);
      // 20 حجز = نفس 15 (الحد الأقصى للمكافأة)
      expect(reliabilityScore(completed: 20, noShows: 0, lateCancels: 0), 100);
    });

    test('الغياب -25 والإلغاء المتأخر -10', () {
      expect(reliabilityScore(completed: 0, noShows: 1, lateCancels: 0), 45);
      expect(reliabilityScore(completed: 0, noShows: 0, lateCancels: 1), 60);
    });

    test('الدرجة مابتنزلش تحت صفر', () {
      expect(reliabilityScore(completed: 0, noShows: 5, lateCancels: 3), 0);
    });
  });

  group('العربون الذكي', () {
    double smart(int score, {double base = 100, double price = 400}) =>
        depositFor(policy: DepositPolicyRule.smart, score: score, base: base, price: price);

    test('ملتزم (80+) = مفيش عربون', () => expect(smart(85), 0));
    test('عادي (50-79) = العربون الأساسي', () => expect(smart(70), 100));
    test('ملتزم قليل (<50) = نص السعر', () => expect(smart(20), 200));
    test('العربون عمره ما يزيد عن السعر', () => expect(smart(20, base: 500, price: 300), 300));

    test('السياسات الثابتة', () {
      expect(depositFor(policy: DepositPolicyRule.off, score: 0, base: 100, price: 400), 0);
      expect(depositFor(policy: DepositPolicyRule.always, score: 100, base: 100, price: 400), 100);
    });
  });

  test('الشرايح', () {
    expect(tierOf(90), ReliabilityTier.trusted);
    expect(tierOf(70), ReliabilityTier.regular);
    expect(tierOf(30), ReliabilityTier.risky);
  });
}
