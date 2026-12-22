// Runs in a copy of matlab.html, after its own script, and tells focusTrace.m each time
// the focus goes or comes, in this page and in the pages around it, and what came before.
{
	const { setup } = window;
	window.setup = (component) => {
		const { sendEventToMATLAB } = component;
		const tell = (text) =>
			sendEventToMATLAB.call(component, 'trace', `${Date.now()} ${Math.round(performance.now())} ms ${text}`);
		const name = (element) =>
			element?.tagName
				? `${element.tagName}#${element.id}.${String(element.className).slice(0, 40)}`
				: element?.nodeName ?? 'window';
		const from = () => new Error().stack.split('\n').slice(3, 9).map((line) => line.trim()).join(' | ') || 'no script';
		const views = [['page', window]];
		for (let view = window; view.frameElement; ) {
			view = view.parent;
			views.push([`figure${views.length}`, view]);
		}
		const state = () =>
			views.map(([where, { document }]) => `${where} ${name(document.activeElement)} ${document.hasFocus()}`).join(', ');
		tell(`${navigator.userAgent}; ${state()}`);
		for (const [where, view] of views) {
			for (const type of ['focusin', 'focusout', 'focus', 'blur'])
				view.addEventListener(
					type,
					({ target, relatedTarget }) =>
						tell(
							`${where}: ${type} of ${name(target)}, other ${relatedTarget ? name(relatedTarget) : 'none'}; ` +
								`now ${state()}; given back ${window.returns}; from ${from()}`,
						),
					true,
				);
			for (const type of [
				'pointerdown', 'pointerup', 'mousedown', 'mouseup', 'mousemove', 'mouseenter', 'touchstart',
				'keydown', 'keyup', 'selectionchange', 'visibilitychange', 'resize',
			]) {
				let left = type === 'mousemove' || type === 'mouseenter' ? 10 : 100;
				view.addEventListener(
					type,
					({ target, key, clientX, clientY, buttons, isTrusted }) => {
						if (left-- <= 0) return;
						const what = key ?? (clientX === undefined ? '' : `at ${clientX}, ${clientY}, buttons ${buttons}`);
						tell(`${where}: ${type} ${what} on ${name(target)}, trusted ${isTrusted}`);
					},
					true,
				);
			}
			const wrap = (holder, method, of) => {
				const own = holder[method];
				holder[method] = function (...given) {
					tell(`${where}: ${of}${method}() of ${name(this)} from ${from()}`);
					return own.apply(this, given);
				};
			};
			wrap(view.HTMLElement.prototype, 'focus', '');
			wrap(view.HTMLElement.prototype, 'blur', '');
			wrap(view, 'focus', 'window.');
			wrap(view, 'blur', 'window.');
			wrap(view.Selection.prototype, 'removeAllRanges', 'selection.');
		}
		// Takes the focus as the browser around the page can: see probe.js.
		component.addEventListener('traceClear', () => {
			const other = document.body.appendChild(document.createElement('iframe'));
			const { blur } = other.contentWindow.HTMLElement.prototype;
			other.remove();
			tell(`takes the focus from ${name(document.activeElement)}`);
			blur.call(document.activeElement);
		});
		component.addEventListener('traceState', () => tell(`now ${state()}; given back ${window.returns}`));
		setup(component);
	};
}
