import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config/env.dart';
import 'core/services/notification_service.dart';

Future<void> main() async {
  // لازم السطر ده قبل أي await في main عشان Flutter يجهز قبل ما نكلم أي plugin
  WidgetsFlutterBinding.ensureInitialized();

  // لو نسيت تحط مفاتيح Supabase، نوقف بدري برسالة واضحة بدل خطأ غامض بعدين
  Env.assertConfigured();

  await Supabase.initialize(url: Env.supabaseUrl, anonKey: Env.supabaseAnonKey);

  // بيانات أسماء الأيام والشهور بالعربي (للتقويم وتنسيق التواريخ)
  await initializeDateFormatting('ar');

  await NotificationService.instance.init();

  // ProviderScope = المكان اللي Riverpod بيحفظ فيه كل الحالات (state) بتاعة التطبيق
  runApp(const ProviderScope(child: HagzyApp()));
}
