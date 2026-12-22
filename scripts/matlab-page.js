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
})();
