#!/usr/bin/env node
// The lobby: game servers say here that they are running, and players get the list.
// It never touches the game itself. Needs Node 18 or newer and nothing else.
//
//   node lobby/lobby.mjs            settings: PORT, HOST, PUBLIC_ADDRESS (a number or a name), PUBLIC_IP, TRUST_PROXY
//
// POST /servers   a server says it is there, every 10 seconds. The first answer holds a
//                 token that later ones must carry. Silent for 35 seconds, and it is gone.
// GET  /servers   the list for the menu
// GET  /health    for monitoring
import { createServer } from 'node:http';
import { randomBytes, timingSafeEqual } from 'node:crypto';
import { isIP } from 'node:net';
import { pathToFileURL } from 'node:url';

export const EVERY = 10; // seconds between two signs of life
export const LIFE = 35; // seconds until a silent server is dropped
const BODY = 2048; // bytes
const PER_ADDRESS = 6; // servers at one address
const MOST = 300; // servers in all
const ASKS = 120; // requests a minute from one address

const line = (value, most) => typeof value === 'string'
	? [...value.normalize('NFC').replace(/[\p{C}\p{Zl}\p{Zp}]/gu, ' ').trim()].slice(0, most).join('') : '';
const whole = (value, low, high) => Number.isInteger(value) && value >= low && value <= high ? value : null;

/** What a server says about itself, cleaned up. Null if it makes no sense. */
export function clean(said) {
	if (!said || typeof said !== 'object' || Array.isArray(said)) return null;
	const about = {
		name: line(said.name, 40), map: line(said.map, 40), map_name: line(said.map_name, 60), chart: line(said.chart, 64),
		port: whole(said.port, 1, 65535), players: whole(said.players, 0, 256), max: whole(said.max, 1, 256), protocol: whole(said.protocol, 1, 65535),
	};
	if (!about.name || !/^[\w-]+$/.test(about.map) || Object.values(about).includes(null)) return null;
	return about;
}

export function createLobby({ publicAddress = '', publicIp = '', trustProxy = false, now = Date.now } = {}) {
	const servers = new Map(); // "address port" -> { about, address, ip, token, seen }
	const asked = new Map(); // address -> [minute, requests]

	const sweep = () => {
		for (const [key, one] of servers) if (now() - one.seen > LIFE * 1000) servers.delete(key);
		const minute = Math.floor(now() / 60000);
		for (const [address, [when]] of asked) if (when !== minute) asked.delete(address);
	};

	// A server is listed at the address it speaks from, so nobody can send players elsewhere.
	const addressOf = (request) => {
		let from = request.socket.remoteAddress ?? '';
		if (trustProxy) from = String(request.headers['x-forwarded-for'] ?? from).split(',').at(-1).trim();
		return from.replace(/^::ffff:/, '');
	};
	const isHere = (address) => address === '127.0.0.1' || address === '::1';

	const announce = (from, said) => {
		const about = clean(said);
		if (!about) return [400, { error: 'That does not describe a server' }];
		const address = isHere(from) && publicAddress ? publicAddress : from;
		const ip = [address, isHere(from) ? publicIp : from].find(isIP) ?? ''; // for games that cannot look up the name
		const key = `${address} ${about.port}`;
		const known = servers.get(key);
		if (known) {
			const token = Buffer.from(typeof said.token === 'string' ? said.token : '');
			const right = Buffer.from(known.token);
			if (token.length !== right.length || !timingSafeEqual(token, right)) return [409, { error: 'Another server is listed there' }];
			if (said.gone === true) {
				servers.delete(key);
				return [200, {}];
			}
			known.about = about;
			known.seen = now();
			return [200, { token: known.token, every: EVERY }];
		}
		if (said.gone === true) return [200, {}];
		if (servers.size >= MOST || [...servers.values()].filter((one) => one.address === address).length >= PER_ADDRESS) return [429, { error: 'Too many servers' }];
		const token = randomBytes(18).toString('base64url');
		servers.set(key, { about, address, ip, token, seen: now() });
		return [200, { token, every: EVERY }];
	};

	const list = () => [...servers.values()].map(({ about, address, ip }) => ({ ...about, address, ...(ip && ip !== address && { ip }) }))
		.sort((a, b) => b.players - a.players || a.name.localeCompare(b.name));

	const web = createServer({ requestTimeout: 8000, headersTimeout: 6000, keepAliveTimeout: 5000, maxHeaderSize: 8192 }, (request, response) => {
		const answer = (code, body) => {
			const text = JSON.stringify(body);
			response.writeHead(code, { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store', 'content-length': Buffer.byteLength(text) });
			response.end(text);
		};
		sweep();
		const from = addressOf(request);
		const minute = Math.floor(now() / 60000);
		const [when, count] = asked.get(from) ?? [minute, 0];
		asked.set(from, [minute, when === minute ? count + 1 : 1]);
		if (when === minute && count >= ASKS && !isHere(from)) return answer(429, { error: 'Slow down' });
		const path = request.url.split('?')[0];
		if (request.method === 'GET' && path === '/servers') return answer(200, { servers: list() });
		if (request.method === 'GET' && path === '/health') return answer(200, { ok: true, servers: servers.size });
		if (request.method !== 'POST' || path !== '/servers') return answer(404, { error: 'Nothing here' });
		const parts = [];
		let size = 0;
		request.on('data', (part) => {
			size += part.length;
			if (size <= BODY) parts.push(part);
		});
		request.on('error', () => {});
		request.on('end', () => {
			if (size > BODY) return answer(413, { error: 'Too long' });
			let said;
			try {
				said = JSON.parse(Buffer.concat(parts).toString('utf8'));
			} catch {
				return answer(400, { error: 'Not JSON' });
			}
			answer(...announce(from, said));
		});
	});
	web.maxConnections = 500;
	return web;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
	const port = Number(process.env.PORT ?? 24650);
	const web = createLobby({ publicAddress: process.env.PUBLIC_ADDRESS ?? '', publicIp: process.env.PUBLIC_IP ?? '', trustProxy: process.env.TRUST_PROXY === '1' });
	web.listen(port, process.env.HOST ?? '0.0.0.0', () => console.log(`The lobby is open on port ${port}`));
	for (const signal of ['SIGINT', 'SIGTERM']) process.on(signal, () => { web.close(() => process.exit(0)); web.closeAllConnections(); });
}
