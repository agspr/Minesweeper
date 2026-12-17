import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nona/game/daily_bank.dart';
import 'package:nona/game/daily_controller.dart';
import 'package:nona/game/difficulty.dart';
import 'package:nona/game/generator.dart';
import 'package:nona/game/practice_controller.dart';
import 'package:nona/services/haptics.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Un fallo vibra; lo demás, no.
///
/// Se mide en el canal de plataforma, que es donde acaba `HapticFeedback`: así
/// la prueba ve la vibración de verdad que se pidió al sistema y no un
/// contador propio que podría quedarse desconectado de ella. Y se comprueba
/// en los DOS controladores, porque cada uno decide por su cuenta cuándo
/// llamar: que el diario vibre no dice nada del modo práctica.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final vibraciones = <String>[];

  setUp(() {
    vibraciones.clear();
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            // Los golpes cortos llegan con su tipo como argumento
            // ('HapticFeedbackType.lightImpact'...); la vibración larga de
            // `vibrate()` llega SIN argumento. Ese vacío es su firma.
            vibraciones.add(call.arguments as String? ?? 'larga');
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  /// Solo la vibración LARGA cuenta como fallo; los golpes cortos son de otras
  /// cosas y no deben colarse aquí.
  int fallos() => vibraciones.where((v) => v == 'larga').length;

  /// El tic corto de la selección. Es una primitiva DISTINTA del golpe de los
  /// botones, así que contarlos por separado prueba que no se han mezclado.
  int clics() =>
      vibraciones.where((v) => v == 'HapticFeedbackType.selectionClick').length;

  /// El patrón de error del sistema. Solo se pide en iOS: ver NonaHaptics.mistake.
  int erroresDeSistema() => vibraciones
      .where((v) => v == 'HapticFeedbackType.errorNotification')
      .length;

  int primeraVacia(List<int> givens) => givens.indexWhere((v) => v == 0);
  int otro(int right) => right == 9 ? 1 : right + 1;

  group('modo práctica', () {
    Future<PracticeController> make() async {
      final c = PracticeController(await SharedPreferences.getInstance());
      await c.load();
      return c;
    }

    test('un dígito equivocado vibra largo, una vez', () async {
      final c = await make();
      final cell = primeraVacia(c.board!.givens);
      c.select(cell);
      c.tapDigit(otro(c.board!.solution[cell]));
      expect(fallos(), 1);
    });

    test('un dígito correcto no vibra', () async {
      final c = await make();
      final cell = primeraVacia(c.board!.givens);
      c.select(cell);
      c.tapDigit(c.board!.solution[cell]);
      expect(fallos(), 0);
    });

    test(
      'repetir el mismo fallo no vuelve a vibrar: no vuelve a contar',
      () async {
        // `place` no penaliza dos veces la misma tecla, y la vibración va con
        // la penalización, no con la pulsación.
        final c = await make();
        final cell = primeraVacia(c.board!.givens);
        c.select(cell);
        final wrong = otro(c.board!.solution[cell]);
        c.tapDigit(wrong);
        c.tapDigit(wrong);
        expect(c.board!.mistakes, 1);
        expect(fallos(), 1);
      },
    );

    test('mover la selección da un tic corto, no el zumbido largo', () async {
      final c = await make();
      final a = primeraVacia(c.board!.givens);
      final b = c.board!.givens.indexWhere((v) => v == 0, a + 1);
      c.select(a);
      c.select(b);
      expect(clics(), 2);
      expect(fallos(), 0);
    });

    test('re-tocar la casilla ya seleccionada no vibra', () async {
      // El tic dice "te has movido". Repetirlo sin moverse lo convertiría en
      // ruido, y además delataría que `select` está repintando de más.
      final c = await make();
      final cell = primeraVacia(c.board!.givens);
      c.select(cell);
      c.select(cell);
      c.select(cell);
      expect(clics(), 1);
    });

    test('una pista NO vibra: la rellena la app, no el dedo', () async {
      final c = await make();
      c.hint();
      expect(clics(), 0);
      expect(fallos(), 0);
    });

    test('deshacer, borrar y notas nunca dan el zumbido largo', () async {
      // Solo un dígito equivocado puede producirlo, y estos caminos no pasan
      // por `place`. Si alguien colgara la vibración del widget en vez de del
      // resultado de la jugada, esto lo cazaría.
      final c = await make();
      final cell = primeraVacia(c.board!.givens);
      c.select(cell);
      c.tapDigit(otro(c.board!.solution[cell]));
      final antes = fallos();

      c.undo();
      c.erase();
      c.toggleNotesMode();
      c.tapDigit(3); // ahora es una anotación
      expect(fallos(), antes);
    });

    test(
      'anotar un dígito equivocado no vibra: una nota no es un fallo',
      () async {
        final c = await make();
        final cell = primeraVacia(c.board!.givens);
        c.select(cell);
        c.toggleNotesMode();
        c.tapDigit(otro(c.board!.solution[cell]));
        expect(fallos(), 0);
      },
    );
  });

  group('diario', () {
    final lunes = generate(seed: 1, target: Difficulty.easy)!;

    setUp(() {
      DailyBank.debugClear();
      DailyBank.debugSeedYear(2026, {
        '2026-08-17': {
          'givens': lunes.givens,
          'solution': lunes.solution,
          'difficulty': 'easy',
          'clues': lunes.clueCount,
        },
      });
    });

    Future<DailyController> make() async {
      final c = DailyController(
        await SharedPreferences.getInstance(),
        clock: () => DateTime(2026, 8, 17, 9, 0),
      );
      await c.load();
      return c;
    }

    test('un dígito equivocado vibra largo, una vez', () async {
      final c = await make();
      final cell = primeraVacia(c.board!.givens);
      c.select(cell);
      c.tapDigit(otro(c.board!.solution[cell]));
      expect(c.board!.mistakes, 1);
      expect(fallos(), 1);
    });

    test('un dígito correcto no vibra', () async {
      final c = await make();
      final cell = primeraVacia(c.board!.givens);
      c.select(cell);
      c.tapDigit(c.board!.solution[cell]);
      expect(fallos(), 0);
    });

    // Los dos controladores deciden por su cuenta cuándo vibrar, así que lo de
    // la selección hay que medirlo en LOS DOS: que el modo práctica respete el
    // guardia no dice nada de la diaria. (Lo dice la experiencia: probarlo solo
    // en práctica dejaba pasar quitarle el guardia a la diaria.)
    test('mover la selección da un tic; re-tocarla, ninguno', () async {
      final c = await make();
      final a = primeraVacia(c.board!.givens);
      final b = c.board!.givens.indexWhere((v) => v == 0, a + 1);
      c.select(a);
      c.select(a);
      c.select(b);
      expect(clics(), 2);
      expect(fallos(), 0);
    });
  });

  /// El fallo en iOS pide ADEMÁS el patrón de error del sistema.
  ///
  /// Va en su propio grupo porque hace falta mentirle a `defaultTargetPlatform`:
  /// en `flutter_test` vale `android`, así que la rama de iOS no la recorre
  /// ninguna de las pruebas de arriba. Sin esto, media `mistake()` no se
  /// ejecutaría nunca en toda la suite y podría borrarse sin poner nada rojo.
  group('en iOS', () {
    setUp(() {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    });
    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
    });

    test('un dígito equivocado pide el patrón de error Y el zumbido', () async {
      // Los dos, y por caminos distintos del sistema: `errorNotification` es
      // UIKit —la misma ruta por la que ya se sienten las teclas— y `vibrate`
      // es el motor de alerta. Si una está muda, queda la otra.
      final c = PracticeController(await SharedPreferences.getInstance());
      await c.load();
      final cell = primeraVacia(c.board!.givens);
      c.select(cell);
      c.tapDigit(otro(c.board!.solution[cell]));

      expect(erroresDeSistema(), 1);
      expect(fallos(), 1);
    });

    test('un dígito correcto no pide ninguno de los dos', () async {
      final c = PracticeController(await SharedPreferences.getInstance());
      await c.load();
      final cell = primeraVacia(c.board!.givens);
      c.select(cell);
      c.tapDigit(c.board!.solution[cell]);

      expect(erroresDeSistema(), 0);
      expect(fallos(), 0);
    });

    test('mover la selección no pide el patrón de error', () async {
      // El tic de selección se dispara al pasear el dedo por el tablero. Si el
      // patrón de error se colara ahí, jugar sería insoportable.
      final c = PracticeController(await SharedPreferences.getInstance());
      await c.load();
      final a = primeraVacia(c.board!.givens);
      final b = c.board!.givens.indexWhere((v) => v == 0, a + 1);
      c.select(a);
      c.select(b);

      expect(erroresDeSistema(), 0);
    });
  });

  group('en Android', () {
    setUp(() {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
    });
    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
    });

    test(
      'el zumbido de siempre, y DETRÁS el patrón de error (17-12-2026)',
      () async {
        // Hasta el 17-12-2026 aquí se pedía solo `vibrate`. Desde que la
        // bandera da ese mismo golpe (`NonaHaptics.flag`), el fallo lleva
        // además `errorNotification` (REJECT, el doble golpe de AOSP). Va
        // DETRÁS porque en Android la vibración nueva corta la que suena; y
        // `vibrate` no se quita porque REJECT solo existe desde API 30: por
        // debajo, es lo único que suena.
        final c = PracticeController(await SharedPreferences.getInstance());
        await c.load();
        final cell = primeraVacia(c.board!.givens);
        c.select(cell);
        vibraciones.clear();
        c.tapDigit(otro(c.board!.solution[cell]));

        expect(erroresDeSistema(), 1);
        expect(fallos(), 1, reason: 'el zumbido de siempre no se quita');
        expect(
          vibraciones.indexOf('larga'),
          lessThan(vibraciones.indexOf('HapticFeedbackType.errorNotification')),
          reason: 'delante, el golpe pesado cortaría el doble',
        );
      },
    );
  });

  /// **Un teléfono que rechaza la vibración no llena Sentry** (7-12-2026). Un
  /// Redmi con HyperOS mete el toque por `Vibrator.vibrate` dentro del proceso
  /// de la app y, sin el permiso VIBRATE, lo rechaza; en Dart llega como
  /// `PlatformException`. En CINCO fueron ~340 errores sin capturar en 20
  /// minutos (CINCO-2Z). Aquí la plataforma dice que no a todas.
  group('vibración rechazada', () {
    setUp(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'HapticFeedback.vibrate') {
              vibraciones.add(call.arguments as String? ?? 'larga');
              throw PlatformException(
                code: 'error',
                message:
                    'vibrate: Neither user 10259 nor current process has '
                    'android.permission.VIBRATE.',
              );
            }
            return null;
          });
    });
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    // Control: pedida a pelo, sin pasar por NonaHaptics, este simulacro SÍ hace
    // fallar la vibración. Si dejara de hacerlo, la prueba de abajo pasaría
    // sin probar nada.
    test('el rechazo simulado llega a Dart como PlatformException', () async {
      await expectLater(
        HapticFeedback.vibrate(),
        throwsA(isA<PlatformException>()),
      );
    });

    test('ninguna vibración deja escapar el rechazo', () async {
      // En iOS, para que `mistake` pida también `errorNotification`: así
      // pasan por aquí las cuatro llamadas que existen.
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      NonaHaptics.tap();
      NonaHaptics.select();
      NonaHaptics.mistake();
      // Un rechazo que se escapara haría caer esta prueba como error sin
      // capturar.
      await Future<void>.delayed(const Duration(milliseconds: 50));

      // Y se pidieron todas: tragarse el rechazo no cuesta ningún toque en un
      // teléfono que sí vibra.
      expect(vibraciones, [
        'HapticFeedbackType.lightImpact',
        'HapticFeedbackType.selectionClick',
        'HapticFeedbackType.errorNotification',
        'larga',
      ]);
    });
  });
}
