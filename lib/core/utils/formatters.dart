import 'package:intl/intl.dart';

/// تنسيقات العرض في مكان واحد عشان تبقى موحدة في التطبيق كله
class Fmt {
  Fmt._();

  static final _money = NumberFormat.decimalPattern('ar');

  /// 300 → "300 ج.م"
  static String money(num value) => '${_money.format(value)} ج.م';

  /// 14:30 → "2:30 م"
  static String time(DateTime d) => DateFormat('h:mm a', 'ar').format(d);

  /// "الأحد 6 ديسمبر"
  static String day(DateTime d) => DateFormat('EEEE d MMMM', 'ar').format(d);

  /// "6 ديسمبر، 2:30 م"
  static String dayTime(DateTime d) => '${DateFormat('d MMMM', 'ar').format(d)}، ${time(d)}';

  /// التاريخ بالشكل اللي Postgres بيفهمه في عمود date: "2026-12-06"
  static String isoDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
}
