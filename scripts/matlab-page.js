// Joins this page to MATLAB: frames cross as JSON text, in events named audiom.
(() => {
	// Chromium reports a layout that takes one more frame to settle as an error of the
	// page. MATLAB throws a page with an error away, and makes a new one. This listener is
	// the first of the page, so MATLAB does not hear of it.
	addEventListener(
		'error',
		(event) => {
			if (/^ResizeObserver loop/.test(event.message)) event.stopImmediatePropagation();
		},
		true,
	);

	// Once MATLAB has replaced a page, it can deliver each event twice. So both sides
	// number their events, and leave out a number they have had. See Channel.m.
	let component;
	const waiting = [];
	const page = Math.random().toString(36).slice(2);
	let sent = 0;
	let received = 0;
	const send = (json) =>
		component.sendEventToMATLAB('audiom', { page, number: ++sent, json });
	window.audiomNative = {
		post: (json) => (component ? send(json) : waiting.push(json)),
	};
	// MATLAB calls this once, before or after the module below has run.
	window.setup = (htmlComponent) => {
		component = htmlComponent;
		component.addEventListener('audiom', ({ Data: { number, json } }) => {
			if (number <= received) return;
			received = number;
			window.audiomBridge.receive(json);
		});
		waiting.splice(0).forEach(send);
	};

	// MATLAB calls the frame "HTML Control Area", and keeps Tab out of it with a tabindex
	// that it sets again after the page has loaded.
	const frame = window.frameElement;
	if (frame) {
		const open = () => {
			if (frame.title !== 'Audiom') frame.title = 'Audiom';
			if (frame.getAttribute('tabindex') === '-1') frame.removeAttribute('tabindex');
		};
		open();
		new MutationObserver(open).observe(frame, {
			attributeFilter: ['title', 'tabindex'],
		});

		// R2023b on Linux takes the focus from the button of Audiom about when the figure has
		// settled, and leaves it on nothing. The page hears a blur that no script, key or press
		// caused. Give the focus back then, once until the next key or press, so that this ends
		// if it is taken again. Not elsewhere: a screen reader that moves to the document
		// itself looks the same to the page.
		if (/Linux/.test(navigator.userAgent)) {
			let given = false;
			// What is happening now that may take the focus away.
			let blurring = 0;
			let pressing = false;
			const leaving = new Set();
			const { blur } = HTMLElement.prototype;
			HTMLElement.prototype.blur = function () {
				blurring++;
				try {
					blur.call(this);
				} finally {
					blurring--;
				}
			};
			addEventListener(
				'mousedown',
				() => {
					given = false;
					pressing = true;
				},
				true,
			);
			addEventListener('mouseup', () => (pressing = false), true);
			addEventListener(
				'keydown',
				({ key }) => {
					given = false;
					if (key === 'Tab' || key === 'Escape') leaving.add(key);
				},
				true,
			);
			addEventListener('keyup', ({ key }) => leaving.delete(key), true);
			// The keyup or mouseup may go to another window.
			addEventListener('focus', ({ target }) => {
				if (target !== window) return;
				leaving.clear();
				pressing = false;
			}, true);
			addEventListener('focusout', ({ target, relatedTarget }) => {
				if (given || relatedTarget || blurring || pressing || leaving.size) return;
				// A message arrives once this change of the focus is complete.
				const { port1, port2 } = new MessageChannel();
				port1.onmessage = () => {
					port1.close();
					if (
						!document.hasFocus() ||
						frame.ownerDocument.activeElement !== frame ||
						document.activeElement !== document.body ||
						!target.isConnected ||
						!target.getClientRects().length ||
						target.matches(':disabled')
					)
						return;
					given = true;
					target.focus({ preventScroll: true });
				};
				port2.postMessage(null);
			});
		}
	}

	// uihtml answers 404 for mp3 and webp files, but serves png files. npm run generate
	// adds .png to the names of the refused files, and this asks for them by those names.
	const folder = new URL('.', document.baseURI).href;
	const served = (address) => {
		let url;
		try {
			url = new URL(address, document.baseURI);
		} catch {
			return address;
		}
		if (!url.href.startsWith(folder) || !/\.(mp3|webp)$/.test(url.pathname))
			return address;
		url.pathname += '.png';
		return url.href;
	};
	const { fetch } = window;
	window.fetch = (input, init) =>
		input instanceof Request
			? fetch(new Request(served(input.url), input), init)
			: fetch(served(input), init);
	const { setAttribute } = Element.prototype;
	for (const { prototype } of [HTMLMediaElement, HTMLImageElement, HTMLSourceElement]) {
		const { get, set } = Object.getOwnPropertyDescriptor(prototype, 'src');
		Object.defineProperty(prototype, 'src', {
			configurable: true,
			enumerable: true,
			get,
			set(address) {
				set.call(this, served(address));
			},
		});
		prototype.setAttribute = function (name, value) {
			setAttribute.call(this, name, name === 'src' ? served(value) : value);
		};
	}
})();
