import 'package:flutter_test/flutter_test.dart';
import 'package:nona/game/sudoku_board.dart';

/// **`kDetonated` vale 1, lo mismo que un cero, y su bit es el de la bandera.**
/// Eso costó dos fallos que encontró la diaria de @lrtb86 (4-12-2026):
///
/// - pisar una mina les quitaba la bandera a las minas de al lado;
/// - el % descubierto no contaba los ceros (66 % con 53 de 54 abiertas), y
///   con ese % se puntúa por tramos la diaria sin terminar.
///
/// El tablero es esa diaria, tal cual del banco: tiene ceros y minas juntas.
void main() {
  const sol =
      '1129392122234321921393113424931193932211342211229322112923921122';
  const salida = 45; // fila 6, columna 6: un cero
  int at(int r, int c) => r * 8 + c;
  SudokuBoard tablero() => SudokuBoard.fromStrings(
    givens: '.' * 64,
    solution: sol,
    safeStart: salida,
  );

  test('pisar una mina no le quita la bandera a la mina de al lado', () {
    final b = tablero();
    b.reveal(salida);
    final marcada = at(2, 4), vecina = at(3, 4); // dos minas juntas
    b.toggleFlag(marcada);
    expect(b.reveal(vecina), isTrue, reason: 'es una mina');
    expect(b.isFlagged(marcada), isTrue);
    expect(b.remainingMines, 10 - 1 - 1);
  });

  test('junto a un cero, la bandera (mal puesta por fuerza) se va y la '
      'cascada abre la casilla', () {
    // Esto se queda a propósito: es la otra cara del mismo bit (ver
    // `openCell` en `reveal`).
    final b = tablero();
    final malPuesta = at(6, 6); // segura, vecina de la salida
    b.toggleFlag(malPuesta);
    b.reveal(salida);
    expect(b.isFlagged(malPuesta), isFalse);
    expect(b.isRevealed(malPuesta), isTrue);
  });

  test('el % descubierto cuenta los ceros', () {
    final b = tablero();
    b.reveal(salida);
    final abiertas = [
      for (var i = 0; i < 64; i++)
        if (sol[i] != '9' && b.isRevealed(i)) i,
    ];
    expect(abiertas.where((i) => sol[i] == '1'), isNotEmpty);
    expect(b.revealedSafeCount, abiertas.length);
    expect(b.completionPercent, abiertas.length * 100 ~/ 54);
  });

  test(
    'la partida de @lrtb86: 53 de 54 seguras abiertas, y una mina, es 98 %',
    () {
      final b = tablero();
      b.reveal(salida);
      b.reveal(at(2, 0)); // la mina que pisó
      for (var i = 0; i < 64; i++) {
        if (sol[i] != '9' && i != at(7, 7)) b.reveal(i);
      }
      expect(b.revealedSafeCount, 53);
      expect(b.completionPercent, 98);
      expect(b.isComplete, isFalse, reason: 'falta la esquina');

      b.reveal(at(7, 7));
      expect(b.isComplete, isTrue);
      expect(b.completionPercent, 100);
    },
  );
}
