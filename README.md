# Numéria — l’aventure du calcul

Jeu de calcul mental pour les 6–11 ans, en français, sur Android et bureau.

## Lancer

1. Ouvrir `project.godot` avec **Godot 4.7.2**.
2. Le projet est en **1280 × 720 paysage**, rendu **GL Compatibility**.
3. Lancer la scène principale : `scenes/main.tscn`.

## Parcours

- écran de démarrage Numéria ;
- « Qui joue ? » : profils existants ou création d’un joueur (prénom + héros) ;
- carte du royaume : cinq zones, mana, étoiles ;
- combat : dix créatures puis le gardien de la zone ;
- pop-up « Zone libérée ! » après le gardien.

## Structure

- `scripts/autoload/profiles.gd` : profils, étoiles, mana, sauvegarde locale ;
- `scripts/data/` : héros, zones, objets ;
- `scripts/logic/` : générateur de calculs, rencontres, parcours de zone ;
- `scripts/screens/` : splash, qui joue, carte, combat ;
- `scripts/ui/` : composants d’interface et affichage 3D des héros ;
- `assets/backgrounds/` : fonds panoramiques des cinq zones ;
- `tests/` : tests de la logique.

## État

Le parcours de lancement, la création de profil, la carte et le combat Village sont jouables.
La boutique, les publicités, les dons et l’export APK restent à brancher.

## Lancer le projet

Le jeu ne se lance pas tout seul : ouvre le projet dans l'éditeur (liste des projets de Godot,
double-clic sur `project.godot`, ou `ouvrir_editeur.bat` / `ouvrir_editeur.sh`), laisse l'import
se terminer, puis appuie sur **F5** pour jouer.
