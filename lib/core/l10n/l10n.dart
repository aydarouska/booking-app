// هو ملف لـ كل النصوص اللى بتظهر فى التطبيق باللغتين و هو خاص بـ الترجمه و تنسيق الفلوس و التواريخ
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide DayPeriod; // عشان نستخدم DayPeriod بتاع slot_grouping.dart
import 'package:intl/intl.dart';

import '../../data/models/booking.dart';
import '../../data/models/business.dart';
import '../../data/models/misc_models.dart';
import '../../domain/reliability.dart';
import '../../domain/slot_grouping.dart';

// هذا يقوم بـ اختصار الوصول للنصوص، يعنى مثلا context.l10n.explore بدل L10n.of(context).explore
extension L10nContext on BuildContext {
  L10n get l10n => Localizations.of<L10n>(this, L10n)!;
}

class L10n {
  const L10n(this.lang);
  final String lang;

  static const supported = [Locale('en'), Locale('ar')];
  static const LocalizationsDelegate<L10n> delegate = _L10nDelegate();

  bool get isAr => lang == 'ar';

  // هى داله لـ اختيار النص حسب اللغه الحاليه و كل النصوص اللى تحت بتستخدمها
  String _t(String en, String ar) => isAr ? ar : en;

  // هى داله لـ المحتوى اللى جاى من قاعده البيانات، لو مفيش ترجمه انجليزى بترجع الاسم الاصلى
  String pick(String? ar, String? en) {
    final original = ar ?? '';
    if (isAr) return original;
    return (en == null || en.trim().isEmpty) ? original : en;
  }

  // العنوان و بعده المدينه فى سطر واحد بالفاصله المناسبه لـ اللغه
  String fullAddress(Business b) =>
      [pick(b.address, b.addressEn), pick(b.city, b.cityEn)].where((s) => s.isNotEmpty).join(_t(', ', '، '));

  // ---------- عام ----------
  String get appName => _t('Hagzy', 'حجزي');
  String get tagline => _t('Your time, booked\nin a few taps.', 'ميعادك محجوز\nفي كام ضغطة.');
  String get retry => _t('Try again', 'حاول تاني');
  String get cancel => _t('Cancel', 'إلغاء');
  String get save => _t('Save', 'حفظ');
  String get required => _t('Required', 'مطلوب');
  String get language => _t('Language', 'اللغة');
  String get back => _t('Back', 'رجوع');

  // ---------- شريط التنقل ----------
  String get explore => _t('Explore', 'استكشف');
  String get bookings => _t('Bookings', 'حجوزاتي');
  String get dashboard => _t('Dashboard', 'لوحة التحكم');
  String get alerts => _t('Alerts', 'الإشعارات');
  String get profile => _t('Profile', 'حسابي');

  // ---------- الدخول ----------
  String get tryDemo => _t('Try the demo', 'جرّب التطبيق');
  String get tryDemoHint => _t('One tap, no sign-up needed.', 'بضغطة واحدة ومن غير تسجيل.');
  String get asCustomer => _t('As a customer', 'كعميل');
  String get asCustomerHint => _t('Find a place and book a time', 'دوّر على مكان واحجز ميعاد');
  String get asOwner => _t('As a business owner', 'كصاحب مكان');
  String get asOwnerHint => _t('Run bookings from a dashboard', 'لوحة تحكم وإيراد ونسبة غياب');
  String get orUseAccount => _t('or use your own account', 'أو ادخل بحسابك');
  String get name => _t('Full name', 'الاسم');
  String get nameError => _t('Enter your name', 'اكتب اسمك');
  String get phone => _t('Mobile number', 'رقم الموبايل');
  String get phoneError =>
      _t('Start with + and your country code', 'اكتب الرقم بكود الدولة، أو 01xxxxxxxxx');
  String get email => _t('Email', 'الإيميل');
  String get emailError => _t('Enter a valid email', 'إيميل غير صحيح');
  String get password => _t('Password', 'الباسورد');
  String get passwordError => _t('At least 6 characters', '6 حروف على الأقل');
  String get iAmCustomer => _t('Customer', 'أنا عميل');
  String get iAmOwner => _t('Business owner', 'صاحب مكان');
  String get signIn => _t('Sign in', 'دخول');
  String get signUp => _t('Create account', 'اعمل حساب');
  String get toSignIn => _t('Already have an account? Sign in', 'عندك حساب؟ ادخل');
  String get toSignUp => _t('New here? Create an account', 'أول مرة؟ اعمل حساب جديد');
  String get accountCreated => _t('Account created. Confirm it from your email, then sign in.',
      'اتعمل الحساب. افتح الإيميل وأكّد، وبعدين ادخل.');
  String get signOut => _t('Sign out', 'تسجيل خروج');

