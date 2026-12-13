/// Polices Touchly (licence SIL OFL 1.1 — voir lib/assets/fonts/OFL.txt).
///
/// - [body]    : Fredoka, texte courant de toute l'appli (police par défaut).
/// - [card]    : Sniglet ExtraBold, la police des cartes du jeu physique :
///               questions, réponses, titres de pages et de sections.
/// - [display] : Lilita One, ronde et épaisse comme le logo : boutons,
///               étiquettes, gros chiffres.
///
/// Avec [card] ou [display], ne pas forcer de graisse > 800 : Flutter
/// ne doit pas « épaissir » artificiellement la police.
class TouchlyFonts {
  TouchlyFonts._();

  static const body = 'Fredoka';
  static const card = 'Sniglet';
  static const display = 'LilitaOne';
}
