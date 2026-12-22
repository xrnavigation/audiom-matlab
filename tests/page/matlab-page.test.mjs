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
		if (path === '/figure.html') {
			// The frame as uihtml makes it, between two controls of an app.
			response.setHeader('content-type', 'text/html');
			response.end(`<button id="before">Before</button>
				<iframe title="HTML Control Area" tabindex="-1" src="matlab.html" width="560" height="420"></iframe>
				<button id="after">After</button>
				<script>
					// MATLAB sets it again after the page has loaded, and whenever it lays out the figure.
					const frame = document.querySelector('iframe');
					const close = () => frame.setAttribute('tabindex', '-1');
					frame.addEventListener('load', close);
					addEventListener('resize', close);
				</script>`);
			return;
		}
		try {
			// uihtml refuses these names.
			if (/\.(mp3|webp)$/.test(path)) throw new Error(`refused ${path}`);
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

/**
 * MATLAB's side of the page: sends calls, answers events and keeps them. Every event
 * arrives twice at both sides, as it can in MATLAB once it has replaced a page.
 */
class Matlab {
	#page;
	#sent = 0;
	#received = 0;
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
		await this.#page.page().exposeFunction('toMatlab', (name, { page, number, json }) => {
			assert.equal(name, 'audiom');
			assert.match(page, /^\w+$/);
			if (number <= this.#received) return;
			assert.equal(number, ++this.#received);
			this.#receive(JSON.parse(json));
		});
		await this.#page.evaluate(() => {
			// MATLAB sends event data as JSON.
			const crossed = (data) => JSON.parse(JSON.stringify(data));
			window.setup({
				sendEventToMATLAB: (name, data) => {
					window.toMatlab(name, crossed(data));
					window.toMatlab(name, crossed(data));
				},
				addEventListener: (name, listener) => {
					window.fromMatlab = (sent, data) =>
						sent === name && listener({ Data: crossed(data) });
				},
			});
		});
	}

	#send(frame) {
		return this.#page.evaluate(
			(data) => {
				window.fromMatlab('audiom', data);
				window.fromMatlab('audiom', data);
			},
			{ number: ++this.#sent, json: JSON.stringify(frame) },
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
				if (!this.#page.page().isClosed()) throw error;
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
	page.on('response', (response) => {
		if (!response.ok()) errors.push(`${response.status()} ${response.url()}`);
	});
	return { page, errors, matlab: new Matlab(page.mainFrame()) };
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

test('MATLAB does not hear of a layout that takes a frame more', { timeout: 60_000 }, async (t) => {
	const { page } = await open(t);
	await page.goto(`${sdkUrl}matlab.html`);
	const heard = await page.evaluate(() => {
		const messages = [];
		window.addEventListener('error', ({ message }) => messages.push(message), true);
		window.onerror = (message) => messages.push(message);
		for (const message of [
			'ResizeObserver loop limit exceeded',
			'ResizeObserver loop completed with undelivered notifications.',
			'Uncaught Error: broken',
		])
			window.dispatchEvent(new ErrorEvent('error', { message }));
		return messages;
	});
	assert.deepEqual(heard, ['Uncaught Error: broken', 'Uncaught Error: broken']);
});

test('sounds and pictures that uihtml refuses by name load', { timeout: 120_000 }, async (t) => {
	const { page, errors } = await open(t);
	await page.goto(`${sdkUrl}matlab.html`);
	const loaded = await page.evaluate(async () => {
		const sound = 'audio/accommodation_short.mp3';
		const loads = (element, event, give) =>
			new Promise((done) => {
				element.addEventListener(event, () => done(event));
				element.addEventListener('error', () => done('error'));
				give(element);
			});
		const decode = async (response) => {
			const bytes = await (await response).arrayBuffer();
			const audio = await new OfflineAudioContext(1, 1, 44100).decodeAudioData(bytes);
			return audio.duration > 0;
		};
		const picture = 'branding/Light-Background-Logo-XR-Navigation.webp';
		return {
			text: await decode(fetch(sound)),
			url: await decode(fetch(new URL(sound, document.baseURI))),
			request: await decode(fetch(new Request(sound))),
			audio: await loads(new Audio(), 'loadedmetadata', (element) => {
				element.src = sound;
			}),
			property: await loads(new Image(), 'load', (element) => {
				element.src = picture;
			}),
			attribute: await loads(new Image(), 'load', (element) => {
				element.setAttribute('src', picture);
			}),
		};
	});
	assert.deepEqual(loaded, {
		text: true,
		url: true,
		request: true,
		audio: 'loadedmetadata',
		property: 'load',
		attribute: 'load',
	});
	assert.deepEqual(errors, []);
});

test('Tab goes from the figure into Audiom and out again', { timeout: 120_000 }, async (t) => {
	const { page, errors } = await open(t);
	await page.goto(`${sdkUrl}figure.html`);
	const frame = page.frames().find((each) => each.url().endsWith('matlab.html'));
	const matlab = new Matlab(frame);
	await matlab.setup();
	await drive(matlab);
	const [title, tabindex] = await page
		.locator('iframe')
		.evaluate((each) => [each.title, each.getAttribute('tabindex')]);
	assert.equal(title, 'Audiom');
	assert.equal(tabindex, null);
	/** Presses a key until the focus is on an element of the figure, and counts how often it was in Audiom. */
	const tabTo = async (key, id) => {
		let inside = 0;
		for (let presses = 0; presses < 100; presses++) {
			await page.keyboard.press(key);
			const focus = await page.evaluate(() => {
				const { id, tagName } = document.activeElement;
				return id || tagName;
			});
			if (focus === id) return inside;
			if (focus === 'IFRAME') inside++;
		}
		assert.fail(`100 presses of ${key} did not reach ${id}`);
	};
	await page.locator('#before').focus();
	assert.ok((await tabTo('Tab', 'after')) > 0, 'Tab passed Audiom by');
	const resized = page.evaluate(() => new Promise((done) => addEventListener('resize', done)).then(() => {}));
	await page.setViewportSize({ width: 900, height: 700 });
	await resized;
	assert.ok((await tabTo('Shift+Tab', 'before')) > 0, 'Shift+Tab passed Audiom by');
	assert.deepEqual(errors, []);
});

test('Audiom has the focus again after the figure hid its frame', { timeout: 120_000 }, async (t) => {
	const { page, errors } = await open(t);
	await page.goto(`${sdkUrl}figure.html`);
	const frame = page.frames().find((each) => each.url().endsWith('matlab.html'));
	const matlab = new Matlab(frame);
	await matlab.setup();
	await drive(matlab);
	await matlab.call('focusRuntime', { target: 'map' });
	const name = () => frame.evaluate(() => document.activeElement.innerText.trim());
	assert.equal(await name(), 'Audio map is on');
	/** Hides the frame until the focus is lost, moves the focus or not, and shows the frame. */
	const hide = async (focusBefore) => {
		await frame.evaluate(() => {
			window.lost = new Promise((done) => addEventListener('focusout', done, { once: true })).then(() => {});
		});
		await page.evaluate(() => {
			document.querySelector('iframe').style.display = 'none';
		});
		await frame.evaluate(() => window.lost);
		if (focusBefore) await page.locator('#before').focus();
		await page.evaluate(async () => {
			const each = document.querySelector('iframe');
			const shown = new Promise((done) => {
				new ResizeObserver(() => each.getClientRects().length && done()).observe(each);
			});
			each.style.display = '';
			await shown;
		});
	};

	await hide(false);
	await frame.waitForFunction(() => document.activeElement.innerText.trim() === 'Audio map is on');
	await page.keyboard.press('ArrowUp');
	await matlab.event('onAvatarChanged');

	await hide(true);
	assert.equal(await page.evaluate(() => document.activeElement.id), 'before');
	assert.deepEqual(errors, []);
});

test('the keys that the README names', { timeout: 120_000 }, async (t) => {
	const { page, errors, matlab } = await open(t);
	await page.addInitScript(() => {
		window.given = [];
		SpeechSynthesis.prototype.speak = ({ text }) => window.given.push(text);
	});
	await page.goto(`${sdkUrl}matlab.html`);
	await matlab.setup();
	await drive(matlab);
	// One feature alone, so that V has nothing to ask.
	const { source } = await import(new URL('../../toolbox/sdk/demo-park.js', import.meta.url));
	const records = source.records.slice(0, 1);
	await matlab.call('replaceSources', {
		snapshot: { sources: [{ ...source, records, recordCount: 1 }] },
		stateRevision: 2,
	});
	await matlab.call('focusRuntime', { target: 'map' });
	const spoken = () => page.evaluate(() => window.given.filter((text) => text.trim()).length);
	/** Presses an arrow key and waits until the avatar has moved. */
	const step = async (key) => {
		await page.keyboard.press(key);
		await matlab.event('onAvatarChanged');
	};
	await step('ArrowUp');
	assert.equal(await spoken(), 0, 'Audiom speaks before its sounds are on');

	const name = () => page.evaluate(() => document.activeElement.innerText.trim());
	for (let presses = 0; presses < 20 && (await name()) !== 'Enable sounds and skip to map'; presses++)
		await page.keyboard.press('Shift+Tab');
	assert.equal(await name(), 'Enable sounds and skip to map');
	await page.keyboard.press('Enter');
	await page.waitForFunction(() => document.activeElement.innerText.trim() === 'Audio map is on');
	await step('ArrowDown');
	await page.waitForFunction(() => window.given.some((text) => text.trim()));

	await page.keyboard.press('\\');
	await page.waitForFunction(() =>
		[...document.querySelectorAll('[aria-live]')].some((each) =>
			each.innerText.includes('Using your screen reader'),
		),
	);
	await page.keyboard.press('v');
	assert.deepEqual((await matlab.event('requestSelection')).keys, [records[0].key]);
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
