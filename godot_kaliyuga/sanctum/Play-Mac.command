#!/bin/bash
# Minimal Mac build of Sun Court. Downloads source and the five GLBs at one fixed revision.
set -euo pipefail
revision=1056b45445deb77f68b96d199aa06ef405315386
root="https://raw.githubusercontent.com/akshat92008/kaalyuga/$revision/godot_kaliyuga"
godot=""
for path in "/Applications/Godot.app" "$HOME/Applications/Godot.app" "$HOME/Downloads/Godot.app"; do
    if [ -x "$path/Contents/MacOS/Godot" ]; then
        godot="$path/Contents/MacOS/Godot"
        break
    fi
done
if [ -z "$godot" ]; then
    echo "Godot 4.8 is required in Applications or Downloads."
    exit 1
fi
folder=$(mktemp -d "$HOME/Downloads/SunCourt.XXXXXXXX")
echo "Project folder: $folder"
cd "$folder"
mkdir -p assets/models sanctum
fetch() {
    echo "Getting $1"
    curl --fail --show-error --silent --location --retry 3 --proto '=https' "$root/$1" -o "$1"
}
fetch project.godot
# The standalone package omits all campaign autoloads.
awk '/^\[autoload\]/{skip=1; next} /^\[/{skip=0} !skip{print}' project.godot > demo.cfg
mv demo.cfg project.godot
for name in rudra_hero parashu_weapon enemy_ghoul enemy_ironmaw_gladiator enemy_bloodmaw_brute; do
    fetch "assets/models/$name.glb"
    if [ "$(head -c 4 "assets/models/$name.glb")" != "glTF" ]; then
        echo "Unexpected file for $name. Stopping before import."
        exit 1
    fi
done
for file in Sanctum.tscn encounter.gd hud.gd court.gd fighter.gd sound.gd trail.gd fire.gdshader atmosphere.gdshader ink.gdshader stone.gdshader; do
    fetch "sanctum/$file"
done
"$godot" --headless --path "$folder" --import
exec "$godot" --path "$folder"
