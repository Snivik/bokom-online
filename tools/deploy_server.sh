#!/bin/sh
# Builds the server and puts it on a computer you can reach by SSH, as services. Again to update.
#   tools/deploy_server.sh root@203.0.113.7 --name="Котаны" --players=16
# To install exactly what was tested, without building again, name the archive:
#   tools/deploy_server.sh root@203.0.113.7 --archive=builds/BokomOnline-0.3.0-server.tar.gz
# The other settings are at the top of tools/server/install.sh.
cd "$(dirname "$0")/.." || exit 1
to=$1
case "$to" in ""|-*) echo 'Usage: tools/deploy_server.sh root@address [--name="..."] [--players=16] [--maps=cats,estate] [--archive=file]'; exit 1 ;; esac
shift
said=""
archive=""
for one in "$@"; do case "$one" in --archive=*) archive=${one#*=} ;; *) said="$said '$(printf %s "$one" | sed "s/'/'\\\\''/g")'" ;; esac; done
if [ -z "$archive" ]; then
	sh tools/build.sh server || exit 1
	archive="builds/BokomOnline-$(sed -n 's/^config\/version="\(.*\)"$/\1/p' game/project.godot)-server.tar.gz"
fi
[ -s "$archive" ] || { echo "There is no $archive"; exit 1; }
# A new server is not known yet: its key is accepted the first time, and must stay the same after that.
ssh -o StrictHostKeyChecking=accept-new "$to" "d=\$(mktemp -d) && tar xzf - --strip-components=1 -C \"\$d\" && sh \"\$d/install.sh\"$said; code=\$?; rm -rf \"\$d\"; exit \$code" < "$archive"
