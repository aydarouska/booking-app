import 'package:intl/intl.dart';

/// تنسيقات البيانات اللي بتتبعت للسيرفر (تنسيقات العرض للمستخدم في core/l10n)
class Fmt {
  Fmt._();

  /// التاريخ بالشكل اللي Postgres بيفهمه في عمود date: "2026-12-06"
  /// 'en' ثابتة عشان الأرقام تفضل لاتيني حتى لو لغة التطبيق عربي
  static String isoDate(DateTime d) => DateFormat('yyyy-MM-dd', 'en').format(d);
}
