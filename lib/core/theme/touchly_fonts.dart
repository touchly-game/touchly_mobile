/// Polices Touchly : celles des cartes question imprimées (dernière version).
/// Licences : lib/assets/fonts/OFL.txt et LuckiestGuy-LICENSE.txt.
///
/// - [body]    : Fredoka, texte courant de toute l'appli (police par défaut).
/// - [card]    : Montserrat ExtraBold, le texte des cartes imprimées :
///               questions, réponses, titres de pages et de sections.
///               Moins épaisse que l'ancienne police des cartes.
/// - [display] : Luckiest Guy, le titre « Question 1 » des cartes imprimées
///               et du site : boutons, étiquettes, gros chiffres.
///
/// Montserrat est livrée en 600, 700 et 800 : une graisse plus forte
/// demandée reste en 800. Luckiest Guy n'existe qu'en une graisse :
/// ne pas lui demander de fontWeight.
class TouchlyFonts {
  TouchlyFonts._();

  static const body = 'Fredoka';
  static const card = 'Montserrat';
  static const display = 'LuckiestGuy';
}
