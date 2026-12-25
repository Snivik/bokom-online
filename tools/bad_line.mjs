#!/usr/bin/env node
// A bad line, for tests: passes UDP and TCP on to a server, late, unevenly and with losses.
//   node tools/bad_line.mjs <port> <server's port> [delay ms, one way] [jitter ms] [loss 0..1] [udp|web|both]
import dgram from 'node:dgram';
import net from 'node:net';

const [port, to, delay = '60', jitter = '15', loss = '0.02', ways = 'both'] = process.argv.slice(2);
const late = () => Number(delay) + (Math.random() + Math.random() - 1) * Number(jitter);
const lost = () => Math.random() < Number(loss);

if (ways !== 'web') {
	const front = dgram.createSocket('udp4');
	const lines = new Map();
	front.on('message', (packet, from) => {
		const key = `${from.address}:${from.port}`;
		let back = lines.get(key);
		if (!back) {
			back = dgram.createSocket('udp4');
			back.on('message', (answer) => { if (!lost()) setTimeout(() => front.send(answer, from.port, from.address), late()); });
			lines.set(key, back);
		}
		if (!lost()) setTimeout(() => back.send(packet, Number(to), '127.0.0.1'), late());
	});
	front.bind(Number(port), '127.0.0.1');
}
if (ways !== 'udp') {
	net.createServer((one) => {
		const other = net.connect(Number(to), '127.0.0.1');
		// TCP never loses anything: what is lost comes later, and holds up all that follows.
		for (const [from, onto] of [[one, other], [other, one]]) {
			let free = 0;
			const waiting = []; // timers alone would not keep the order
			from.setNoDelay(true);
			from.on('data', (part) => {
				free = Math.max(free, Date.now() + late() + (lost() ? 2.5 * Number(delay) : 0));
				waiting.push([free, part]);
				setTimeout(() => {
					while (waiting.length && waiting[0][0] <= Date.now() + 1) {
						const next = waiting.shift()[1];
						if (!onto.destroyed) onto.write(next);
					}
				}, free - Date.now());
			});
			from.on('close', () => setTimeout(() => onto.destroy(), Number(delay)));
			from.on('error', () => onto.destroy());
		}
	}).listen(Number(port), '127.0.0.1');
}
console.log(`A bad line from ${port} to ${to}: ${delay} ms ± ${jitter}, ${Number(loss) * 100}% lost, ${ways}`);
