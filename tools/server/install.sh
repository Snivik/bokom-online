#!/bin/sh
# Puts the Bokom Online server and its lobby on a Debian or Ubuntu computer (x86-64), as services
# that start by themselves. Run it again to update or to change something; what you leave out stays.
#
#   sh install.sh --name="Котаны" --players=16
#   sh install.sh back      the version from before the last update, with its settings
#   sh install.sh remove
#
# --address=203.0.113.7   what players reach this computer by, a number or a name, if it cannot tell by itself
# --players=16            at once, on all maps together
# --maps=cats,estate      only these maps, if the computer has little memory; --maps=all for all of them again
# --map=cats              where those begin who do not say where they want to go
set -eu
cd "$(dirname "$0")"
to=/opt/bokom
before=/opt/bokom.before
settings=/etc/bokom.env
units=/etc/systemd/system

# Puts settings and services beside the version they belong to.
keep_aside() { cp "$settings" "$units/bokom-game.service" "$units/bokom-lobby.service" "$to/"; }
stop() { echo "$*" >&2; exit 1; }
[ "$(id -u)" = 0 ] || stop "Run this as root"
command -v systemctl >/dev/null || stop "This needs a system with systemd, like Debian 12 or Ubuntu 24.04"

if [ "${1:-}" = remove ]; then
	systemctl disable --now bokom-game bokom-lobby 2>/dev/null || true
	cd /
	rm -f "$units/bokom-game.service" "$units/bokom-lobby.service" "$settings"
	rm -rf "$to" "$before" /var/lib/private/bokom /var/lib/bokom
	systemctl daemon-reload
	echo "Removed. Node and any firewall rules are still there."
	exit 0
fi

# Whether the lobby lists a server.
runs() { node -e 'fetch("http://127.0.0.1:24650/servers").then((a) => a.json()).then((l) => process.exit(l.servers.length ? 0 : 1), () => process.exit(1))'; }
started() {
	echo "Starting"
	for i in $(seq 120); do
		if runs; then
			return 0
		fi
		sleep 1
	done
	echo "The server did not start. Its last words:" >&2
	journalctl -u bokom-game -u bokom-lobby -n 30 --no-pager >&2
	[ ! -d "$before" ] || echo "Back to the version before: sh $to/install.sh back" >&2
	return 1
}

if [ "${1:-}" = back ]; then
	[ -d "$before" ] || stop "There is no version from before"
	systemctl stop bokom-game bokom-lobby 2>/dev/null || true
	# The two change places, so that "back" again brings the newer one.
	keep_aside
	mv "$to" "$to.now"
	mv "$before" "$to"
	mv "$to.now" "$before"
	install -m 644 "$to/bokom.env" "$settings"
	install -m 644 "$to/bokom-game.service" "$to/bokom-lobby.service" "$units/"
	cp install.sh "$to/" 2>/dev/null || true
	systemctl daemon-reload
	systemctl enable --quiet --now bokom-lobby bokom-game
	started || exit 1
	echo "Open again with the version from before."
	exit 0
fi

was() { [ ! -f "$settings" ] || sed -n "s/^$1=\"\(.*\)\"\$/\1/p" "$settings"; }
name=$(was BOKOM_NAME); map=$(was BOKOM_MAP); players=$(was BOKOM_PLAYERS); address=$(was PUBLIC_ADDRESS); extra=$(was BOKOM_EXTRA)
[ "$extra" != --keep-map ] || extra= # until 2026 there was one map for all, and it could be kept
for one in "$@"; do
	value=${one#*=}
	case "$one" in
		--name=*) name=$value ;;
		--map=*) map=$value ;;
		--players=*) players=$value ;;
		--address=*) address=$value ;;
		--maps=all) extra= ;;
		--maps=*) extra=--maps=$value ;;
		*) stop "What does $one mean? See the top of install.sh" ;;
	esac
done
name=${name:-Bokom Online}; map=${map:-cats}; players=${players:-16}
case "$name" in *[\"\\\$\`]*) stop 'The name cannot have " \ $ or ` in it' ;; esac
case "$map" in *[!a-z0-9_-]*) stop "A map is called something like cats or estate" ;; esac
case "$players" in *[!0-9]*) stop "--players needs a number" ;; esac
# The number goes to the players beside a name, for when the name cannot be looked up.
number=$(ip -4 route get 1.1.1.1 2>/dev/null | sed -n 's/.* src \([0-9.]*\).*/\1/p')
case "$number" in
	10.*|192.168.*|127.*|169.254.*|172.1[6-9].*|172.2[0-9].*|172.3[01].*|100.6[4-9].*|100.[7-9][0-9].*|100.1[01][0-9].*|100.12[0-7].*) number= ;;
esac
address=${address:-$number}
[ "$address" ] || stop "This computer does not know its public address. Add --address=..."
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

# What is there now is kept for "back". But a version that does not run must not take the place of one that did,
# and neither may the same one, installed a second time.
keep_it=
if [ -f "$to/bokom-server.pck" ]; then
	if [ ! -d "$before" ]; then keep_it=yes
	elif runs && ! cmp -s bokom-server.pck "$to/bokom-server.pck"; then keep_it=yes
	fi
fi
systemctl stop bokom-game bokom-lobby 2>/dev/null || true
if [ "$keep_it" ]; then
	keep_aside
	rm -rf "$before"
	cp -a "$to" "$before"
fi
mkdir -p "$to"
install -m 755 bokom-server.x86_64 "$to/bokom-server.x86_64"
install -m 644 bokom-server.pck lobby.mjs install.sh "$to/"
rm -rf "$to/licences"
cp -R licences CREDITS.txt "$to/"
cat > "$settings" <<END
BOKOM_NAME="$name"
BOKOM_MAP="$map"
BOKOM_PLAYERS="$players"
BOKOM_EXTRA="$extra"
PUBLIC_ADDRESS="$address"
PUBLIC_IP="$number"
END
install -m 644 bokom-game.service bokom-lobby.service "$units/"
if command -v ufw >/dev/null && ufw status | grep -q '^Status: active'; then
	for port in 24640/udp 24640/tcp 24650/tcp; do ufw allow "$port" >/dev/null; done
fi
systemctl daemon-reload
systemctl enable --quiet --now bokom-lobby bokom-game

started || exit 1
echo "Open: \"$name\" at $address, up to $players players."
echo "Players' list: http://$address:24650/servers"
echo "If the hoster has a firewall of its own, open 24640 (UDP and TCP) and 24650 (TCP) there."
[ ! -d "$before" ] || echo "If something is wrong with it: sh $to/install.sh back"
