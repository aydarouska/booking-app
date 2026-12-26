// هو ملف لـ سيرفر وهمى بيشتغل جوه الاختبار مكان Supabase، عشان التطبيق يتجرب كله من غير مفاتيح و من غير ما نلمس البيانات الحقيقيه
import 'dart:convert';
import 'dart:io';

const _madrid = 'Europe/Madrid';

Map<String, dynamic> _place(String id, String type, String en, String ar, String photo, double price) => {
      'id': id,
      'owner_id': 'u1',
      'type': type,
      'name': ar,
      'name_en': en,
      'city': 'مدريد',
      'city_en': 'Madrid',
      'address': 'وسط المدينة',
      'address_en': 'City centre',
      'phone': '+34 000 000 001',
      'image_url': 'https://images.unsplash.com/photo-$photo?w=1000&h=660&fit=crop&q=75',
      'slot_minutes': 30,
      'timezone': _madrid,
      'currency': 'EUR',
      'deposit_policy': 'smart',
      'base_deposit': 20,
      'deposit_instructions': 'Bizum على +34 000 000 001',
      'deposit_instructions_en': 'Bizum to +34 000 000 001',
      'rating_avg': 4.8,
      'rating_count': 12,
      'services': [
        {'price': price, 'active': true},
      ],
    };

class FakeBackend {
  FakeBackend._(this._server);
  final HttpServer _server;

  // بيتغير حسب الايميل اللى دخل، عشان نفس السيرفر يخدم العميل و صاحب المكان
  bool _owner = false;
  // اسم الصوره اللى الاختبار مستنيها، و بيبقى فاضى لما تتاخد
  String wantedShot = '';
  final _bookings = <Map<String, dynamic>>[];

  final _places = [
    _place('b1', 'clinic', 'Retiro Smile Dental Clinic', 'عيادة ريتيرو للأسنان', '1629909613654-28e377c37b09', 45),
    _place('b2', 'salon', 'Spanish Coiffure', 'كوافير إسباني', '1560066984-138dadb4c035', 30),
  ];

  static const _service = {
    'id': 's1',
    'business_id': 'b1',
    'name': 'كشف',
    'name_en': 'Check-up',
    'duration_minutes': 30,
    'price': 45,
    'active': true,
  };
  static const _resource = {'id': 'r1', 'business_id': 'b1', 'name': 'د. إلينا رويث', 'name_en': 'Dr. Elena Ruiz'};

  static Future<FakeBackend> start(int port) async {
    final backend = FakeBackend._(await HttpServer.bind(InternetAddress.loopbackIPv4, port));
    backend._server.listen(backend._handle);
    return backend;
  }

  Future<void> stop() => _server.close(force: true);

  // ميعاد بعد كام يوم من النهارده بتوقيت UTC
  static String _at(int days, int hour) {
    final now = DateTime.now().toUtc();
    return DateTime.utc(now.year, now.month, now.day + days, hour).toIso8601String();
  }

  Map<String, dynamic> _booking(String id, String status, String start) => {
        'id': id,
        'business_id': 'b1',
        'starts_at': start,
        'ends_at': DateTime.parse(start).add(const Duration(minutes: 30)).toIso8601String(),
        'status': status,
        'price': 45,
        'deposit_amount': 0,
        'deposit_paid': false,
        'source': 'app',
        'notes': null,
        'reviews': null,
        'businesses': _places.first,
        'services': _service,
        'resources': _resource,
        'profiles': {'full_name': 'كارلوس', 'full_name_en': 'Carlos', 'phone': '+34 000 000 012'},
      };

  Map<String, dynamic> _session(String email) {
    String part(Object json) => base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
    final expires = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
    return {
      'access_token': '${part({'alg': 'HS256', 'typ': 'JWT'})}.${part({'sub': 'u1', 'exp': expires})}.fake',
      'token_type': 'bearer',
      'expires_in': 3600,
      'expires_at': expires,
      'refresh_token': 'fake',
      'user': {
        'id': 'u1',
        'aud': 'authenticated',
        'email': email,
        'app_metadata': <String, dynamic>{},
        'user_metadata': <String, dynamic>{},
        'created_at': _at(-1, 10),
      },
    };
  }

  // هذا يقوم بـ الرد على كل طلب حسب اخر جزء فى الرابط، يعنى مثلا /rest/v1/services بيرجع الخدمات
  Object? _answer(String path, Map<String, dynamic> body) {
    switch (path.split('/').last) {
      case 'shot-done':
        wantedShot = '';
        return const [];
      case 'shot-wanted':
        return wantedShot;
      case 'token':
        _owner = body['email'] == 'owner@demo.app';
        return _session('${body['email']}');
      case 'profiles':
        return [
          {
            'id': 'u1',
            'full_name': _owner ? 'لوسيا' : 'كارلوس',
            'full_name_en': _owner ? 'Lucía' : 'Carlos',
            'role': _owner ? 'owner' : 'customer',
          },
        ];
      case 'businesses':
        return _places;
      case 'services':
        return [_service];
      case 'resources':
        return [_resource];
      case 'bookings':
        return _owner ? [_booking('k1', 'confirmed', _at(0, 10)), _booking('k2', 'confirmed', _at(0, 12))] : _bookings;
      case 'get_available_slots':
        return [
          for (final hour in [9, 10, 11, 15, 16])
            {
              'starts_at': '${body['p_date']}T${'$hour'.padLeft(2, '0')}:00:00Z',
              'ends_at': '${body['p_date']}T${'$hour'.padLeft(2, '0')}:30:00Z',
            },
        ];
      case 'preview_deposit':
        return {'score': 90, 'deposit': 0, 'instructions': ''};
      case 'book_slot':
        final booking = _booking('k9', 'confirmed', body['p_starts_at'] as String);
        _bookings.add(booking);
        return booking;
      case 'business_stats':
        return {
          'total': 14,
          'completed': 9,
          'no_show': 1,
          'cancelled': 2,
          'revenue': 640,
          'saved_by_waitlist': 2,
          'saved_revenue': 90,
          'daily': [
            for (var i = 0; i < 14; i++) {'day': _at(i - 13, 12).substring(0, 10), 'count': const [1, 2, 0, 3, 1, 2, 4][i % 7]},
          ],
          'peak_hours': [
            {'hour': 10, 'count': 2},
            {'hour': 12, 'count': 4},
            {'hour': 18, 'count': 6},
          ],
          'by_service': [
            {'name': 'كشف', 'name_en': 'Check-up', 'count': 14},
          ],
        };
      default:
        return const [];
    }
  }

  Future<void> _handle(HttpRequest request) async {
    final text = await utf8.decodeStream(request);
    final body = text.isEmpty ? <String, dynamic>{} : (jsonDecode(text) as Map).cast<String, dynamic>();
    var answer = _answer(request.uri.path, body);
    // .single() و .maybeSingle() بيطلبو كائن واحد مش قائمه، وده بيتعرف من ال Accept header
    final single = (request.headers.value('accept') ?? '').contains('pgrst.object');
    if (single && answer is List) answer = answer.firstOrNull;
    request.response.headers.contentType = ContentType.json;
    request.response.write(jsonEncode(answer));
    await request.response.close();
  }
}
