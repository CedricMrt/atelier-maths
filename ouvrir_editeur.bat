@echo off
REM Ouvre Numéria dans l'éditeur Godot (sans lancer le jeu). Lance ensuite le jeu avec F5.
REM Adapte GODOT si l'exécutable est ailleurs.
set GODOT=godot
%GODOT% --editor --path "%~dp0"
