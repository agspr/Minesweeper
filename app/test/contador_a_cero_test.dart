import 'package:flutter_test/flutter_test.dart';
import 'package:nona/game/daily_bank.dart';
import 'package:nona/game/daily_controller.dart';
import 'package:nona/game/practice_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// **Contador a cero y la partida sigue: se gana abriendo, no marcando.**
/// Ver `_avisarSiNoQuedanMinas` en los controladores. El tablero es la diaria
/// del 4-12-2026, la de @lrtb86, tal cual del banco.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const sol =
      '1129392122234321921393113424931193932211342211229322112923921122';
  const salida = 45;
  int at(int r, int c) => r * 8 + c;
  final minas = [
    for (var i = 0; i < 64; i++)
      if (sol[i] == '9') i,
  ];

  setUp(() {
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
  });

  Future<DailyController> diaria() async {
    final c = DailyController(
      await SharedPreferences.getInstance(),
      clock: () => DateTime(2026, 12, 4, 12, 2),
    );
    await c.load();
    c.tapCellOnBoard(salida);
    return c;
  }

  test('avisa con la bandera que deja el contador a cero, no antes', () async {
    final c = await diaria();
    for (final m in minas.take(9)) {
      c.longPressCellOnBoard(m);
    }
    expect(c.board!.remainingMines, 1);
    expect(c.avisosDeContadorACero.value, 0);

    c.longPressCellOnBoard(minas.last);
    expect(c.board!.remainingMines, 0);
    expect(c.isFinished, isFalse, reason: 'quedan seguras por abrir');
    expect(c.avisosDeContadorACero.value, 1);
  });

  test('quitar una bandera no avisa; ponerla otra vez, sí', () async {
    final c = await diaria();
    for (final m in minas) {
      c.longPressCellOnBoard(m);
    }
    c.longPressCellOnBoard(minas.first); // la quita
    expect(c.avisosDeContadorACero.value, 1);
    c.longPressCellOnBoard(minas.first); // la vuelve a poner
    expect(c.avisosDeContadorACero.value, 2);
  });

  test(
    'con el contador ya a cero, otra bandera (mal puesta) también avisa',
    () async {
      // Va por la CUENTA, no por si las banderas están bien: si no, el aviso
      // diría cuáles son minas.
      final c = await diaria();
      for (final m in minas) {
        c.longPressCellOnBoard(m);
      }
      final segura = List.generate(
        64,
        (i) => i,
      ).firstWhere((i) => sol[i] != '9' && !c.board!.isRevealed(i));
      c.longPressCellOnBoard(segura);
      expect(c.avisosDeContadorACero.value, 2);

      // Y quitarla deja el contador en cero, pero quitar no es poner.
      c.longPressCellOnBoard(segura);
      expect(c.board!.remainingMines, 0);
      expect(c.avisosDeContadorACero.value, 2);
    },
  );

  test(
    'la partida de @lrtb86: la última bandera avisa, y la esquina gana',
    () async {
      final c = await diaria();
      for (final (r, k) in [
        (0, 3),
        (0, 5),
        (2, 4),
        (3, 4),
        (4, 0),
        (4, 2),
        (6, 0),
        (7, 2),
      ]) {
        c.longPressCellOnBoard(at(r, k));
      }
      c.tapCellOnBoard(at(2, 0)); // la mina que pisó
      for (var i = 0; i < 64; i++) {
        if (sol[i] != '9' && i != at(7, 7) && !c.board!.isRevealed(i)) {
          c.tapCellOnBoard(i);
        }
      }
      expect(c.board!.remainingMines, 1);
      expect(c.avisosDeContadorACero.value, 0);

      c.longPressCellOnBoard(at(6, 7)); // la última mina
      expect(c.avisosDeContadorACero.value, 1);
      c.tapCellOnBoard(at(7, 7)); // la esquina, segura
      expect(c.isComplete, isTrue);
    },
  );

  test('avisa DESPUÉS de repintar: repintar esconde los avisos', () async {
    final c = await diaria();
    for (final m in minas.take(9)) {
      c.longPressCellOnBoard(m);
    }
    final orden = <String>[];
    c.addListener(() => orden.add('repinta'));
    c.avisosDeContadorACero.addListener(() => orden.add('aviso'));
    c.longPressCellOnBoard(minas.last);
    expect(orden, ['repinta', 'aviso']);
  });

  test('en la práctica, lo mismo', () async {
    final c = PracticeController(await SharedPreferences.getInstance());
    await c.load();
    final b = c.board!;
    c.tapCellOnBoard(b.safeStart);
    final suyas = [
      for (var i = 0; i < b.boardCellCount; i++)
        if (b.isMine(i)) i,
    ];
    for (final m in suyas.take(suyas.length - 1)) {
      c.longPressCellOnBoard(m);
    }
    expect(c.avisosDeContadorACero.value, 0);
    c.longPressCellOnBoard(suyas.last);
    expect(c.isFinished, isFalse);
    expect(c.avisosDeContadorACero.value, 1);
  });
}
