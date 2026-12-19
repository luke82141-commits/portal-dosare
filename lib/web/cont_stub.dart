/// Pe telefon nu există cont (datele stau pe telefon).
class ContWeb {
  ContWeb._();

  static bool get activ => false;
  static String? get email => null;
  static String? get nume => null;
  static String? get uid => null;
  static String? bazaInitiala() => null;
  static void predaChei(List<String> chei, Future<void> Function() sincronizeaza) {}
  static Uri? get releuLegislatie => null;

  static Future<String?> token({bool reinnoit = false}) async => null;
  static Future<String?> tokenCalendar({bool interactiv = false}) async => null;
  static Future<String?> tokenDrive({bool interactiv = false}) async => null;
  static Future<void> iesire() async {}
}
