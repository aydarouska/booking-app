// هو ملف لـ تجربه التطبيق كله على محاكى حقيقى: الدخول و اللغتين و لوحه التحكم و الحجز
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hagzy/main.dart' as app;
import 'package:integration_test/integration_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'fake_backend.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('login, language, dashboard and booking', (tester) async {
    final backend = await FakeBackend.start(54321);
    addTearDown(backend.stop);

    // هى داله لـ الانتظار لحد ما العنصر يظهر، لان pumpAndSettle بتعلق مع علامه التحميل
    Future<void> waitFor(Finder finder) async {
      for (var i = 0; i < 150; i++) {
        await tester.pump(const Duration(milliseconds: 200));
        if (finder.evaluate().isNotEmpty) return;
      }
      fail('Not found: $finder');
    }

    Future<void> tap(Finder finder) async {
      await waitFor(finder);
      await tester.ensureVisible(finder.first);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(finder.first);
    }

    // ios.yml بيسال السيرفر الوهمى عن اسم الصوره المطلوبه، و بعد ما ياخدها الاسم بيتمسح و الاختبار بيكمل
    // و لو مفيش حد بيصور، يعنى مثلا على جهازك، بيكمل لوحده بعد 20 ثانيه
    Future<void> shot(String name) async {
      for (var i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      backend.wantedShot = name;
      for (var i = 0; i < 100 && backend.wantedShot.isNotEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      backend.wantedShot = '';
    }

    await app.main();

    // الدخول باللغتين
    await waitFor(find.text('As a customer'));
    await shot('1-login');
    await tap(find.text('ع'));
    await waitFor(find.text('كعميل'));
    await shot('2-login-ar');
    await tap(find.text('EN'));

    // صاحب المكان
    await tap(find.text('As a business owner'));
    await waitFor(find.text('Dashboard'));
    await shot('3-dashboard');
    await Supabase.instance.client.auth.signOut();

    // العميل من البحث لحد تاكيد الحجز
    await tap(find.text('As a customer'));
    await waitFor(find.text('Retiro Smile Dental Clinic'));
    await shot('4-explore');
    await tap(find.text('Retiro Smile Dental Clinic'));
    await waitFor(find.widgetWithText(FilledButton, 'Book'));
    await shot('5-place');
    await tap(find.widgetWithText(FilledButton, 'Book'));
    // بنختار بعد يومين عشان التذكيرين الاتنين يتسجلو
    final day = DateTime.now().toUtc().add(const Duration(days: 2)).day;
    await tap(find.text('$day'));
    await waitFor(find.text('Morning'));
    await shot('6-times');
    await tap(find.textContaining('10:00'));
    await tap(find.text('Review'));
    await tap(find.text('Confirm booking'));
    await waitFor(find.text('Upcoming'));
    await waitFor(find.textContaining('Dr. Elena Ruiz'));
    await shot('7-booked');
  });
}