  // ---------- الاستكشاف ----------
  String get searchHint => _t('Search by name or area', 'دوّر باسم المكان أو المنطقة');
  String get all => _t('All', 'الكل');
  String get noPlaces => _t('No places match your search', 'مفيش أماكن مطابقة');
  String get noPlacesHint => _t('Try another name, area or category.', 'جرّب اسم أو منطقة أو نوع تاني.');
  String get newPlace => _t('New', 'جديد');
  String get from => _t('from', 'من');
  String places(int n) =>
      isAr ? (n == 1 ? 'مكان واحد' : n == 2 ? 'مكانين' : n <= 10 ? '$n أماكن' : '$n مكان') : (n == 1 ? '1 place' : '$n places');

  String businessType(BusinessType t) => switch (t) {
        BusinessType.clinic => _t('Medical', 'طبي'),
        BusinessType.salon => _t('Salons', 'صالونات'),
        BusinessType.court => _t('Courts', 'ملاعب'),
        BusinessType.spa => _t('Spa', 'سبا'),
        BusinessType.gym => _t('Fitness', 'لياقة'),
      };

  String businessTypeOne(BusinessType t) => switch (t) {
        BusinessType.clinic => _t('Medical', 'طبي'),
        BusinessType.salon => _t('Salon', 'صالون'),
        BusinessType.court => _t('Court', 'ملعب'),
        BusinessType.spa => _t('Spa', 'سبا'),
        BusinessType.gym => _t('Fitness', 'لياقة'),
      };

  String chooseResource(BusinessType t) => switch (t) {
        BusinessType.clinic => _t('Choose a doctor', 'اختار الدكتور'),
        BusinessType.salon => _t('Choose a stylist', 'اختار الكوافير'),
        BusinessType.court => _t('Choose a court', 'اختار الملعب'),
        BusinessType.spa => _t('Choose a room', 'اختار الغرفة'),
        BusinessType.gym => _t('Choose a trainer', 'اختار المدرب'),
      };

  // ---------- صفحه المكان ----------
  String get services => _t('Services', 'الخدمات');
  String get noServices => _t('No services yet', 'لسه مفيش خدمات');
  String get book => _t('Book', 'احجز');
  String get reviews => _t('Reviews', 'آراء العملاء');
  String get noReviews =>
      _t('No reviews yet. Be the first after your visit.', 'لسه مفيش تقييمات. كن أول واحد يقيّم بعد زيارتك.');
  String get customer => _t('Customer', 'عميل');
  String minutes(int n) => _t('$n min', '$n دقيقة');
  String depositNote(DepositPolicy p) => switch (p) {
        DepositPolicy.off => _t('No deposit. Pay when you arrive.', 'من غير عربون. ادفع لما توصل.'),
        DepositPolicy.smart => _t('Reliable customers book without a deposit.', 'العميل الملتزم بيحجز من غير عربون.'),
        DepositPolicy.always => _t('A small deposit holds your time.', 'عربون بسيط بيثبّت ميعادك.'),
      };

