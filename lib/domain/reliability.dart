import 'package:flutter/material.dart';

/// =====================================================================
/// ⭐ درع الغياب — نسخة Dart من المعادلات اللي في قاعدة البيانات
/// =====================================================================
/// السيرفر هو اللي بيحسب الأرقام الحقيقية (customer_reliability و deposit_for في SQL)
/// النسخة دي موجودة لسببين:
///   1) عليها Unit Tests (test/reliability_test.dart) بتثبت إن المعادلة صح
///   2) بنستخدم tierOf عشان نعرض للعميل شارة ولون حسب درجته
/// لو غيرت المعادلة في SQL لازم تغيرها هنا كمان والتيستات هتنبهك

const int kNewCustomerScore = 70;

int reliabilityScore({required int completed, required int noShows, required int lateCancels}) {
  final total = completed + noShows + lateCancels;
  if (total == 0) return kNewCustomerScore; // عميل جديد = محايد

  // completed.clamp(0, 15): أقصى مكافأة على 15 حجز، بعدها مابتزيدش
  final raw = kNewCustomerScore + completed.clamp(0, 15) * 2 - noShows * 25 - lateCancels * 10;

  // clamp(0, 100) = نحبس النتيجة بين 0 و 100
  return raw.clamp(0, 100);
}

enum DepositPolicyRule { off, smart, always }

double depositFor({
  required DepositPolicyRule policy,
  required int score,
  required double base,
  required double price,
}) {
  // في كل الحالات: العربون عمره ما يزيد عن سعر الخدمة (min مع price)
  switch (policy) {
    case DepositPolicyRule.off:
      return 0;
    case DepositPolicyRule.always:
      return base < price ? base : price;
    case DepositPolicyRule.smart:
      if (score >= 80) return 0;
      if (score >= 50) return base < price ? base : price;
      // ملتزم قليل: نص السعر، أو العربون الأساسي لو أكبر — بس مش أكتر من السعر
      final half = (price * 0.5).roundToDouble();
      final v = half > base ? half : base;
      return v < price ? v : price;
  }
}

/// شريحة العميل حسب درجته — بتظهر له كشارة في شاشة التأكيد
enum ReliabilityTier {
  trusted('عميل مميز ⭐', 'بدون عربون — شكراً على التزامك', Color(0xFF2E7D32)),
  regular('عميل عادي', 'عربون بسيط بيتخصم من الحساب', Color(0xFF1565C0)),
  risky('محتاج تحسن التزامك', 'عربون أعلى بسبب غياب أو إلغاء متأخر قبل كده', Color(0xFFC62828));

  const ReliabilityTier(this.label, this.hint, this.color);
  final String label;
  final String hint;
  final Color color;
}

ReliabilityTier tierOf(int score) {
  if (score >= 80) return ReliabilityTier.trusted;
  if (score >= 50) return ReliabilityTier.regular;
  return ReliabilityTier.risky;
}
