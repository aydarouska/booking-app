/// =====================================================================
/// إعدادات الربط بـ Supabase (مشروع booking-app)
/// =====================================================================
/// المفاتيح مش مكتوبة في الكود — بتتقري وقت التشغيل من ملف env.json
/// (الملف ده عليه gitignore فمش بيترفع على GitHub).
///
/// طريقة التشغيل:
///   1) انسخ env.example.json وسمّيه env.json وحط فيه بيانات مشروعك
///   2) flutter run --dart-define-from-file=env.json
///
/// ملحوظة: الـ anon key "مفتاح عام" والحماية الحقيقية في RLS،
/// بس برضو مش بنحطه في الكود عشان كل واحد يربط التطبيق بمشروعه هو.
/// ⚠️ المفتاح السري (service_role) عمره ما يتحط في التطبيق.
class Env {
  Env._();

  // String.fromEnvironment: بياخد القيمة اللي جاية من --dart-define-from-file
  // ولو مفيش قيمة بيرجع نص فاضي، وassertConfigured تنبّهك
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static void assertConfigured() {
    if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
      throw StateError(
        'مفاتيح Supabase مش موجودة — شغّل التطبيق بـ: '
        'flutter run --dart-define-from-file=env.json',
      );
    }
  }
}
