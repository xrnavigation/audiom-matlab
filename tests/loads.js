// Runs first in a copy of matlab.html, and tells PageLoadsTest.m who loads the page, how
// often, and what goes wrong in it. What a page says as it goes is kept in the figure's
// window, for the next page to tell.
(() => {
	const figure = window.parent;
	const frame = window.frameElement;
	figure.audiomPages ??= { frames: 0, told: [] };
	const pages = figure.audiomPages;
	let component;
	const say = (text) => {
		const line = `${new Date().toISOString().slice(14, 23)} ${text}`;
		if (component) component.sendEventToMATLAB('page', line);
		else pages.told.push(line);
	};

	if (!frame.audiomLoads) {
		frame.audiomLoads = 0;
		frame.audiomNumber = ++pages.frames;
		// Who gives the frame an address, or takes it out of the figure and puts it back.
		const watch = (what, run) =>
			function (...given) {
				const moves = what.startsWith('re') && this.contains(frame);
				if (this === frame || moves || given.some((each) => each?.contains?.(frame)))
					pages.told.push(
						`frame ${frame.audiomNumber}: ${what} ${given.filter((each) => typeof each === 'string')}, by ${new Error().stack.split('\n').slice(1, 9).join(' <')}`,
					);
				return run.apply(this, given);
			};
		const { get, set } = Object.getOwnPropertyDescriptor(figure.HTMLIFrameElement.prototype, 'src');
		Object.defineProperty(frame, 'src', { configurable: true, get, set: watch('src =', set) });
		frame.setAttribute = watch('setAttribute', frame.setAttribute);
		for (const [{ prototype }, names] of [
			[figure.Node, ['appendChild', 'insertBefore', 'removeChild', 'replaceChild']],
			[figure.Element, ['append', 'prepend', 'remove', 'replaceWith']],
		])
			for (const name of names) prototype[name] = watch(name, prototype[name]);
	}
	frame.audiomLoads++;
	const [{ type }] = performance.getEntriesByType('navigation');
	say(
		`load ${frame.audiomLoads} of frame ${frame.audiomNumber}, ${type}, ${location.href}; the figure's page is of ${new Date(figure.performance.timeOrigin).toISOString().slice(14, 23)}`,
	);
	addEventListener('pagehide', () => {
		component = undefined;
		say(`the page goes; its frame is ${frame.isConnected ? 'in' : 'not in'} the figure`);
	});
	addEventListener(
		'error',
		({ message, filename, lineno, error, target }) =>
			say(`error: ${message ?? `did not load ${target.src ?? target.href}`} ${filename ?? ''}:${lineno ?? ''} ${error?.stack ?? ''}`),
		true,
	);
	addEventListener('unhandledrejection', ({ reason }) =>
		say(`unhandled rejection: ${reason?.stack ?? reason}`),
	);

	// The page's own script defines setup after this one.
	let setup;
	Object.defineProperty(window, 'setup', {
		configurable: true,
		set: (own) => {
			setup = own;
		},
		get: () => (htmlComponent) => {
			component = htmlComponent;
			for (const line of pages.told.splice(0)) component.sendEventToMATLAB('page', line);
			say('MATLAB calls setup');
			component.addEventListener('breakPage', () =>
				setTimeout(() => {
					throw new Error('the test broke this page');
				}, 0),
			);
			setup(htmlComponent);
		},
	});
})();
