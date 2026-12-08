import 'package:flutter/widgets.dart';

/// Închide tastatura în toată aplicația când utilizatorul a terminat de
/// scris: la o atingere pe o zonă goală a ecranului sau când începe să
/// deruleze cu degetul. Pe telefon Flutter nu face asta singur, iar
/// tastatura numerică de pe iPhone nu are nici tasta „Gata”.
class InchideTastatura extends StatelessWidget {
  final Widget child;

  const InchideTastatura({super.key, required this.child});

  static void _inchide() => FocusManager.instance.primaryFocus?.unfocus();

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollStartNotification>(
      onNotification: (n) {
        // Doar derularea pornită de deget, nu cea făcută de aplicație (ex.
        // aducerea câmpului în vedere când se deschide tastatura).
        if (n.dragDetails != null) _inchide();
        return false;
      },
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _inchide,
        child: child,
      ),
    );
  }
}
