import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// **El permiso de vibrar, en el manifiesto** (7-12-2026).
///
/// En casi todos los Android `HapticFeedback` no lo necesita: pasa por
/// `View.performHapticFeedback`, y vibra el sistema. Pero HyperOS (Xiaomi,
/// Redmi, POCO) engancha esa llamada y acaba en `Vibrator.vibrate` dentro del
/// proceso de la app, que sí lo exige: sin él, cada toque es un
/// `SecurityException`. En CINCO fueron ~340 en 20 minutos de un solo Redmi
/// (CINCO-2Z). Ninguno de nuestros teléfonos es un Xiaomi, así que quitarlo en
/// una limpieza no lo notaría nadie más que esta prueba.
///
/// Los comentarios se quitan antes de mirar: uno comentado no cuenta.
void main() {
  test('el manifiesto pide VIBRATE', () {
    final xml = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync()
        .replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');
    expect(
      RegExp(
        r'<uses-permission\s+android:name="android\.permission\.VIBRATE"\s*/>',
      ).hasMatch(xml),
      isTrue,
      reason: 'sin VIBRATE, HyperOS rechaza cada vibración (CINCO-2Z)',
    );
  });
}