  // ---------- الحجز ----------
  String get chooseTime => _t('Choose a time', 'اختار ميعادك');
  String get serviceUnavailable => _t('This service is not available right now', 'الخدمة دي مش متاحة دلوقتي');
  String get placeNotReady => _t('This place is not taking bookings yet', 'المكان لسه مش جاهز للحجز');
  String get dayFull => _t('No times left on this day', 'مفيش مواعيد في اليوم ده');
  String get dayFullHint => _t('Join the waitlist and we will offer you the first slot that opens up.',
      'ادخل قائمة الانتظار، ولو حد لغى هنعرض عليك الميعاد.');
  String get joinWaitlist => _t('Join the waitlist', 'ضيفني لقائمة الانتظار');
  String get waitlistJoined =>
      _t('You are on the waitlist. We will alert you when a slot opens.', 'تمام، أول ما ميعاد يفضى هيوصلك إشعار.');
  String get pickATime => _t('Pick a time to continue', 'اختار ميعاد عشان تكمل');
  String get review => _t('Review', 'راجع الحجز');
  String get confirmBooking => _t('Confirm booking', 'أكّد الحجز');
  String get reviewBooking => _t('Review your booking', 'راجع حجزك');
  String get price => _t('Price', 'السعر');
  String get deposit => _t('Deposit', 'العربون');
  String get noDeposit => _t('None', 'مفيش');
  String get notesHint => _t('Notes for the place (optional)', 'ملاحظات للمكان (اختياري)');
  String get booked => _t('Booked. We will remind you before it starts.', 'اتحجز، وهنفكرك قبل الميعاد.');
  String get bookedPendingDeposit => _t('Held for 30 minutes. Pay the deposit to confirm it.',
      'الميعاد محجوز لك 30 دقيقة. ادفع العربون عشان يتأكد.');
  String reliability(int score) => _t('Reliability $score/100', 'درجة الالتزام $score/100');

  String period(DayPeriod p) => switch (p) {
        DayPeriod.morning => _t('Morning', 'الصبح'),
        DayPeriod.afternoon => _t('Afternoon', 'الضهر'),
        DayPeriod.evening => _t('Evening', 'بالليل'),
        DayPeriod.lateNight => _t('After midnight', 'بعد نص الليل'),
      };

  String tier(ReliabilityTier t) => switch (t) {
        ReliabilityTier.trusted => _t('Trusted customer', 'عميل مميز'),
        ReliabilityTier.regular => _t('Good standing', 'عميل عادي'),
        ReliabilityTier.risky => _t('Needs improvement', 'محتاج تحسن التزامك'),
      };

  String tierHint(ReliabilityTier t) => switch (t) {
        ReliabilityTier.trusted => _t('No deposit needed. Thanks for showing up.', 'بدون عربون، شكراً على التزامك.'),
        ReliabilityTier.regular =>
          _t('A small deposit, taken off the final bill.', 'عربون بسيط بيتخصم من الحساب.'),
        ReliabilityTier.risky => _t('A higher deposit because of past no-shows or late cancellations.',
            'عربون أعلى بسبب غياب أو إلغاء متأخر قبل كده.'),
      };

  // ---------- حجوزاتى ----------
  String get upcoming => _t('Upcoming', 'الجاية');
  String get past => _t('Past', 'السابقة');
  String get noUpcoming => _t('No upcoming bookings', 'مفيش حجوزات جاية');
  String get noUpcomingHint => _t('Your next booking will show up here.', 'حجزك الجاي هيظهر هنا.');
  String get noPast => _t('No past bookings yet', 'لسه مفيش حجوزات سابقة');
  String get findPlace => _t('Find a place', 'دوّر على مكان');
  String get rate => _t('Rate your visit', 'قيّم زيارتك');
  String get fromWaitlist => _t('From the waitlist', 'من قائمة الانتظار');
  String payDeposit(String amount, String? how) => _t(
      'Pay the $amount deposit within 30 minutes of booking${how == null ? '' : ' via $how'}. The place will confirm it.',
      'ادفع العربون $amount خلال 30 دقيقة من الحجز${how == null ? '' : ' عن طريق $how'}، وصاحب المكان هيأكد.');
  String get cancelBooking => _t('Cancel booking', 'إلغاء الحجز');
  String get cancelTitle => _t('Cancel this booking?', 'متأكد إنك عايز تلغي؟');
  String get cancelLate => _t(
      'Less than 3 hours are left. A late cancellation lowers your reliability score and may raise your next deposit.',
      'فاضل أقل من 3 ساعات على الميعاد، والإلغاء المتأخر بيقلل درجة التزامك وممكن يزود العربون عليك بعدين.');
  String get cancelEarly => _t('Your slot goes to the first person on the waitlist.',
      'الميعاد هيتعرض أوتوماتيك على أول حد في قائمة الانتظار.');
  String get keepIt => _t('Keep it', 'خليه');
  String get cancelled => _t('Booking cancelled', 'اتلغى الحجز');
  String rateTitle(String place) => _t('How was $place?', 'إيه رأيك في $place؟');
  String get commentHint => _t('Tell others about it (optional)', 'اكتب رأيك (اختياري)');
  String get later => _t('Later', 'بعدين');
  String get send => _t('Submit review', 'ابعت التقييم');
  String get thanksForReview => _t('Thanks for your review', 'شكراً على تقييمك');

