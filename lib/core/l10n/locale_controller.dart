// هو ملف لـ حفظ اللغه اللى المستخدم اختارها و هو خاص بـ التبديل بين الانجليزى و العربى
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'hagzy_language';

// بيتعمله override فى main.dart بعد ما ال SharedPreferences تتحمل
final sharedPrefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError());

final localeProvider = NotifierProvider<LocaleController, Locale>(LocaleController.new);

class LocaleController extends Notifier<Locale> {
  // الحاله المبدئيه لـ اللغه تكون الانجليزى، الا لو المستخدم اختار العربى قبل كده
  @override
  Locale build() => Locale(ref.read(sharedPrefsProvider).getString(_key) == 'ar' ? 'ar' : 'en');

  // هى داله لـ تغيير اللغه و يتم حفظ الاختيار على الجهاز عشان يفضل موجود بعد قفل التطبيق
  void set(String code) {
    state = Locale(code);
    ref.read(sharedPrefsProvider).setString(_key, code);
  }
}
