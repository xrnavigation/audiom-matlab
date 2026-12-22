// Joins this page to MATLAB: frames cross as JSON text, in events named audiom.
(() => {
	let component;
	const waiting = [];
	const send = (json) => component.sendEventToMATLAB('audiom', json);
	window.audiomNative = {
		post: (json) => (component ? send(json) : waiting.push(json)),
	};
	// MATLAB calls this once, before or after the module below has run.
	window.setup = (htmlComponent) => {
		component = htmlComponent;
		component.addEventListener('audiom', (event) =>
			window.audiomBridge.receive(event.Data),
		);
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
