// node --test lobby/lobby.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createLobby, clean, LIFE } from './lobby.mjs';

const GOOD = { name: 'Котаны', map: 'cats', map_name: 'Покормить Серёгиных котанов', chart: 'abc', port: 24640, players: 2, max: 8, protocol: 1 };

async function open(t, options) {
	const web = createLobby(options);
	await new Promise((done) => web.listen(0, '127.0.0.1', done));
	t.after(() => { web.close(); web.closeAllConnections(); });
	const at = `http://127.0.0.1:${web.address().port}/servers`;
	return {
		say: async (body) => { const r = await fetch(at, { method: 'POST', body: typeof body === 'string' ? body : JSON.stringify(body) }); return [r.status, await r.json()]; },
		list: async () => (await (await fetch(at)).json()).servers,
	};
}

test('a server appears, updates with its token, and leaves', async (t) => {
	const lobby = await open(t);
	const [code, { token }] = await lobby.say(GOOD);
	assert.equal(code, 200);
	const [one] = await lobby.list();
	assert.deepEqual({ ...one }, { ...GOOD, address: '127.0.0.1' });
	assert.equal('token' in one, false, 'the token stays secret');
	assert.equal((await lobby.say({ ...GOOD, players: 5, token }))[0], 200);
	assert.equal((await lobby.list())[0].players, 5);
	assert.equal((await lobby.say({ ...GOOD, token, gone: true }))[0], 200);
	assert.deepEqual(await lobby.list(), []);
});

test('nobody can speak for somebody else', async (t) => {
	const lobby = await open(t);
	await lobby.say(GOOD);
	assert.equal((await lobby.say({ ...GOOD, name: 'Fake' }))[0], 409);
	assert.equal((await lobby.say({ ...GOOD, name: 'Fake', token: 'x'.repeat(24) }))[0], 409);
	await lobby.say({ ...GOOD, port: 1000, address: '6.6.6.6' });
	assert.ok((await lobby.list()).every((one) => one.address === '127.0.0.1' && one.name === GOOD.name), 'the address is the one it speaks from');
});

test('a silent server is dropped', async (t) => {
	let time = 1e12;
	const lobby = await open(t, { now: () => time });
	await lobby.say(GOOD);
	time += (LIFE - 1) * 1000;
	assert.equal((await lobby.list()).length, 1);
	time += 2000;
	assert.equal((await lobby.list()).length, 0);
});

test('a server on the same machine is listed at the public address', async (t) => {
	const lobby = await open(t, { publicAddress: '203.0.113.7' });
	await lobby.say(GOOD);
	assert.equal((await lobby.list())[0].address, '203.0.113.7');
});

test('the public address may be a name', async (t) => {
	const lobby = await open(t, { publicAddress: 'kotany.bokom.online', publicIp: '203.0.113.7' });
	await lobby.say({ ...GOOD, ip: '6.6.6.6' });
	const [one] = await lobby.list();
	assert.equal(one.address, 'kotany.bokom.online');
	assert.equal(one.ip, '203.0.113.7', 'with the number behind it, from the settings and not from the server');
	for (const publicIp of ['', 'nonsense']) {
		const other = await open(t, { publicAddress: 'kotany.bokom.online', publicIp });
		await other.say(GOOD);
		assert.equal('ip' in (await other.list())[0], false);
	}
});

test('nonsense is refused', async (t) => {
	const lobby = await open(t);
	for (const bad of ['', 'null', '[]', '{', { ...GOOD, port: 0 }, { ...GOOD, players: '2' }, { ...GOOD, map: '../../x' }, { ...GOOD, name: ' \n ' }]) assert.equal((await lobby.say(bad))[0], 400, JSON.stringify(bad));
	assert.equal((await lobby.say({ ...GOOD, name: 'x'.repeat(5000) }))[0], 413);
	assert.equal(clean({ ...GOOD, name: 'a\u0000b\u202ec' }).name, 'a b c', 'no control characters');
	for (let i = 0; i < 6; i++) assert.equal((await lobby.say({ ...GOOD, port: 1000 + i }))[0], 200);
	assert.equal((await lobby.say({ ...GOOD, port: 2000 }))[0], 429, 'not too many from one address');
});
