// Runs in a copy of matlab.html, after its own script, and tells UihtmlTest.m what the
// web view of uihtml can do. Every check sends one event named probe, with JSON text.
(() => {
	let component;
	const setup = window.setup;
	const report = (check, ok, detail) =>
		component.sendEventToMATLAB('probe', JSON.stringify({ check, ok, detail }));
	const check = async (name, run) => {
		try {
			const { ok, detail } = await run();
			report(name, ok, detail);
		} catch (error) {
			report(name, false, `${error?.name}: ${error?.message ?? error}`);
		}
	};
	const problem = (kind) => (event) =>
		component?.sendEventToMATLAB(
			'probeProblem',
			`${kind}: ${event.message ?? event.reason ?? event.blockedURI ?? event.type}`,
		);
	addEventListener('error', problem('error'));
	addEventListener('unhandledrejection', problem('unhandled rejection'));
	addEventListener('securitypolicyviolation', problem('content security policy'));

	function frame() {
		if (window.top === window) return 'the page is the top window';
		try {
			return window.frameElement.cloneNode(false).outerHTML;
		} catch (error) {
			return `another origin holds the frame (${error.name})`;
		}
	}
	const environment = () => ({
		ok: true,
		detail: JSON.stringify({
			address: location.href,
			base: document.baseURI,
			origin: window.origin,
			secure: window.isSecureContext,
			browser: navigator.userAgent,
			frame: frame(),
			focus: document.hasFocus(),
			voices: window.speechSynthesis?.getVoices().length ?? 'no speech synthesis',
		}),
	});

	/** One mp3 file under several names, asked for by the names themselves. */
	async function tryNames(names) {
		for (const name of names) {
			let said;
			try {
				const { status, response } = await request(`names/${name}`, 'arraybuffer');
				said = `status ${status}, ${response.byteLength} bytes`;
				if (status === 200) {
					const decoder = new OfflineAudioContext(1, 1, 44100);
					const { duration } = await decoder.decodeAudioData(response);
					said += `, ${duration.toFixed(3)} seconds of sound`;
				}
			} catch (error) {
				said = `${said}, ${error}`;
			}
			component.sendEventToMATLAB('probeNote', `the same mp3 bytes as ${name}: ${said}`);
		}
	}

	async function readFiles(files) {
		let seconds = 0;
		const kinds = {};
		const decoder = new OfflineAudioContext(1, 1, 44100);
		const read = async ({ path, size }) => {
			const extension = path.split('.').at(-1);
			kinds[extension] ??= { files: 0, loaded: 0, decoded: 0, problems: [] };
			const kind = kinds[extension];
			kind.files++;
			try {
				const response = await fetch(path);
				const bytes = await response.arrayBuffer();
				if (!response.ok || bytes.byteLength !== size)
					throw new Error(`status ${response.status}, ${bytes.byteLength} of ${size} bytes`);
				kind.loaded++;
				if (extension === 'json') JSON.parse(new TextDecoder().decode(bytes));
				if (extension === 'mp3') {
					const { duration } = await decoder.decodeAudioData(bytes);
					if (!(duration > 0)) throw new Error('no sound in it');
					seconds += duration;
				}
				if (['json', 'mp3'].includes(extension)) kind.decoded++;
			} catch (error) {
				if (kind.problems.length < 5) kind.problems.push(`${path}: ${error}`);
			}
		};
		const waiting = [...files];
		await Promise.all(
			Array.from({ length: 6 }, async () => {
				while (waiting.length) await read(waiting.shift());
			}),
		);
		for (const [extension, { files: all, loaded, decoded, problems }] of Object.entries(kinds)) {
			const said = problems.length ? `; ${problems.join('; ')}` : '';
			report(`fetch ${extension}`, loaded === all, `${loaded} of ${all} files loaded${said}`);
			if (['json', 'mp3'].includes(extension))
				report(`decode ${extension}`, decoded === all, `${decoded} of ${all} files decoded${said}`);
		}
		component.sendEventToMATLAB('probeNote', `${seconds.toFixed(1)} seconds of sound decoded`);
	}

	const loads = (element, event, address) =>
		new Promise((resolve) => {
			element.addEventListener(event, () => resolve({ ok: true, detail: event }));
			element.addEventListener('error', () =>
				resolve({ ok: false, detail: element.error?.message ?? 'error' }),
			);
			element.src = address;
		});
	const request = (address, type) =>
		new Promise((resolve) => {
			const xhr = new XMLHttpRequest();
			xhr.addEventListener('loadend', () => resolve(xhr));
			xhr.open('GET', address);
			xhr.responseType = type;
			xhr.send();
		});

	async function run({ files, names }) {
		// Together, so that a check that never ends does not hide the others.
		await Promise.all([
			check('environment', environment),
			check('dynamic import of an ES module', async () => {
				const module = await import(new URL('audiom.js', document.baseURI));
				const type = typeof module.startNativeBridge;
				return { ok: type === 'function', detail: `startNativeBridge is a ${type}` };
			}),
			check('img of SVG', () => loads(new Image(), 'load', 'icons/eye.svg')),
			check('img of WebP', () =>
				loads(new Image(), 'load', files.find(({ path }) => path.endsWith('.webp')).path),
			),
			check('audio element of mp3', () =>
				loads(new Audio(), 'loadedmetadata', files.find(({ path }) => path.endsWith('.mp3')).path),
			),
			check('AudioContext', () => {
				const { state, sampleRate } = new AudioContext();
				return { ok: true, detail: `${state} at ${sampleRate} Hz` };
			}),
			check('localStorage', () => {
				localStorage.setItem('probe', 'kept');
				return { ok: localStorage.getItem('probe') === 'kept', detail: 'written and read' };
			}),
			readFiles(files),
			tryNames(names),
		]);
		component.sendEventToMATLAB('probeDone', '');
	}

	window.setup = (htmlComponent) => {
		component = htmlComponent;
		const numbers = [];
		component.addEventListener('probeOrder', (event) => numbers.push(event.Data));
		component.addEventListener('probeOrderEnd', (event) => {
			const wrong = numbers.findIndex((number, index) => number !== index);
			report(
				'events to the page keep their order',
				numbers.length === event.Data && wrong < 0,
				`${numbers.length} of ${event.Data} arrived before the last one; ${wrong < 0 ? 'in order' : `number ${numbers[wrong]} at place ${wrong}`}`,
			);
		});
		component.addEventListener('probeEcho', (event) =>
			component.sendEventToMATLAB('probeEcho', event.Data),
		);
		component.addEventListener('probeFiles', (event) => run(JSON.parse(event.Data)));
		setup(htmlComponent);
		for (let number = 0; number < 1000; number++)
			component.sendEventToMATLAB('probeOrder', number);
		component.sendEventToMATLAB('probeReady', '');
	};
})();
