import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nona/game/difficulty.dart';
import 'package:nona/game/grid.dart';
import 'package:nona/game/practice_controller.dart';
import 'package:nona/screens/practice_screen.dart';
import 'package:nona/services/theme_controller.dart';
import 'package:nona/widgets/numpad.dart';
import 'package:nona/widgets/sudoku_board_view.dart';

import 'helpers.dart';

import 'package:shared_preferences/shared_preferences.dart';

/// Los botones de "Pista" y "Otro puzle" no reaccionaban en el simulador aunque
/// `PracticeController.hint()` pasaba sus pruebas: el fallo estaba en la
/// pantalla, no en la lógica, y solo lo caza pulsar los botones de verdad.
///
/// Nota sobre `runAsync`: `testWidgets` corre en una zona de tiempo FALSO, y
/// `compute()` levanta un isolate real cuyo resultado llega por el bucle de
/// eventos de verdad. Sin `runAsync`, generar un puzle no termina nunca y la
/// prueba se cuelga —pasó, y cuesta un rato entenderlo—.
String _labelDe(Difficulty d) => switch (d) {
  Difficulty.easy => 'Fácil',
  Difficulty.medium => 'Medio',
  Difficulty.hard => 'Difícil',
};

void main() {
  ThemeController? theme;
  int salidas = 0;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    salidas = 0;
    theme = ThemeController(await SharedPreferences.getInstance());
  });

  Widget wrap(PracticeController c) => testApp(
    PracticeScreen(controller: c, theme: theme!, onExit: () => salidas++),
  );

  Future<PracticeController> loadedIn(WidgetTester tester) async {
    late PracticeController c;
    await tester.runAsync(() async {
      c = PracticeController(await SharedPreferences.getInstance());
      await c.load();
    });
    return c;
  }

  /// El modo libre abre AHORA en la pantalla de nivel, así que todo lo que
  /// pruebe el tablero tiene que pasar por ahí primero. Se elige el mismo nivel
  /// que ya estaba: `setDifficulty` corta en seco y no regenera, así que el
  /// puzle que cargó `loadedIn` sigue intacto y la prueba no depende de un
  /// isolate.
  Future<void> entrarAlTablero(
    WidgetTester tester,
    PracticeController c,
  ) async {
    expect(
      find.textContaining('dificultad'),
      findsOneWidget,
      reason: 'el modo libre debe abrir en la pantalla de nivel',
    );
    await tester.tap(find.text(_labelDe(c.difficulty)));
    await tester.pump();
  }

  /// ¿Se VE el aviso? Su texto está siempre en el árbol —`AvisoFlotante` solo
  /// lo desliza y lo apaga—, así que encontrarlo no prueba que haya salido.
  bool aLaVista(WidgetTester tester, String texto) =>
      tester
          .widget<AnimatedOpacity>(
            find
                .ancestor(
                  of: find.textContaining(texto),
                  matching: find.byType(AnimatedOpacity),
                )
                .first,
          )
          .opacity ==
      1;

  void sized(WidgetTester tester) {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('cambiar entre Senda y Clásico responde al toque en la pantalla de nivel', (
    tester,
  ) async {
    sized(tester);
    final c = await loadedIn(tester);

    await tester.pumpWidget(wrap(c));
    await tester.pump();

    expect(c.gameMode, PracticeGameMode.senda);
    await tester.tap(find.text('Clásico (1 vida)'));
    await tester.pump();
    expect(c.gameMode, PracticeGameMode.classic);

    await tester.tap(find.text('Senda (3 vidas)'));
    await tester.pump();
    expect(c.gameMode, PracticeGameMode.senda);
  });

  testWidgets('mientras se juega NO hay pastillas de control ni numpad bajo el tablero', (
    tester,
  ) async {
    sized(tester);
    final c = await loadedIn(tester);

    await tester.pumpWidget(wrap(c));
    await tester.pump();
    await entrarAlTablero(tester, c);

    expect(find.byType(Numpad), findsNothing);
    expect(find.text('Pista'), findsNothing);
    expect(find.text('Cavar'), findsNothing);
    expect(find.text('Marcar'), findsNothing);
    expect(find.text('Seguir jugando'), findsNothing);
    expect(find.text('Menú principal'), findsNothing);
  });

  testWidgets('al resolver salen "Seguir jugando" y "Menú principal"', (
    tester,
  ) async {
    sized(tester);
    final c = await loadedIn(tester);

    await tester.pumpWidget(wrap(c));
    await tester.pump();
    await entrarAlTablero(tester, c);

    // Se resuelve el tablero de golpe.
    for (var i = 0; i < cellCount; i++) {
      c.board!.entries[i] = c.board!.solution[i];
    }
    await tester.pumpWidget(wrap(c));
    await tester.pump();

    expect(c.isComplete, isTrue);
    expect(find.text('Seguir jugando'), findsOneWidget);
    expect(find.text('Menú principal'), findsOneWidget);
  });

  testWidgets('"Menú principal" del final vuelve al menú', (tester) async {
    sized(tester);
    final c = await loadedIn(tester);

    await tester.pumpWidget(wrap(c));
    await tester.pump();
    await entrarAlTablero(tester, c);
    for (var i = 0; i < cellCount; i++) {
      c.board!.entries[i] = c.board!.solution[i];
    }
    await tester.pumpWidget(wrap(c));
    await tester.pump();

    await tester.tap(find.text('Menú principal'));
    await tester.pump();
    expect(salidas, 1);
  });

  testWidgets('la pulsación larga alterna la bandera en una casilla oculta', (
    tester,
  ) async {
    sized(tester);
    final c = await loadedIn(tester);

    await tester.pumpWidget(wrap(c));
    await tester.pump();
    await entrarAlTablero(tester, c);

    // Antes de abrir la salida no se marca nada (salida_obligada_test.dart).
    c.tapCellOnBoard(c.board!.safeStart);
    await tester.pump();
    final b = c.board!;
    final oculta = List.generate(
      b.boardCellCount,
      (i) => i,
    ).firstWhere((i) => !b.isRevealed(i));

    expect(b.isFlagged(oculta), isFalse);
    c.longPressCellOnBoard(oculta);
    await tester.pump();
    expect(b.isFlagged(oculta), isTrue);

    c.longPressCellOnBoard(oculta);
    await tester.pump();
    expect(b.isFlagged(oculta), isFalse);
  });

  testWidgets('tocar otra casilla antes de la salida lo dice en pantalla', (
    tester,
  ) async {
    sized(tester);
    final c = await loadedIn(tester);

    await tester.pumpWidget(wrap(c));
    await tester.pump();
    await entrarAlTablero(tester, c);

    const aviso = 'Empieza por la casilla marcada';
    c.tapCellOnBoard(0); // la salida va siempre en el interior
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(aLaVista(tester, aviso), isTrue);
    expect(c.board!.isRevealed(0), isFalse);

    // Se va solo, y abrir la salida no lo vuelve a sacar.
    await tester.pump(const Duration(seconds: 3));
    c.tapCellOnBoard(c.board!.safeStart);
    await tester.pump(const Duration(milliseconds: 300));
    expect(c.board!.isRevealed(c.board!.safeStart), isTrue);
    expect(c.avisosDeSalida.value, 1);
  });

  testWidgets('con el contador a cero y la partida sin ganar, lo dice en pantalla', (
    tester,
  ) async {
    sized(tester);
    final c = await loadedIn(tester);

    await tester.pumpWidget(wrap(c));
    await tester.pump();
    await entrarAlTablero(tester, c);

    final b = c.board!;
    c.tapCellOnBoard(b.safeStart);
    await tester.pump();
    const aviso = 'Ya no quedan minas por marcar';
    for (var i = 0; i < b.boardCellCount; i++) {
      if (b.isMine(i)) c.longPressCellOnBoard(i);
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(b.remainingMines, 0);
    expect(c.isFinished, isFalse);
    expect(aLaVista(tester, aviso), isTrue);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('la pantalla de nivel se ve al entrar, con los tres niveles', (
    tester,
  ) async {
    sized(tester);
    final c = await loadedIn(tester);

    await tester.pumpWidget(wrap(c));
    await tester.pump();

    // El tablero NO está todavía: primero se elige.
    expect(find.byType(SudokuBoardView), findsNothing);
    for (final n in ['Fácil', 'Medio', 'Difícil']) {
      expect(find.text(n), findsOneWidget, reason: n);
    }
    // Y cada uno dice QUÉ cambia: "Fácil" a secas no informa de nada.
    expect(find.textContaining('pistas'), findsWidgets);
  });

  testWidgets('elegir el MISMO nivel no tira el puzle a medias', (
    tester,
  ) async {
    // Es la promesa de la pantalla: entrar, elegir igual y seguir donde
    // estabas. Si `setDifficulty` dejara de cortar en seco, esto se rompe y
    // quien entre a mirar el nivel perdería la partida.
    sized(tester);
    final c = await loadedIn(tester);
    final antes = List<int>.from(c.board!.givens);

    await tester.pumpWidget(wrap(c));
    await tester.pump();
    await entrarAlTablero(tester, c);

    expect(c.generating, isFalse, reason: 'no debería regenerar nada');
    expect(c.board!.givens, antes, reason: 'el puzle cambió al elegir igual');
    expect(find.byType(SudokuBoardView), findsOneWidget);
  });

  testWidgets('la X de la pantalla de nivel vuelve al menú', (tester) async {
    sized(tester);
    final c = await loadedIn(tester);

    await tester.pumpWidget(wrap(c));
    await tester.pump();

    await tester.tap(find.byTooltip('Menú principal'));
    await tester.pump();
    expect(
      salidas,
      1,
      reason: 'sin esto, la pantalla de nivel no tiene salida',
    );
  });

  testWidgets('la X vuelve al menú', (tester) async {
    sized(tester);
    final c = await loadedIn(tester);

    await tester.pumpWidget(wrap(c));
    await tester.pump();
    await entrarAlTablero(tester, c);

    await tester.tap(find.byTooltip('Menú principal'));
    await tester.pump();
    expect(salidas, 1, reason: 'la X no llegó al armazón');
  });

  testWidgets('tocar una pista con sus minas marcadas ejecuta el acorde automáticamente', (
    tester,
  ) async {
    sized(tester);
    final c = await loadedIn(tester);

    await tester.pumpWidget(wrap(c));
    await tester.pump();
    await entrarAlTablero(tester, c);

    final b = c.board!;
    // Encontrar una casilla segura con pista > 0
    var clueCell = -1;
    for (var i = 0; i < b.boardCellCount; i++) {
      if (!b.isMine(i)) {
        b.reveal(i);
        if (b.clueAt(i) > 0) {
          clueCell = i;
          break;
        }
      }
    }
    expect(clueCell, greaterThanOrEqualTo(0));

    // Abanderar las minas vecinas
    final clue = b.clueAt(clueCell);
    var flagsPlaced = 0;
    for (final n in b.neighborsOf(clueCell)) {
      if (b.isMine(n) && flagsPlaced < clue) {
        b.toggleFlag(n);
        flagsPlaced++;
      }
    }
    expect(flagsPlaced, clue);

    // Al tocar la casilla de la pista, se ejecuta el acorde y se descubren
    // todas las demás vecinas seguras sin necesidad de tocar una a una.
    c.tapCellOnBoard(clueCell);
    await tester.pump();

    for (final n in b.neighborsOf(clueCell)) {
      if (!b.isMine(n)) {
        expect(b.isRevealed(n), isTrue, reason: 'la vecina segura $n debió ser descubierta por el acorde');
      }
    }
  });
}