  String bookingStatus(BookingStatus s) => switch (s) {
        BookingStatus.pendingDeposit => _t('Deposit due', 'مستني العربون'),
        BookingStatus.confirmed => _t('Confirmed', 'مؤكد'),
        BookingStatus.cancelled => _t('Cancelled', 'ملغي'),
        BookingStatus.completed => _t('Completed', 'تم'),
        BookingStatus.noShow => _t('No-show', 'ماجاش'),
      };

  // ---------- الاشعارات ----------
  String get noAlerts => _t('No alerts yet', 'مفيش إشعارات');
  String get noAlertsHint =>
      _t('Booking updates and waitlist offers land here.', 'أخبار الحجوزات وعروض قائمة الانتظار بتظهر هنا.');
  String get accept => _t('Accept', 'أكّد');
  String get offerAccepted => _t('The slot is yours', 'الميعاد بقى بتاعك');
  String get thePlace => _t('your place', 'المكان');

  // هذا يقوم بـ كتابه عنوان الاشعار بلغه المستخدم وده بيتم عن طريق ال kind اللى جاى من السيرفر
  String alertTitle(AppNotification n) => switch (n.kind) {
        'new_booking' => _t('New booking', 'حجز جديد'),
        'waitlist_offer' => _t('A slot opened up for you', 'فيه ميعاد فضي ليك'),
        _ => n.title,
      };

  String alertBody(AppNotification n) {
    final at = n.startsAt;
    // الاشعارات القديمه مفيهاش starts_at فى ال payload، فبنعرض النص اللى متخزن زى ما هو
    if (at == null) return n.body;
    return switch (n.kind) {
      'new_booking' => '${pick(n.payload['service'] as String?, n.payload['service_en'] as String?)} · ${dayTime(at)}',
      'waitlist_offer' =>
        _t('${dayTime(at)}. Accept within 15 minutes.', '${dayTime(at)}. أكّده خلال 15 دقيقة.'),
      _ => n.body,
    };
  }

  String get reminderChannel => _t('Booking reminders', 'تذكير المواعيد');
  String get reminderChannelHint => _t('Reminders before a booking', 'تذكير قبل ميعاد الحجز');
  String reminderDay(String place) => _t('Tomorrow: $place', 'عندك ميعاد بكرة في $place');
  String reminderHours(String place) => _t('In 2 hours: $place', 'ميعادك في $place كمان ساعتين');
  String get reminderBody => _t('Can\'t make it? Cancel in the app so someone else can take the slot.',
      'لو مش هتقدر تيجي، الغي من التطبيق عشان حد تاني ياخد الميعاد.');

