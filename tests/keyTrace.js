// Runs in a copy of matlab.html, after its own script, and tells keyTrace.m what every key
// does in Audiom, as text in events named trace.
{
	const { setup } = window;
	window.setup = (component) => {
		const { sendEventToMATLAB } = component;
		const tell = (text) =>
			sendEventToMATLAB.call(component, 'trace', `${Math.round(performance.now())} ms ${text}`);
		const words = (element) => element?.innerText?.trim().replace(/\s+/g, ' ').slice(0, 80) ?? '';
		const state = () => {
			const place = [...document.querySelectorAll('p')].map(words).find((text) => /\d; /.test(text));
			const open = [...document.querySelectorAll('dialog[open], [role=dialog], [role=menu], [role=listbox]')]
				.filter((each) => each.getClientRects().length)
				.map((each) => `${each.tagName} ${words(each)}`);
			return `at ${place}; focus on ${document.activeElement?.tagName} "${words(document.activeElement)}", ` +
				`in the page ${document.hasFocus()}; open: ${open.join(', ') || 'nothing'}`;
		};
		for (const type of ['keydown', 'keyup'])
			addEventListener(
				type,
				(event) => {
					const mods = ['Shift', 'Control', 'Alt', 'AltGraph', 'Meta', 'CapsLock', 'NumLock', 'ScrollLock']
						.filter((name) => event.getModifierState(name));
					tell(`${type} "${event.key}" ${event.code}, repeat ${event.repeat}, modifiers [${mods}], ${state()}`);
					// After the listeners of Audiom.
					setTimeout(() => tell(`after ${type} "${event.key}": prevented ${event.defaultPrevented}, ${state()}`), 0);
				},
				true,
			);
		// The frame of this page and everything around it, up to the outermost page.
		const around = [];
		for (let each = window.frameElement; each; ) {
			around.push(each);
			each = each.parentElement ?? each.ownerDocument.defaultView.frameElement;
		}
		const label = (element) => `${element.tagName}#${element.id}.${String(element.className).slice(0, 60)}`;
		const styleOf = (element) => element.ownerDocument.defaultView.getComputedStyle(element);
		const frameState = () => {
			const { width, height } = around[0]?.getBoundingClientRect() ?? {};
			const hidden = around.filter((each) => styleOf(each).display === 'none').map(label);
			return `frame ${width} x ${height}, not displayed: ${hidden.join(', ') || 'none'}`;
		};
		for (const type of ['focus', 'blur', 'focusin', 'focusout'])
			addEventListener(
				type,
				({ target }) =>
					tell(
						`${type} of ${target.tagName ?? 'the window'}, in the document ${target.isConnected}, ` +
							`boxes ${target.getClientRects?.().length}, ${target.tagName && getComputedStyle(target).visibility}; ` +
							`${frameState()}; from ${new Error().stack.split('\n').slice(2).join(' | ') || 'no script'}`,
					),
				true,
			);
		addEventListener('resize', () => tell(`resize to ${innerWidth} x ${innerHeight}`));
		const changes = (records) => {
			for (const { type, target, attributeName, oldValue, removedNodes, addedNodes } of records) {
				// Audiom writes one style again in every frame.
				if (type === 'attributes' && target.getAttribute(attributeName) === oldValue) continue;
				tell(
					type === 'attributes'
						? `${label(target)} has ${attributeName} "${target.getAttribute(attributeName)}", had "${oldValue}"`
						: `${label(target)} lost [${[...removedNodes].map((each) => each.nodeName)}], got [${[...addedNodes].map((each) => each.nodeName)}]`,
				);
			}
		};
		for (const each of around) {
			const view = each.ownerDocument.defaultView;
			new view.MutationObserver(changes).observe(each, { attributes: true, attributeOldValue: true });
		}
		if (around[0])
			new around[0].ownerDocument.defaultView.ResizeObserver(() => tell(frameState())).observe(around[0]);
		// The focused button, and what it is in.
		addEventListener('focusin', ({ target }) => {
			for (let each = target; each; each = each.parentElement)
				new MutationObserver(changes).observe(each, { attributes: true, attributeOldValue: true, childList: true });
		}, { once: true });
		addEventListener('error', ({ message }) => tell(`error: ${message}`), true);
		addEventListener('unhandledrejection', ({ reason }) => tell(`unhandled rejection: ${reason?.stack ?? reason}`));
		const { error } = console;
		console.error = (...said) => {
			tell(`console.error: ${said.map((each) => each?.stack ?? String(each)).join(' ')}`);
			error.apply(console, said);
		};
		const post = window.audiomNative.post;
		window.audiomNative.post = (json) => {
			const { kind, id, event } = JSON.parse(json);
			tell(`sends ${kind} ${event ?? ''} ${id ?? ''}`);
			post(json);
		};
		component.addEventListener('audiom', ({ Data: { number, json } }) => {
			const { kind, id, method } = JSON.parse(json);
			tell(`gets message ${number}: ${kind} ${method ?? ''} ${id ?? ''}`);
		});
		component.addEventListener('traceState', () => tell(`now: ${state()}`));
		setup(component);
	};
}
