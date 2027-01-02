#!/bin/sh
# Makes an archive to share:   tools/build.sh windows   or   mac   or   linux
# or the server for a Linux computer:   tools/build.sh server   (tools/deploy_server.sh installs it)
# Needs Godot's export templates of the same version: in Godot, Editor > Manage
# Export Templates, or the .tpz file from github.com/godotengine/godot-builds.
cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
command -v "$GODOT" >/dev/null || GODOT=godot
case "$1" in
	windows) preset=Windows; made="BokomOnline.exe" ;;
	mac) preset=Mac; made="Bokom Online.app" ;;
	linux) preset=Linux; made="BokomOnline.x86_64" ;;
	server) preset=Server; made="bokom-server.x86_64" ;;
	*) echo "Usage: tools/build.sh windows|mac|linux|server"; exit 1 ;;
esac
tools/own_cars.sh || { echo "No build: every car in it has to be ours"; exit 1; }
version=$(sed -n 's/^config\/version="\(.*\)"$/\1/p' game/project.godot)
[ "$version" ] || { echo "No version in game/project.godot"; exit 1; }
name="BokomOnline-$1" # always the same, so that a link to the newest version can stay as it is
folder="BokomOnline-$version-$1" # what it unpacks to
out="$PWD/builds/$folder"
# Start clean, so that nothing from an older build is shared by accident.
rm -rf "$out" "builds/$name.zip" "builds/$name.tar.gz"
mkdir -p "$out/licences" || exit 1
[ "$1" = server ] || [ -s game/night_drive/card.txt ] || echo "Note: no game/night_drive/card.txt here, so the card on the dashboard has no phone number (memory/dashboard-note.md)"
"$GODOT" --headless --path game --import >/dev/null 2>&1
"$GODOT" --headless --path game --export-release "$preset" "$out/$made" 2>&1 | grep -E 'ERROR|WARNING|rror:'
if [ "$1" = mac ]; then
	# Godot signs it by itself, on any computer. Only a Mac can check that.
	if command -v codesign >/dev/null; then
		codesign --verify --deep --strict "$out/$made" || { echo "No good build was made"; exit 1; }
	else
		[ -s "$out/$made/Contents/_CodeSignature/CodeResources" ] || { echo "No build was made"; exit 1; }
		echo "Note: signed, but only a Mac can check the signature"
	fi
else
	[ -s "$out/$made" ] && [ -s "$out/${made%.*}.pck" ] || { echo "No build was made"; exit 1; }
fi
cp CREDITS.md "$out/CREDITS.txt"
"$GODOT" --headless --path game -s "$PWD/tools/engine_licence.gd" -- "$out/licences/godot.txt" >/dev/null 2>&1
[ -s "$out/licences/godot.txt" ] || { echo "The engine's licence is missing"; exit 1; }
if [ "$1" = server ]; then
	cp tools/server/* lobby/lobby.mjs "$out/" || exit 1
else
	cp "tools/$1_readme.txt" "$out/README.txt"
fi
if [ "$1" = server ] || [ "$1" = linux ]; then
	chmod 755 "$out/$made"
	# A tar keeps what may be run. Without the name of whoever built it, and without the Mac's own extra files, which Linux would complain about.
	if tar --version | grep -q GNU; then nobody="--owner=0 --group=0 --numeric-owner"; else nobody="--uid 0 --gid 0 --numeric-owner"; fi
	COPYFILE_DISABLE=1 tar czf "builds/$name.tar.gz" $nobody --no-xattrs -C builds "$folder" || exit 1
	ls -lh "builds/$name.tar.gz" | awk '{print $5, $9}'
	exit 0
fi
# bsdtar makes the same zip where there is no zip: both keep what may be run.
if command -v zip >/dev/null; then
	(cd builds && zip -qry "$name.zip" "$folder" -x '*.DS_Store') || exit 1
else
	bsdtar -c -f "builds/$name.zip" --format zip --exclude .DS_Store -C builds "$folder" || exit 1
fi
ls -lh "builds/$name.zip" | awk '{print $5, $9}'
