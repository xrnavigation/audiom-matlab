// The park the example pages show: where the map opens, and each area's polygon.
const square = (west, south, size) => [
	[
		[west, south],
		[west + size, south],
		[west + size, south + size],
		[west, south + size],
		[west, south],
	],
];

export const center = [-122.143, 47.6495];
export const areas = {
	park: square(-122.1436, 47.6491, 0.0012),
	fountain: square(-122.1431, 47.6496, 0.0002),
	cafe: square(-122.1428, 47.6492, 0.0003),
};

// The same park as a contract host sends it. The records say only `label` and `kind`.
// The rules turn those into the name and rule type Audiom speaks and sounds, and leave
// the cafe out of the audio map.
const ofKind = (kind, output) => ({
	filter: ['==', ['get', 'kind'], kind],
	output: { ruleName: kind, ruleType: kind, name: ['get', 'label'], ...output },
});
export const rules = {
	version: 2,
	rules: [ofKind('park'), ofKind('fountain'), ofKind('cafe', { exclude: true })],
};
const record = (recordId, label) => ({
	key: { mainDataSourceId: 'demo', backingLayerId: 'areas', recordId },
	attributes: { label, kind: recordId },
	geometry: { type: 'Polygon', coordinates: areas[recordId] },
});
const records = [
	record('park', 'Demo Park'),
	record('fountain', 'Fountain'),
	record('cafe', 'Corner Cafe'),
];
/** Uses the rules the host pushed under the name `demo-park`. */
export const source = {
	id: 'areas',
	name: 'Demo park',
	geometryFamily: 'polygon',
	mapType: 'standard',
	rulesRef: { type: 'pushed', name: 'demo-park' },
	disposition: 'bound',
	recordCount: records.length,
	status: { type: 'complete' },
	records,
};
