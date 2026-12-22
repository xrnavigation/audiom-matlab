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

	start(options) {
		return this.#request({ kind: 'start', sessionId: 'test', locale: 'en', ...options });
	}

	call(method, payload) {
		return this.#request({
			kind: 'call',
			method,
			message: this.#stamp(payload),
		});
	}

	/** The payloads of all events of a name that have come and were not taken before. */
	take(name) {
		return this.#events.splice(0).filter((each) => each.name === name).map(({ payload }) => payload);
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
async function drive(matlab, options) {
	await matlab.ready;
	assert.equal(await matlab.start(options), null);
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

async function open(t, options) {
	const page = await browser.newPage(options);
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

const R2023B = {
	linux: 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/104.0.5112.102 Safari/537.36',
	windows:
		'Mozilla/5.0 (Windows NT 6.2; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/104.0.5112.102 Safari/537.36',
};
const ON = 'Audio map is on';

/** Audiom in a figure, with the focus on its map. */
async function openFigure(t, userAgent) {
	const { page, errors } = await open(t, { userAgent });
	await page.addInitScript(() => {
		window.told = [];
		for (const type of ['focus', 'blur', 'focusin', 'focusout'])
			addEventListener(type, ({ target }) => window.told.push(`${type} ${target.tagName ?? 'window'}`), true);
		// No protocol for tools clears the focus as the browser around a page can. This is
		// blur() as Chromium has it, before matlab.html puts its own around it: the page
		// hears the same events, and nothing of who did it.
		const { blur } = HTMLElement.prototype;
		window.clearFocus = () => blur.call(document.activeElement);
	});
	await page.goto(`${sdkUrl}figure.html`);
	const frame = page.frames().find((each) => each.url().endsWith('matlab.html'));
	const matlab = new Matlab(frame);
	await matlab.setup();
	await drive(matlab);
	await matlab.call('focusRuntime', { target: 'map' });
	assert.equal((await matlab.event('onFocusChanged')).within, true);
	/** Does something that takes the focus, and says what the page heard and where the focus is. */
	const lose = async (act) => {
		await frame.evaluate(() => {
			window.told.length = 0;
		});
		await act();
		// A message to the page itself comes after the one of matlab.html.
		return frame.evaluate(async () => {
			await new Promise((done) => {
				const { port1, port2 } = new MessageChannel();
				port1.onmessage = done;
				port2.postMessage(null);
			});
			const { tagName, innerText } = document.activeElement;
			return { told: window.told, focus: tagName === 'BODY' ? tagName : innerText.trim() };
		});
	};
	return { page, frame, matlab, errors, lose };
}

test('Audiom has the focus again after something outside the page took it', { timeout: 120_000 }, async (t) => {
	const { page, frame, matlab, errors, lose } = await openFigure(t, R2023B.linux);
	const clear = () => frame.evaluate(() => window.clearFocus());
	const back = ['blur BUTTON', 'focusout BUTTON', 'focus BUTTON', 'focusin BUTTON'];
	const comesBack = async (times) => {
		for (let time = 1; time <= times; time++)
			assert.deepEqual(await lose(clear), { told: back, focus: ON }, `loss ${time}`);
	};
	await comesBack(3);
	await page.keyboard.press('ArrowUp');
	await matlab.event('onAvatarChanged');
	// Five times since the last key, and then it stays away.
	await comesBack(5);
	assert.equal((await lose(clear)).focus, 'BODY');
	await matlab.call('focusRuntime', { target: 'map' });
	assert.equal((await lose(clear)).focus, 'BODY', 'only a key or a press begins again');
	await page.keyboard.press('ArrowUp');
	await matlab.call('focusRuntime', { target: 'map' });
	await comesBack(1);
	assert.deepEqual(errors, []);
});

test('MATLAB hears that the focus came back', { timeout: 120_000 }, async (t) => {
	const { frame, matlab, lose } = await openFigure(t, R2023B.linux);
	assert.equal((await lose(() => frame.evaluate(() => window.clearFocus()))).focus, ON);
	// Audiom tells a change of the focus in a task of its own, which this comes after.
	await frame.evaluate(() => new Promise((done) => setTimeout(done, 0)));
	await matlab.call('describePoint', { position: [0, 0] });
	const last = matlab.take('onFocusChanged').at(-1);
	assert.equal(last?.within ?? true, true);
});

test('Audiom does not take back a focus that the user or a script took', { timeout: 180_000 }, async (t) => {
	const { page, frame, matlab, errors, lose } = await openFigure(t, R2023B.linux);
	const again = async () => {
		await matlab.call('focusRuntime', { target: 'map' });
		assert.equal(await frame.evaluate(() => document.activeElement.innerText.trim()), ON);
	};
	const box = await page.locator('iframe').boundingBox();
	const empty = await frame.evaluate(() => {
		for (let y = 1; y < innerHeight; y += 4)
			for (let x = 1; x < innerWidth; x += 4)
				if (!document.elementFromPoint(x, y)?.closest('[tabindex], a, button, input, select, textarea, summary'))
					return { x, y };
	});
	assert.ok(empty, 'the page has no empty part');
	const press = await lose(() => page.mouse.click(box.x + empty.x, box.y + empty.y));
	assert.equal(press.focus, 'BODY', 'a click on an empty part');
	await again();
	const script = await lose(() => frame.evaluate(() => document.activeElement.blur()));
	assert.equal(script.focus, 'BODY', 'blur() by a script');
	await again();
	const outer = await lose(() => page.locator('#before').focus());
	assert.equal(outer.focus, 'BODY', 'a control of the figure');
	assert.equal(await page.evaluate(() => document.activeElement.id), 'before');
	await again();
	for (let presses = 0; presses < 100; presses++) {
		await page.keyboard.press('Tab');
		if ((await page.evaluate(() => document.activeElement.tagName)) !== 'IFRAME') break;
	}
	assert.equal((await lose(async () => {})).focus, 'BODY', 'Tab out of the frame');
	assert.equal(await page.evaluate(() => document.activeElement.id), 'after');
	assert.deepEqual(errors, []);
});

test('Audiom has the focus when the user comes back to the window', { timeout: 120_000 }, async (t) => {
	const { page, frame, matlab, lose } = await openFigure(t, R2023B.linux);
	// Playwright tells every page that its window has the focus, whatever becomes of it.
	const devtools = await page.context().newCDPSession(page);
	await devtools.send('Emulation.setFocusEmulationEnabled', { enabled: false });
	const { windowId } = await devtools.send('Browser.getWindowForTarget');
	const show = (windowState) =>
		devtools.send('Browser.setWindowBounds', { windowId, bounds: { windowState } });
	const away = await lose(() => show('minimized'));
	assert.equal(await frame.evaluate(() => document.hasFocus()), false);
	assert.deepEqual(away, {
		told: ['blur BUTTON', 'focusout BUTTON', 'blur window'],
		focus: 'Start Audio Map',
	});
	const back = await lose(async () => {
		await show('normal');
		await page.bringToFront();
	});
	assert.deepEqual(back, {
		told: ['focus window', 'focus BUTTON', 'focusin BUTTON'],
		focus: ON,
	});
	await page.keyboard.press('ArrowUp');
	await matlab.event('onAvatarChanged');
});

test('elsewhere than on Linux a lost focus stays lost', { timeout: 120_000 }, async (t) => {
	const { frame, lose } = await openFigure(t, R2023B.windows);
	const lost = await lose(() => frame.evaluate(() => window.clearFocus()));
	assert.deepEqual(lost, { told: ['blur BUTTON', 'focusout BUTTON'], focus: 'BODY' });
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

test('the buttons for a touch screen, and without them', { timeout: 120_000 }, async (t) => {
	const names = async (options) => {
		const { page, errors, matlab } = await open(t, { hasTouch: true, isMobile: true });
		await page.goto(`${sdkUrl}matlab.html`);
		await matlab.setup();
		await drive(matlab, options);
		assert.deepEqual(errors, []);
		const buttons = await page.getByRole('button').all();
		const all = await Promise.all(
			buttons.map(async (each) => (await each.getAttribute('aria-label')) ?? (await each.innerText()).trim()),
		);
		return all.filter((name) => /^(Up|Down|Left|Right|Menu|Jump to GPS Location|Type Command)\b/i.test(name));
	};
	const shown = await names({ hideTouchControls: false });
	for (const name of ['Up', 'Down', 'Left', 'Right', 'Menu', 'Jump to GPS Location', 'Type Command'])
		assert.ok(shown.some((each) => each.startsWith(name)), `${name} is not in ${shown}`);
	assert.deepEqual(await names({ hideTouchControls: true }), []);
});

test('setup after the module has run', { timeout: 120_000 }, async (t) => {
	const { page, errors, matlab } = await open(t);
	await page.goto(`${sdkUrl}matlab.html`);
	await page.waitForFunction(() => window.audiomBridge);
	await matlab.setup();
	await drive(matlab);
	assert.deepEqual(errors, []);
});
