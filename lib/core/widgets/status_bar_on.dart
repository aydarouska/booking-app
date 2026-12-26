// هو ملف لـ لون الساعه و البطاريه فوق الشاشه، عشان يفضلو باينين مهما كان اللون اللى وراهم
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class StatusBarOn extends StatelessWidget {
  const StatusBarOn({super.key, required this.background, required this.child});

  // درجه اللون اللى ورا الساعه، يعنى مثلا الهيدر الكحلى يبقى Brightness.dark و الساعه تطلع بيضا
  final Brightness background;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          statusBarColor: const Color(0x00000000),
          // الايفون بياخد لون الخلفيه، و الاندرويد بياخد لون الايقونات نفسها، فالاتنين عكس بعض
          statusBarBrightness: background,
          statusBarIconBrightness: background == Brightness.dark ? Brightness.light : Brightness.dark,
        ),
        child: child,
      );
}
