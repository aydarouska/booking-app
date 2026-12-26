import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config/env.dart';
import 'core/l10n/locale_controller.dart';
import 'core/services/notification_service.dart';

Future<void> main() async {
  // لازم السطر ده قبل أي await في main عشان Flutter يجهز قبل ما نكلم أي plugin
  WidgetsFlutterBinding.ensureInitialized();

  // لو نسيت تحط مفاتيح Supabase، نوقف بدري برسالة واضحة بدل خطأ غامض بعدين
  Env.assertConfigured();

  // اسم خاص لـ حفظ الجلسه، لان نسخه الويب على نفس الدومين مع تطبيقات تانيه بتستخدم نفس مشروع Supabase
  // من غيره الدخول فى تطبيق منهم كان هيدخل المستخدم فى حجزي بنفس الحساب
  await Supabase.initialize(
    url: Env.supabaseUrl,
    anonKey: Env.supabaseAnonKey,
    authOptions: FlutterAuthClientOptions(
      localStorage: SharedPreferencesLocalStorage(persistSessionKey: 'hagzy-auth-token'),
    ),
  );

  // بيانات أسماء الأيام والشهور باللغتين (لتنسيق التواريخ)
  await initializeDateFormatting('ar');
  await initializeDateFormatting('en');

  await NotificationService.instance.init();

  // بنحمل اللغه المحفوظه قبل اول شاشه عشان التطبيق مايفتحش بلغه و يقلب للتانيه
  final prefs = await SharedPreferences.getInstance();

  // ProviderScope = المكان اللي Riverpod بيحفظ فيه كل الحالات (state) بتاعة التطبيق
  runApp(ProviderScope(
    overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    child: const HagzyApp(),
  ));
}
