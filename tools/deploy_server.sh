#!/bin/sh
# Builds the server and puts it on a computer you can reach by SSH, as services. Again to update.
#   tools/deploy_server.sh root@203.0.113.7 --name="Котаны" --map=cats --players=8
# The other settings are at the top of tools/server/install.sh.
cd "$(dirname "$0")/.." || exit 1
to=$1
case "$to" in ""|-*) echo 'Usage: tools/deploy_server.sh root@address [--name="..."] [--map=cats] [--players=8]'; exit 1 ;; esac
shift
said=""
for one in "$@"; do said="$said '$(printf %s "$one" | sed "s/'/'\\\\''/g")'"; done
sh tools/build.sh server || exit 1
# A new server is not known yet: its key is accepted the first time, and must stay the same after that.
ssh -o StrictHostKeyChecking=accept-new "$to" "d=\$(mktemp -d) && tar xzf - -C \"\$d\" && sh \"\$d/BokomOnline-server/install.sh\"$said; code=\$?; rm -rf \"\$d\"; exit \$code" < builds/BokomOnline-server.tar.gz
