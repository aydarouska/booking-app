// هو ملف لـ اختبار الترجمه و خاص بـ التاكد من ان الانجليزى هو الافتراضى و ان الاختيار بيتحفظ
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hagzy/core/l10n/l10n.dart';
import 'package:hagzy/core/l10n/locale_controller.dart';
import 'package:hagzy/core/utils/formatters.dart';
import 'package:hagzy/data/models/misc_models.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const en = L10n('en');
  const ar = L10n('ar');

  setUpAll(() async {
    await initializeDateFormatting('en');
    await initializeDateFormatting('ar');
  });

  Future<ProviderContainer> container(Map<String, Object> saved) async {
    SharedPreferences.setMockInitialValues(saved);
    final prefs = await SharedPreferences.getInstance();
    return ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(prefs)]);
  }

  test('الانجليزى هو اللغه الافتراضيه', () async {
    final c = await container({});
    expect(c.read(localeProvider).languageCode, 'en');
  });

  test('اختيار العربى بيتحفظ و بيرجع بعد فتح التطبيق', () async {
    final c = await container({});
    c.read(localeProvider.notifier).set('ar');
    final prefs = c.read(sharedPrefsProvider);
    final reopened = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(prefs)]);
    expect(reopened.read(localeProvider).languageCode, 'ar');
  });

  test('pick بترجع الاسم الاصلى لو مفيش ترجمه', () {
    expect(en.pick('كشف', 'Check-up'), 'Check-up');
    expect(en.pick('كشف', null), 'كشف');
    expect(en.pick('كشف', ' '), 'كشف');
    expect(ar.pick('كشف', 'Check-up'), 'كشف');
  });

  test('الفلوس و الوقت بيتكتبوا بلغه التطبيق', () {
    expect(en.money(1200, 'EUR'), '€1,200');
    expect(ar.money(1200, 'EUR'), '1,200 يورو');
    expect(en.money(1200, 'EGP'), '1,200 EGP');
    expect(ar.money(1200, 'EGP'), '1,200 ج.م');
    // intl بيحط مسافه ضيقه قبل PM، فبنقارن بعد توحيد المسافات
    expect(en.time(DateTime(2026, 12, 6, 14, 30)).replaceAll(RegExp(r'\s'), ' '), '2:30 PM');
    expect(ar.time(DateTime(2026, 12, 6, 14, 30)).replaceAll(RegExp(r'\s'), ' '), '2:30 م');
  });

  test('التاريخ اللى بيتبعت للسيرفر ارقامه لاتينى دايما', () {
    expect(Fmt.isoDate(DateTime(2026, 2, 3)), '2026-02-03');
  });

  test('الاشعار بيتترجم حسب النوع، و القديم بيفضل زى ما هو', () {
    AppNotification make(Map<String, dynamic> payload) => AppNotification(
          id: '1',
          kind: 'new_booking',
          title: 'حجز جديد',
          body: 'نص قديم',
          payload: payload,
          read: false,
          createdAt: DateTime(2026),
        );
    final fresh = make({'service': 'كشف', 'service_en': 'Check-up', 'starts_at': '2026-12-06T12:00:00Z'});
    expect(en.alertTitle(fresh), 'New booking');
    expect(en.alertBody(fresh), startsWith('Check-up'));
    expect(en.alertBody(make({})), 'نص قديم');
  });
}
