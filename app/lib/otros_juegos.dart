import 'package:juegos_senda/juegos_senda.dart' show SendaJuegoDeLaFamilia;

/// **Los otros Juegos Senda que Buscaminas anuncia** en Más, con sus iconos en
/// `assets/juegos/` (a 192 px: se decodifican en cada apertura de Más).
///
/// **Uno que solo ha salido en Android** va sin [SendaJuegoDeLaFamilia.tiendaIos],
/// y en un iPhone no se enseña ([otrosJuegosPara]). Su `tiendaIos` se pone el
/// día que sale en el App Store, no antes: la ficha existe mientras Apple lo
/// revisa, y abrirla entonces no deja descargarlo.
const List<SendaJuegoDeLaFamilia> kOtrosJuegosDeNona = [
  SendaJuegoDeLaFamilia(
    id: 'cinco',
    nombre: 'CINCO',
    lema: {'es': 'La palabra del día', 'en': 'The daily word game'},
    icono: 'assets/juegos/cinco.png',
    paqueteAndroid: 'com.cincoapp.cinco',
    tiendaIos: 'https://apps.apple.com/app/id6800007080',
  ),
  SendaJuegoDeLaFamilia(
    id: 'nona',
    nombre: 'Nona',
    lema: {'es': 'El sudoku del día', 'en': 'The daily sudoku'},
    icono: 'assets/juegos/nona.png',
    paqueteAndroid: 'com.nonaapp.nona',
    tiendaIos: 'https://apps.apple.com/app/id6802670347',
  ),
  // Minigrama: en Play desde el ~7-12-2026; en el App Store, todavía no.
  //
  // **Sin `tiendaIos` A PROPÓSITO**: su ID ya existe (6807141830, en su
  // `GameConfig`) pero la ficha no es pública. El día que salga basta poner
  // `tiendaIos: 'https://apps.apple.com/app/id6807141830'` y sacar build.
  //
  // `id` es su gameId, `crucimini`, y el paquete de Android también: es el
  // nombre con el que se publicó, y ya no se puede cambiar.
  //
  // El lema en inglés dice que es en español, como en Nona: es un crucigrama
  // SOLO en español, y quien tiene Minesweeper en inglés tiene que saberlo
  // antes de descargarlo.
  //
  // El icono es el NUEVO («MINI» en 2×2, su build 26, 7-12-2026), reducido a
  // 192 desde `Minigrama/store/icon/store-assets/minigrama-icon-ios-1024-noalpha.png`.
  // El de antes («MINI/GRAMA» en 5×2) tiene el mismo tamaño y ninguna prueba
  // lo distingue: si Minigrama vuelve a cambiar de icono, hay que copiarlo otra
  // vez.
  SendaJuegoDeLaFamilia(
    id: 'crucimini',
    nombre: 'Minigrama',
    lema: {'es': 'Crucigrama del día', 'en': 'Daily crossword in Spanish'},
    icono: 'assets/juegos/minigrama.png',
    paqueteAndroid: 'com.sendallc.crucimini',
  ),
  // El Colgado: en Play el 10-12-2026 (su ficha ya es pública); en el App
  // Store todavía no (`apps.apple.com/app/id6841481895` da 404 ese día).
  //
  // **Sin `tiendaIos`**, por lo mismo que Minigrama. El día que salga:
  // `tiendaIos: 'https://apps.apple.com/app/id6841481895'` y sacar build.
  //
  // El lema es el de su nombre de tienda («El Colgado - Ahorcado del día»), y
  // sin artículo, como el de Minigrama. Es solo en español, así que en inglés
  // lo dice, igual que Minigrama.
  //
  // El icono, el de su ficha (`El Colgado/store/icons/store-1024-cuadrado.png`,
  // el mismo que su icono de iOS) reducido a 192.
  SendaJuegoDeLaFamilia(
    id: 'elcolgado',
    nombre: 'El Colgado',
    lema: {'es': 'Ahorcado del día', 'en': 'Daily hangman in Spanish'},
    icono: 'assets/juegos/elcolgado.png',
    paqueteAndroid: 'com.sendallc.elcolgado',
  ),
];

/// Los de [kOtrosJuegosDeNona] que se pueden descargar en este teléfono: en un
/// iPhone, solo los que ya están en el App Store.
///
/// Sin esto, el paquete pinta igual la fila de uno sin `tiendaIos`, pero sin
/// «Descargar» y sin poder tocarla: anunciaría en un iPhone un juego que ahí no
/// se puede bajar.
List<SendaJuegoDeLaFamilia> otrosJuegosPara({required bool ios}) => [
  for (final j in kOtrosJuegosDeNona)
    if (!ios || j.tiendaIos != null) j,
];
