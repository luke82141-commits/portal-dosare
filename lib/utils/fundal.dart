import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart';

/// Rulează [f] pe alt fir (Isolate) pe telefon, ca interfața să nu se
/// blocheze la texte mari. În browser nu există Isolate.run, deci rulează
/// pe loc.
Future<R> inFundal<R>(FutureOr<R> Function() f) =>
    kIsWeb ? Future<R>.sync(f) : Isolate.run(f);
