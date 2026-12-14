#!/bin/sh
# Ouvre Numéria dans l'éditeur Godot (sans lancer le jeu). Lance ensuite le jeu avec F5.
GODOT="${GODOT:-godot}"
exec "$GODOT" --editor --path "$(dirname "$0")"
