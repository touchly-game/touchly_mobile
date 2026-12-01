# Tester l'appli Touchly sur Mac 📱

## 1. Préparer le projet (la première fois seulement)

1. Ouvre l'app **Terminal** (Cmd + Espace, tape « Terminal »).
2. Tape `cd ` (avec un espace après), **glisse le dossier du projet** dans la fenêtre du Terminal, puis appuie sur **Entrée**.
3. Copie-colle cette ligne, puis appuie sur **Entrée** :

```bash
flutter pub get && cd ios && pod install && cd ..
```

Attends que ça se termine (quelques minutes). Tu peux ensuite fermer le Terminal.

## 2. Lancer l'appli dans Xcode

1. Dans le dossier du projet, ouvre **`ios`**, puis double-clique sur **`Runner.xcworkspace`** (le fichier blanc, pas le bleu `.xcodeproj`).
2. En haut de Xcode, à côté de « Runner », choisis un **iPhone** dans la liste (ex. *iPhone 16*).
3. Clique sur le bouton **▶** en haut à gauche.

Le simulateur s'ouvre et l'appli se lance. La première fois, ça peut prendre quelques minutes.

Pour arrêter : bouton **■** dans Xcode.

## Les fois suivantes

Ouvre `Runner.xcworkspace` et clique sur **▶**, c'est tout.

Si tu as reçu une nouvelle version du code, refais d'abord l'étape 1.

## Si ça ne marche pas

Refais l'étape 1 en remplaçant la ligne à copier par celle-ci :

```bash
flutter clean && flutter pub get && cd ios && pod install && cd ..
```

Puis relance avec **▶** dans Xcode.

## À savoir

- L'achat du pack de points ne fonctionne pas sur le simulateur (il faut un vrai iPhone). Tout le reste fonctionne.
- Pour entendre la voix qui lit les questions, monte le son du Mac.