  // ---------- لوحه التحكم ----------
  String get addPlace => _t('Add a place', 'ضيف مكانك');
  String get noOwnedPlaces => _t('You have no places yet', 'لسه ماضفتش مكانك');
  String get noOwnedPlacesHint =>
      _t('Add one and start taking bookings in a minute.', 'ضيف مكانك وابدأ استقبل حجوزات في دقيقة.');
  String get place => _t('Place', 'المكان');
  String rangeLabel(int days) => switch (days) {
        7 => _t('7 days', 'أسبوع'),
        30 => _t('30 days', 'شهر'),
        _ => _t('90 days', '3 شهور'),
      };
  String get statBookings => _t('Bookings', 'الحجوزات');
  String get statRevenue => _t('Revenue', 'الإيراد');
  String get statNoShow => _t('No-show rate', 'نسبة الغياب');
  String get statSaved => _t('Slots rescued', 'مواعيد اتنقذت');
  String get dailyBookings => _t('Bookings per day', 'الحجوزات يوم بيوم');
  String get peakHours => _t('Peak hours', 'أوقات الذروة');
  String get topServices => _t('Most booked', 'الأكتر طلباً');
  String get noData => _t('No data yet', 'مفيش بيانات لسه');
  String bookingsCount(int n) =>
      isAr ? (n == 1 ? 'حجز واحد' : n == 2 ? 'حجزين' : n <= 10 ? '$n حجوزات' : '$n حجز') : (n == 1 ? '1 booking' : '$n bookings');
  String get schedule => _t('Schedule', 'جدول اليوم');
  String get pickDay => _t('Pick a day', 'اختار يوم');
  String get noBookingsThatDay => _t('No bookings on this day', 'مفيش حجوزات اليوم ده');
  String depositLine(String amount, bool paid) => _t(
      'Deposit $amount, ${paid ? 'paid' : 'not paid yet'}', 'العربون $amount، ${paid ? 'اتدفع' : 'لسه ماتدفعش'}');
  String get confirmDeposit => _t('Confirm deposit', 'أكّد العربون');
  String get showedUp => _t('Showed up', 'جه');
  String get didNotShow => _t('No-show', 'ماجاش');
  String get addService => _t('Add service', 'ضيف خدمة');
  String get serviceName => _t('Service name', 'اسم الخدمة');
  String get durationMin => _t('Duration (minutes)', 'المدة بالدقايق');
  String priceIn(String currency) => _t('Price ($currency)', 'السعر (${_currencyAr(currency)})');
  String get serviceInvalid => _t('Enter a name, duration and price', 'اكتب الاسم والمدة والسعر صح');
  String get serviceAdded => _t('Service added', 'اتضافت الخدمة');
  String hour(int h) {
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return h < 12 ? _t('${h12}am', '$h12 ص') : _t('${h12}pm', '$h12 م');
  }

  // ---------- اضافه مكان ----------
  String get placeType => _t('What kind of place is it?', 'نوع المكان إيه؟');
  String get placeDetails => _t('Details', 'البيانات');
  String get placeName => _t('Place name', 'اسم المكان');
  String get city => _t('City', 'المدينة');
  String get address => _t('Address', 'العنوان بالتفصيل');
  String get placePhone => _t('Phone', 'رقم التليفون');
  String get slotEvery => _t('Start times every', 'المواعيد تبدأ كل');
  String get shield => _t('No-Show Shield', 'درع الغياب');
  String get shieldHint => _t(
      'Smart deposits skip customers who show up, and ask only those with no-shows or late cancellations.',
      'العربون الذكي بيعفي العميل الملتزم من العربون، ويطلبه بس من اللي عنده غياب أو إلغاء متأخر.');
  String depositPolicy(DepositPolicy p) => switch (p) {
        DepositPolicy.off => _t('No deposit', 'من غير عربون'),
        DepositPolicy.smart => _t('Smart deposit, based on reliability', 'عربون ذكي حسب التزام العميل'),
        DepositPolicy.always => _t('Same deposit for everyone', 'عربون ثابت على الكل'),
      };
  String baseDeposit(String currency) => _t('Base deposit ($currency)', 'العربون الأساسي (${_currencyAr(currency)})');
  String get numberError => _t('Enter a valid number', 'اكتب رقم صحيح');
  String get depositHow => _t('How customers pay the deposit', 'طريقة دفع العربون');
  String get depositHowHint => _t('e.g. Bizum to +34 6xx xxx xxx', 'مثلاً: Bizum على ‎+34 6xx xxx xxx');
  String get placeAdded => _t('Your place is live', 'مكانك بقى جاهز للحجز');

