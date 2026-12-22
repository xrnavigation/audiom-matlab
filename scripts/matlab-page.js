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
		// Chromium takes the focus from an element once the frame is not displayed, and does
		// not give it back. Do that when the frame is displayed again, unless the focus has
		// gone elsewhere since.
		addEventListener('focusout', ({ target }) => {
			if (frame.getClientRects().length) return;
			const figure = frame.ownerDocument;
			const shown = new figure.defaultView.ResizeObserver(() => {
				if (!frame.getClientRects().length) return;
				shown.disconnect();
				if (figure.activeElement === frame && document.activeElement === document.body)
					target.focus({ preventScroll: true });
			});
			shown.observe(frame);
		});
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
