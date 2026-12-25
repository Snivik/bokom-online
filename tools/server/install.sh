#!/bin/sh
# Puts the Bokom Online server and its lobby on a Debian or Ubuntu computer (x86-64), as services
# that start by themselves. Run it again to update or to change something; what you leave out stays.
#
#   sh install.sh --name="Котаны" --map=cats --players=8
#   sh install.sh remove
#
# --address=203.0.113.7   what players reach this computer by, if it cannot tell by itself
# --keep-map=yes          players cannot change the map
set -eu
cd "$(dirname "$0")"
to=/opt/bokom
settings=/etc/bokom.env
units=/etc/systemd/system

stop() { echo "$*" >&2; exit 1; }
[ "$(id -u)" = 0 ] || stop "Run this as root"
command -v systemctl >/dev/null || stop "This needs a system with systemd, like Debian 12 or Ubuntu 24.04"

if [ "${1:-}" = remove ]; then
	systemctl disable --now bokom-game bokom-lobby 2>/dev/null || true
	rm -f "$units/bokom-game.service" "$units/bokom-lobby.service" "$settings"
	rm -rf "$to" /var/lib/private/bokom /var/lib/bokom
	systemctl daemon-reload
	echo "Removed. Node and any firewall rules are still there."
	exit 0
fi

was() { [ ! -f "$settings" ] || sed -n "s/^$1=\"\(.*\)\"\$/\1/p" "$settings"; }
name=$(was BOKOM_NAME); map=$(was BOKOM_MAP); players=$(was BOKOM_PLAYERS); address=$(was PUBLIC_ADDRESS); keep=$(was BOKOM_EXTRA)
for one in "$@"; do
	value=${one#*=}
	case "$one" in
		--name=*) name=$value ;;
		--map=*) map=$value ;;
		--players=*) players=$value ;;
		--address=*) address=$value ;;
		--keep-map=yes) keep=--keep-map ;;
		--keep-map=no) keep= ;;
		*) stop "What does $one mean? See the top of install.sh" ;;
	esac
done
name=${name:-Bokom Online}; map=${map:-cats}; players=${players:-8}
case "$name" in *[\"\\\$\`]*) stop 'The name cannot have " \ $ or ` in it' ;; esac
case "$map" in *[!a-z0-9_-]*) stop "A map is called something like cats or estate" ;; esac
case "$players" in *[!0-9]*) stop "--players needs a number" ;; esac
if [ -z "$address" ]; then
	address=$(ip -4 route get 1.1.1.1 2>/dev/null | sed -n 's/.* src \([0-9.]*\).*/\1/p')
	case "$address" in
		""|10.*|192.168.*|127.*|169.254.*|172.1[6-9].*|172.2[0-9].*|172.3[01].*|100.6[4-9].*|100.[7-9][0-9].*|100.1[01][0-9].*|100.12[0-7].*)
			stop "This computer does not know its public address. Add --address=..." ;;
	esac
fi
case "$address" in *[!A-Za-z0-9.:-]*) stop "$address is not an address" ;; esac
[ "$(uname -m)" = x86_64 ] || stop "The server is built for x86-64, and this is $(uname -m)"

new_enough() { command -v node >/dev/null && [ "$(node -p 'process.versions.node.split(".")[0]')" -ge 18 ]; }
if ! new_enough; then
	echo "Installing Node for the lobby"
	export DEBIAN_FRONTEND=noninteractive
	apt-get update -q </dev/null >/dev/null
	apt-get install -qy --no-install-recommends nodejs </dev/null >/dev/null
	new_enough || stop "The lobby needs Node 18 or newer. Debian 12 and Ubuntu 24.04 have it"
fi

systemctl stop bokom-game bokom-lobby 2>/dev/null || true
mkdir -p "$to"
install -m 755 bokom-server.x86_64 "$to/bokom-server.x86_64"
install -m 644 bokom-server.pck lobby.mjs "$to/"
rm -rf "$to/licences"
cp -R licences CREDITS.txt "$to/"
cat > "$settings" <<END
BOKOM_NAME="$name"
BOKOM_MAP="$map"
BOKOM_PLAYERS="$players"
BOKOM_EXTRA="$keep"
PUBLIC_ADDRESS="$address"
END
install -m 644 bokom-game.service bokom-lobby.service "$units/"
if command -v ufw >/dev/null && ufw status | grep -q '^Status: active'; then
	for port in 24640/udp 24640/tcp 24650/tcp; do ufw allow "$port" >/dev/null; done
fi
systemctl daemon-reload
systemctl enable --quiet --now bokom-lobby bokom-game

echo "Starting"
for i in $(seq 40); do
	if node -e 'fetch("http://127.0.0.1:24650/servers").then((a) => a.json()).then((l) => process.exit(l.servers.length ? 0 : 1), () => process.exit(1))'; then
		echo "Open: \"$name\" at $address, up to $players players."
		echo "Players' list: http://$address:24650/servers"
		echo "If the hoster has a firewall of its own, open 24640 (UDP and TCP) and 24650 (TCP) there."
		exit 0
	fi
	sleep 1
done
echo "The server did not start. Its last words:" >&2
journalctl -u bokom-game -u bokom-lobby -n 30 --no-pager >&2
exit 1
