/**
 * toolbox/sdk/matlab.html in headless Chromium, with a stand-in for what MATLAB gives
 * the page: the htmlComponent it passes to window.setup.
 */
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import { extname, resolve } from 'node:path';
import { after, before, test } from 'node:test';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright';

const SDK = fileURLToPath(new URL('../../toolbox/sdk', import.meta.url));
const TYPES = {
	'.html': 'text/html',
	'.js': 'text/javascript',
	'.json': 'application/json',
	'.mp3': 'audio/mpeg',
	'.svg': 'image/svg+xml',
};

let browser;
let server;
let sdkUrl;
before(async () => {
	browser = await chromium.launch();
	server = createServer(async (request, response) => {
		const path = decodeURIComponent(new URL(request.url, sdkUrl).pathname);
		try {
			const body = await readFile(resolve(SDK, `.${path}`));
			response.setHeader('content-type', TYPES[extname(path)] ?? 'application/octet-stream');
			response.end(body);
		} catch {
			response.writeHead(404).end();
		}
	});
	await new Promise((done) => server.listen(0, '127.0.0.1', done));
	sdkUrl = `http://127.0.0.1:${server.address().port}/`;
});
after(async () => {
	await browser?.close();
	await new Promise((done) => server.close(done));
});

/** MATLAB's side of the page: sends calls, answers events and keeps them. */
class Matlab {
	#page;
	#nextId = 0;
	#sequence = 0;
	#calls = new Map();
	#events = [];
	#arrived = () => {};
	#ready;
	ready = new Promise((done) => {
		this.#ready = done;
	});

	constructor(page) {
		this.#page = page;
	}

	/** Calls window.setup the way MATLAB does. */
	async setup() {
		await this.#page.exposeFunction('toMatlab', (name, json) => {
			assert.equal(name, 'audiom');
			this.#receive(JSON.parse(json));
		});
		await this.#page.evaluate(() => {
			// MATLAB sends event data as JSON.
			const crossed = (data) => JSON.parse(JSON.stringify(data));
			window.setup({
				sendEventToMATLAB: (name, data) => window.toMatlab(name, crossed(data)),
				addEventListener: (name, listener) => {
					window.fromMatlab = (sent, data) =>
						sent === name && listener({ Data: crossed(data) });
				},
			});
		});
	}

	#send(frame) {
		return this.#page.evaluate(
			(json) => window.fromMatlab('audiom', json),
			JSON.stringify(frame),
		);
	}

	#receive(frame) {
		if (frame.kind === 'ready') this.#ready();
		else if (frame.kind === 'event') {
			this.#events.push({ name: frame.event, payload: frame.message.payload });
			this.#arrived();
			const status = {
				requestSelection: 'rejected',
				requestHostFocus: 'blocked',
			};
			this.#send({
				kind: 'result',
				id: frame.id,
				message: this.#stamp({
					status: status[frame.event] ?? 'applied',
					...(frame.event === 'requestSelection' && { selectionRevision: 0 }),
				}),
			}).catch((error) => {
				// Audiom still sends events while the test closes its page.
				if (!this.#page.isClosed()) throw error;
			});
		} else {
			const { done, failed } = this.#calls.get(frame.id);
			this.#calls.delete(frame.id);
			if (frame.kind === 'result') done(frame.message?.payload ?? null);
			else failed(new Error(`${frame.error.code}: ${frame.error.message}`));
		}
	}

	#stamp(payload) {
		return {
			sessionId: 'test',
			hostViewGeneration: 0,
			sequence: this.#sequence++,
			payload,
		};
	}

	#request(frame) {
		const id = this.#nextId++;
		return new Promise((done, failed) => {
			this.#calls.set(id, { done, failed });
			this.#send({ id, ...frame }).catch(failed);
		});
	}

	start() {
		return this.#request({ kind: 'start', sessionId: 'test', locale: 'en' });
	}

	call(method, payload) {
		return this.#request({
			kind: 'call',
			method,
			message: this.#stamp(payload),
		});
	}

	/** The first event of a name after the ones taken before, now or when it comes. */
	async event(name) {
		for (;;) {
			const index = this.#events.findIndex((each) => each.name === name);
			if (index >= 0) return this.#events.splice(0, index + 1).at(-1).payload;
			await new Promise((done) => {
				this.#arrived = done;
			});
		}
	}
}

/** Opens the demo park and takes a step up. */
async function drive(matlab) {
	await matlab.ready;
	assert.equal(await matlab.start(), null);
	const { contractVersion } = await matlab.call('hello', {
		product: 'audiom-matlab tests',
		version: '1',
		contractVersion: '1.5',
		capabilities: [],
	});
	assert.equal(contractVersion, '1.5');
	const { rules, source } = await import(
		new URL('../../toolbox/sdk/demo-park.js', import.meta.url)
	);
	assert.deepEqual(await matlab.call('setRules', { name: 'demo-park', rules }), {
		status: 'applied',
	});
	assert.deepEqual(
		await matlab.call('replaceSources', {
			snapshot: { sources: [source] },
			stateRevision: 1,
		}),
		{ status: 'applied', stateRevision: 1 },
	);
	const opened = await matlab.event('requestViewpoint');
	assert.deepEqual(
		await matlab.call('moveAvatar', { move: { type: 'step', direction: 'up' } }),
		{ status: 'moved' },
	);
	const { position } = await matlab.event('onAvatarChanged');
	assert.equal(position[0], opened.center[0]);
	assert.ok(position[1] > opened.center[1], 'a step up moves north');
}

async function open(t) {
	const page = await browser.newPage();
	t.after(() => page.close());
	const errors = [];
	page.on('pageerror', (error) => errors.push(String(error)));
	return { page, errors, matlab: new Matlab(page) };
}

test('setup before the module has run', { timeout: 120_000 }, async (t) => {
	const { page, errors, matlab } = await open(t);
	let release;
	const released = new Promise((done) => {
		release = done;
	});
	const asked = new Promise((done) => {
		page.route('**/audiom.js', async (route) => {
			done();
			await released;
			await route.continue();
		});
	});
	await page.goto(`${sdkUrl}matlab.html`, { waitUntil: 'commit' });
	await asked;
	assert.equal(await page.evaluate(() => typeof window.audiomBridge), 'undefined');
	await matlab.setup();
	release();
	await drive(matlab);
	assert.deepEqual(errors, []);
});

test('setup after the module has run', { timeout: 120_000 }, async (t) => {
	const { page, errors, matlab } = await open(t);
	await page.goto(`${sdkUrl}matlab.html`);
	await page.waitForFunction(() => window.audiomBridge);
	await matlab.setup();
	await drive(matlab);
	assert.deepEqual(errors, []);
});
