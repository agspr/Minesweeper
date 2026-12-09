import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juegos_senda/juegos_senda.dart';
import 'package:nona/game/practice_controller.dart';
import 'package:nona/nona_config.dart';
import 'package:nona/otros_juegos.dart';
import 'package:nona/screens/settings_tab.dart';
import 'package:nona/services/progress_controller.dart';
import 'package:nona/services/theme_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// **Minigrama en «Otros Juegos Senda»** (André, 9-12-2026: «make sure you use
/// the new Minigrama app icon»). Ya está en Play; en el App Store, todavía no.
///
/// Lo que se vigila es lo que es de Buscaminas y no del paquete: que en iOS no
/// se anuncie lo que ahí no se puede descargar, que la lista se le PASE a la
/// pantalla —sin eso, todo lo demás pasa y la fila no sale nunca— y que cada
/// lema quepa entero en un teléfono pequeño.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  SendaJuegoDeLaFamilia minigrama(List<SendaJuegoDeLaFamilia> l) =>
      l.firstWhere((j) => j.nombre == 'Minigrama');

  group('la lista', () {
    test('en Android salen CINCO, Nona y Minigrama, en ese orden', () {
      expect(otrosJuegosPara(ios: false).map((j) => j.nombre), [
        'CINCO',
        'Nona',
        'Minigrama',
      ]);
    });

    test('en iOS, Minigrama no sale mientras no tenga ficha del App Store', () {
      // Sin ficha, su fila no tendría botón ni toque: anunciaría algo que ahí
      // no se puede conseguir. CINCO y Nona, que la tienen, siguen.
      final l = otrosJuegosPara(ios: true);
      expect(l.map((j) => j.nombre), ['CINCO', 'Nona']);
      expect(l.every((j) => j.tiendaIos != null), isTrue);
    });

    test('Más filtra por la plataforma de verdad', () {
      // En las pruebas `Platform.isIOS` es siempre falso: pasarle a Más la
      // lista sin filtrar, o `ios: false` fijo, no lo cazaría ninguna prueba
      // de pantalla, y en un iPhone saldría Minigrama sin poder descargarse.
      final fuente = File('lib/screens/settings_tab.dart')
          .readAsLinesSync()
          .where((l) => !l.trimLeft().startsWith('//'))
          .join('\n');
      expect(
        fuente,
        contains('otrosJuegos: otrosJuegosPara(ios: Platform.isIOS)'),
      );
    });

    test('Minigrama abre su ficha de Play, con su paquete de antes', () {
      // `crucimini`, no «minigrama»: el nombre con el que se publicó. En las
      // pruebas `Platform.isIOS` es falso, así que `ficha` es la de Play.
      final j = minigrama(otrosJuegosPara(ios: false));
      expect(j.id, 'crucimini');
      expect(
        j.ficha,
        Uri.parse(
          'https://play.google.com/store/apps/details?id=com.sendallc.crucimini',
        ),
      );
    });

    test('su lema, y en inglés avisa de que es en español', () {
      final j = minigrama(otrosJuegosPara(ios: false));
      expect(j.lemaEn(const Locale('es')), 'Crucigrama del día');
      expect(j.lemaEn(const Locale('en')), contains('Spanish'));
    });

    test('el icono de cada juego está en el binario, a 192 px', () async {
      // Declarado en la lista pero sin estar entre los assets, la fila sale
      // con el icono roto: no hay error, solo un hueco. Y a 192 px, no el de
      // la tienda a 1024: se decodifica en cada apertura de Más.
      for (final j in kOtrosJuegosDeNona) {
        final bytes = (await rootBundle.load(j.icono)).buffer.asByteData();
        expect(bytes.lengthInBytes, greaterThan(1000), reason: j.icono);
        // Cabecera PNG: ancho y alto en 16..24, big-endian.
        expect(bytes.getUint32(16), 192, reason: '${j.icono}: ancho');
        expect(bytes.getUint32(20), 192, reason: '${j.icono}: alto');
      }
    });
  });

  group('en Más', () {
    // La letra de Más es Figtree, empaquetada en `juegos_senda`. Sin cargarla,
    // las pruebas pintan con la de pruebas (cada glifo, un cuadrado de un em):
    // medir si un lema cabe no mediría nada.
    const figtree = 'packages/juegos_senda/Figtree';
    setUpAll(() async {
      final f = FontLoader(figtree)
        ..addFont(
          rootBundle.load('packages/juegos_senda/assets/fonts/Figtree-400.ttf'),
        );
      await f.load();
    });

    Future<void> montar(WidgetTester tester, Locale locale) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        testApp(
          SettingsTab(
            practice: PracticeController(prefs),
            auth: AuthController(
              gameId: nonaGameId,
              firebaseReady: false,
              prefs: prefs,
            ),
            friends: FriendsService(firebaseReady: false, gameId: nonaGameId),
            purchases: PurchaseService(prefs, nonaConfig.iap),
            notifications: NotificationsService(
              firebaseReady: false,
              gameId: nonaGameId,
            ),
            prefs: prefs,
            locale: LocaleController(prefs),
            theme: ThemeController(prefs),
            progress: ProgressController(prefs),
            resenas: SendaResenas(prefs),
          ),
          locale: locale,
        ),
      );
      await tester.pumpAndSettle();
    }

    // El lema tiene dos líneas (`maxLines: 2` en `SendaFilaDeOtroJuego`) y a
    // partir de ahí se corta con «…». La pantalla del paquete topa la letra
    // por abajo en ×1,32 (`SendaTextScale`), así que en un teléfono de 360 pt
    // al lema le queda poco sitio: «Daily crossword in Spanish» es el más
    // largo de los tres.
    for (final locale in const [Locale('es'), Locale('en')]) {
      for (final ancho in const [360.0, 375.0, 393.0]) {
        testWidgets(
          '${locale.languageCode}, a $ancho pt: sale Minigrama, y cada lema '
          'entero y partido entre palabras',
          (tester) async {
            tester.view.physicalSize = Size(ancho * 3, 2400);
            tester.view.devicePixelRatio = 3;
            addTearDown(tester.view.reset);
            await montar(tester, locale);

            for (final j in kOtrosJuegosDeNona) {
              final lema = j.lemaEn(locale);
              await tester.scrollUntilVisible(find.text(lema), 200);
              final p = tester.renderObject<RenderParagraph>(find.text(lema));
              expect(
                p.text.style?.fontFamily,
                figtree,
                reason: 'no se pinta con Figtree: no mediría nada',
              );
              expect(
                MediaQuery.textScalerOf(tester.element(find.text(lema)))
                    .scale(10),
                closeTo(13.2, 0.01),
                reason: 'sin la escala de Más, esto mide una letra que no es',
              );
              expect(p.didExceedMaxLines, isFalse, reason: '«$lema» se corta');
              // Cada línea empieza donde empieza una palabra.
              final inicios = <int, int>{};
              for (var i = 0; i < lema.length; i++) {
                final cajas = p.getBoxesForSelection(
                  TextSelection(baseOffset: i, extentOffset: i + 1),
                );
                if (cajas.isNotEmpty) {
                  inicios.putIfAbsent(cajas.first.top.round(), () => i);
                }
              }
              for (final i in inicios.values.skip(1)) {
                expect(
                  lema[i - 1],
                  ' ',
                  reason:
                      '«$lema» parte una palabra: «${lema.substring(0, i)}|…»',
                );
              }

              // El nombre, entero: con el paquete 0.89.3, a 360 pt y en
              // español, «Descargar» se comía el sitio y salía «Minigra…». La
              // 0.89.4 lo encoge en vez de cortarlo; encogido, pero legible.
              final nombre = find.text(j.nombre);
              final n = tester.renderObject<RenderParagraph>(nombre);
              expect(
                n.didExceedMaxLines,
                isFalse,
                reason: '«${j.nombre}» se corta',
              );
              final escala = tester.getRect(nombre).width / n.size.width;
              expect(
                escala,
                greaterThan(.85),
                reason: '«${j.nombre}» encogido a ${escala.toStringAsFixed(2)}',
              );
            }
            expect(find.text('Minigrama'), findsOneWidget);
          },
        );
      }
    }
  });
}
