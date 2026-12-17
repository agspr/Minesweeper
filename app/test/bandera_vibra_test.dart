import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nona/game/daily_bank.dart';
import 'package:nona/game/daily_controller.dart';
import 'package:nona/game/practice_controller.dart';
import 'package:nona/game/sudoku_board.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// **La bandera se siente** (17-12-2026): un jugador de iPhone la notaba
/// demasiado floja. Ver `NonaHaptics.flag`.
///
/// Se mide en el canal de plataforma, como `haptics_test.dart`, y en los DOS
/// controladores y por los DOS caminos —modo Bandera y pulsación larga—,
/// porque cada uno llama por su cuenta: antes la pulsación larga daba el tic
/// de selección y el modo Bandera el golpe de cavar, y arreglar uno no dice
/// nada del otro.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final vibraciones = <String>[];
  int cuantas(String tipo) =>
      vibraciones.where((v) => v == 'HapticFeedbackType.$tipo').length;

  // La diaria del 4-12-2026, tal cual del banco (la de `contador_a_cero_test`).
  const sol =
      '1129392122234321921393113424931193932211342211229322112923921122';
  const salida = 45;

  setUp(() {
    vibraciones.clear();
    SharedPreferences.setMockInitialValues({});
    DailyBank.debugClear();
    DailyBank.debugSeedYear(2026, {
      '2026-12-04': {
        'givens': '.' * 64,
        'solution': sol,
        'difficulty': 'easy',
        'clues': 0,
        'start': salida,
      },
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            vibraciones.add(call.arguments as String? ?? 'larga');
          }
          return null;
        });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  int tapada(SudokuBoard b) {
    for (var i = 0; i < b.boardCellCount; i++) {
      if (!b.isRevealed(i) && !b.isFlagged(i)) return i;
    }
    throw StateError('no queda ninguna casilla tapada');
  }

  /// Los dos controladores, con la salida ya abierta (antes de abrirla solo
  /// responde ella, y no deja poner banderas) y la cuenta de vibraciones a
  /// cero.
  final controladores = <String, Future<dynamic> Function()>{
    'diaria': () async {
      final c = DailyController(
        await SharedPreferences.getInstance(),
        clock: () => DateTime(2026, 12, 4, 12, 2),
      );
      await c.load();
      c.tapCellOnBoard(salida);
      vibraciones.clear();
      return c;
    },
    'práctica': () async {
      final c = PracticeController(await SharedPreferences.getInstance());
      await c.load();
      c.tapCellOnBoard(c.board!.safeStart);
      vibraciones.clear();
      return c;
    },
  };

  for (final MapEntry(key: nombre, value: crear) in controladores.entries) {
    group(nombre, () {
      group('en iOS', () {
        setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.iOS);

        test('la pulsación larga da el golpe fuerte, no el tic', () async {
          final c = await crear();
          final cell = tapada(c.board as SudokuBoard);
          c.longPressCellOnBoard(cell);

          expect((c.board as SudokuBoard).isFlagged(cell), isTrue);
          expect(cuantas('heavyImpact'), 1);
          expect(cuantas('selectionClick'), 0);
        });

        test('quitarla con la pulsación larga, igual', () async {
          final c = await crear();
          final cell = tapada(c.board as SudokuBoard);
          c.longPressCellOnBoard(cell);
          c.longPressCellOnBoard(cell);

          expect((c.board as SudokuBoard).isFlagged(cell), isFalse);
          expect(cuantas('heavyImpact'), 2);
        });

        test('el modo Bandera da el golpe fuerte; cavar, el ligero', () async {
          // Que se distingan al tacto es lo que deja notar, sin mirar, que se
          // está en el modo equivocado.
          final c = await crear();
          final b = c.board as SudokuBoard;
          c.setFlagMode(true);
          vibraciones.clear();
          final marcada = tapada(b);
          c.tapCellOnBoard(marcada);
          expect(b.isFlagged(marcada), isTrue);
          expect(cuantas('heavyImpact'), 1);
          expect(cuantas('lightImpact'), 0);

          c.setFlagMode(false);
          vibraciones.clear();
          // Una casilla segura: pisar una mina añadiría el patrón de fallo.
          final segura = List.generate(b.boardCellCount, (i) => i).firstWhere(
            (i) => !b.isRevealed(i) && !b.isFlagged(i) && !b.isMine(i),
          );
          c.tapCellOnBoard(segura);
          expect(cuantas('lightImpact'), 1);
          expect(cuantas('heavyImpact'), 0);
        });
      });

      group('en Android', () {
        setUp(
          () => debugDefaultTargetPlatformOverride = TargetPlatform.android,
        );

        test('la bandera da el golpe de los botones, no el fuerte', () async {
          // `heavyImpact` es `CONTEXT_CLICK` en Android, y en muchos teléfonos
          // se siente MÁS flojo: ver `NonaHaptics.flag`.
          final c = await crear();
          final cell = tapada(c.board as SudokuBoard);
          c.longPressCellOnBoard(cell);
          c.setFlagMode(true);
          c.tapCellOnBoard(tapada(c.board as SudokuBoard));

          expect(cuantas('lightImpact'), 2);
          expect(cuantas('heavyImpact'), 0);
          expect(cuantas('selectionClick'), 0);
        });
      });
    });
  }
}