  // ---------- حسابى ----------
  String get myPlaces => _t('Manage my places', 'إدارة أماكني');

  // ---------- الاخطاء ----------
  // هذا يقوم بـ تحويل اكواد الاخطاء اللى جايه من قاعده البيانات لـ رساله مفهومه
  // وده بيتم عن طريق ال raise exception اللى فى ملفات supabase/migrations
  String error(Object e) {
    final text = e.toString();
    final map = {
      'SLOT_TAKEN': _t('Someone just took that time. Pick another one.', 'الميعاد ده لسه اتحجز حالاً. اختار ميعاد تاني.'),
      'SLOT_IN_PAST': _t('That time has already passed.', 'الميعاد ده عدّى خلاص.'),
      'OFFER_EXPIRED': _t('This offer expired and went to the next person.', 'وقت تأكيد الميعاد خلص وراح للي بعدك.'),
      'NOT_CANCELLABLE': _t('This booking can no longer be cancelled.', 'الحجز ده مينفعش يتلغي.'),
      'TOO_EARLY': _t('You can set this only after the booking starts.', 'ماينفعش تسجل الحالة دي قبل ميعاد الحجز.'),
      'FORBIDDEN': _t('You don\'t have access to do that.', 'مش مسموح لك تعمل ده.'),
      'Invalid login credentials': _t('Wrong email or password.', 'الإيميل أو الباسورد غلط.'),
      'User already registered': _t('This email already has an account.', 'الإيميل ده عنده حساب بالفعل.'),
    };
    for (final entry in map.entries) {
      if (text.contains(entry.key)) return entry.value;
    }
    return _t('Something went wrong. Check your connection and try again.', 'حصلت مشكلة، اتأكد من النت وحاول تاني.');
  }

  // ---------- الفلوس و التواريخ ----------
  // 1200 تبقى "€1,200" او "1,200 يورو"، و اى عمله تانيه بيتكتب كودها بعد الرقم
  String money(num value, String currency) {
    final number = NumberFormat.decimalPattern('en').format(value);
    if (isAr) return '$number ${_currencyAr(currency)}';
    return currency == 'EUR' ? '€$number' : '$number $currency';
  }

  String _currencyAr(String currency) => switch (currency) {
        'EUR' => 'يورو',
        'EGP' => 'ج.م',
        _ => currency,
      };

  // هى داله لـ تنسيق التاريخ، و بتحول الارقام العربى ٠-٩ لـ 0-9 عشان كل ارقام التطبيق تبقى بنفس الشكل
  String _date(String pattern, DateTime d) => DateFormat(pattern, lang)
      .format(d)
      .replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x0660}');

  // 14:30 تبقى "2:30 PM" او "2:30 م"
  String time(DateTime d) => _date('h:mm a', d);

  // "Sunday, 6 December" او "الأحد 6 ديسمبر"
  String day(DateTime d) => _date(isAr ? 'EEEE d MMMM' : 'EEEE, d MMMM', d);

  String dayTime(DateTime d) => '${_date('EEE d MMM', d)}${_t(',', '،')} ${time(d)}';

  String weekday(DateTime d) => _date(isAr ? 'EEEE' : 'EEE', d);
  String monthYear(DateTime d) => _date('MMMM yyyy', d);
}

// هو ال delegate اللى MaterialApp بيستخدمه عشان يحمل النصوص لما اللغه تتغير
class _L10nDelegate extends LocalizationsDelegate<L10n> {
  const _L10nDelegate();

  @override
  bool isSupported(Locale locale) => L10n.supported.any((l) => l.languageCode == locale.languageCode);

  // SynchronousFuture عشان النصوص تبقى جاهزه من اول frame من غير شاشه فاضيه
  @override
  Future<L10n> load(Locale locale) => SynchronousFuture(L10n(locale.languageCode));

  @override
  bool shouldReload(_L10nDelegate old) => false;
}
