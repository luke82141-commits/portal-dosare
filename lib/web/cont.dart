// Contul Google al site-ului (doar pe web). Pe telefon nu există cont:
// [ContWeb.activ] e fals și restul nu face nimic.
//
// Login-ul, ieșirea și salvarea datelor pe cont le face pagina web
// (web/portal_cont.js), înainte să pornească aplicația; aici doar le citim.
export 'cont_stub.dart' if (dart.library.js_interop) 'cont_js.dart';
