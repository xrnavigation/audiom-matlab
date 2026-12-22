# Audiom SDK

Audiom adds keyboard navigation, speech, and spatial sound to a map. Your
application supplies the map data and owns the visual map. Audiom presents the
audio and text interface inside a container you choose.

[Try the browser example](https://www.audiom.net/sdk/index.html) or
[download the complete browser SDK](https://www.audiom.net/sdk/audiom-sdk.zip).
The download includes `audiom.js`, its lazy chunks, translations, icons, sounds,
two working pages (`index.html`, and `contract.html` for the host map contract),
`native.html` for a native app's web view, and the JSON Schemas of the contract
and of the native app's messages. Keep those files together when deploying it.

## Choose an integration

- **Browser module:** works with plain JavaScript or any framework. It includes
  its renderer. Serve the SDK folder from your site or a CDN; a Node or Next.js server
  is not required. The example uses only its supplied data and static assets.
- **React package:** `@xrnavigation/audiom-runtime/react` uses your application's
  React and ReactDOM. Its current peer requirements are `^18.2.0 || ^19.0.0`. Confirm your
  framework's versions before choosing this entry point.
- **Host map contract:** for an application that draws its own map from its own
  records. It is in the same browser module, and in the npm package. See the
  "Host map contract" section below.
- **Native app:** load `native.html` in a web view and exchange JSON messages with
  it. See "Native apps" below.
- **Existing iframe embeds:** use the [embed guide](https://www.audiom.net/sdk/embedding). Their
  postMessage interface is separate from this browser module API.

## Browser quick start

Extract the download into a folder such as `/vendor/audiom/`. Serve it over HTTP
or HTTPS, then mount Audiom after your container exists:

```html
<div id="audio-map" style="height: 480px"></div>
<script type="module">
  import { createAudiom, lngLat } from '/vendor/audiom/audiom.js';

  const map = {
    name: 'A small park',
    mapOptions: {
      center: lngLat(-122.143, 47.6495),
      zoom: 18,
      moveDistance: 5,
    },
    layers: [{
      id: 'park',
      name: 'Park',
      source: {
        type: 'FeatureCollection',
        properties: { mapType: 'standard' },
        features: [{
          type: 'Feature',
          id: 'park-area',
          properties: { name: 'Demo Park', ruleType: 'park' },
          geometry: {
            type: 'Polygon',
            coordinates: [[
              [-122.1436, 47.6491],
              [-122.1424, 47.6491],
              [-122.1424, 47.6503],
              [-122.1436, 47.6503],
              [-122.1436, 47.6491],
            ]],
          },
        }],
      },
    }],
  };

  const audiom = await createAudiom(document.getElementById('audio-map'), {
    map,
    instanceId: 'park-controls',
    assetBase: '/vendor/audiom',
    locale: 'en',
    locales: ['en', 'de'],
    requestViewpoint: ({ position, heading }) => {
      // Update your visual map's camera here, if it should follow the avatar.
      console.log('Camera target:', position, heading);
    },
  });

  console.log(audiom.getWorldInfo());
  console.log(audiom.getAvatar());
  const unsubscribe = audiom.onAvatarChanged((state) => {
    console.log('Avatar changed:', state);
  });

  // Call from your own focus or navigation control:
  // audiom.focus();
  // audiom.moveAvatar(lngLat(-122.143, 47.6497));

  // When your application removes the viewer:
  // unsubscribe();
  // audiom.destroy();
</script>
```

The supplied data is GeoJSON with Audiom properties such as `name` and `ruleType`.
This entry point receives a prepared map; it does not evaluate a ruleset or load
a datasource URL from the options above. Its center is the starting view and
avatar position, not a filter that removes data outside the camera.

Use Audiom's enable-sounds control when you are ready to listen. `focus()` moves
keyboard focus; it does not enable sound or speech. A browser may require a user
gesture before it permits audio.

## Hosting the assets

`assetBase` is the folder containing `locales/`, `icons/`, `branding/`, `audio/`,
`default/`, and the `Audiom_Logo.ico` used by map exports.
It can be a root-relative path, such as `/vendor/audiom`, or a full HTTP(S) URL,
such as `https://cdn.example.com/audiom`. Trailing slashes are accepted. Use one
of those forms rather than a protocol-relative URL or a bare relative path.
The default is the host's root, not the directory containing the JavaScript.

For a CDN, serve the JavaScript, JSON, icons and audio with appropriate content
types and cross-origin access. Audiom's `/sdk/` files and the provided static
demo server enable public cross-origin reads. Custom CDN settings remain the
host application's responsibility.

The `default/` pack supplies UI, footsteps, sonar and route sounds. It is needed
alongside the selected `audio/` pack. Set `soundpack` to choose another pack.
Every cue the selected pack lacks loads from `<assetBase>/default`, or from
`defaultSoundpack` when you supply it.

If no sound pack manifest can be fetched, the map still opens and speaks
without sounds, and the runtime reports "Audiom could not load audio". The
next time sound is turned on, the runtime fetches the manifest again.

The JavaScript installs its own scoped styles. No separate stylesheet link is
required. It renders no visual map and loads no MapLibre or Next.js runtime.

For geographic maps, use SVG, GeoJSON, KML or KMZ in the viewer's export menu.
Its PNG, JPEG, WebP, PDF and print options currently depend on the standalone
visual renderer. Custom-coordinate maps use vector artwork for those formats.

## Factory options

`createAudiom(container, options)` returns a promise for an instance. It resolves
when the world and its keyboard control are ready. Audio and optional UI can
continue loading after that. Startup rejects if translations or setup fail, or
if the world and control are not ready within 30 seconds; failed startup releases
the container and instance ID.

- `map`: required prepared map, as shown above.
- `instanceId`: stable, unique ID for this viewer's preferences and bookmarks.
  Defaults to the container ID. Unnamed containers use numbered default IDs;
  supply explicit IDs when creation order can change.
- `assetBase`: asset folder described above.
- `soundpack`: selected sound-pack URL; defaults to `<assetBase>/audio`.
- `defaultSoundpack`: URL of the pack that supplies every cue the selected pack
  lacks, such as interface and route sounds; defaults to `<assetBase>/default`.
- `locale`: initial language; defaults to `en`.
- `locales`: languages offered by the viewer; defaults to the initial language.
- `translations`: viewer translation JSON supplied for the initial locale.
- `translationResources`: viewer bundles keyed by locale, for example
  `{ en: englishBundle, de: germanBundle }`. Supply English for fallback as well.
  Bundles not supplied by the host load from
  `<assetBase>/locales/<locale>/viewer.json`.
- `hideWelcome`: hides the built-in welcome banner when true.
- `hideTouchControls`: leaves out the arrow, Menu, GPS and Type Command buttons
  that the viewer shows on a touch screen, when true. Use it when your
  application has buttons of its own.
- `query`: viewer options as strings, such as `{ displayMode: 'desktop' }`.
  This does not load data sources.
- `requestViewpoint`: receives `{ position, heading }` initially and after avatar
  changes. Your application decides how to update its visual map.
- `onNavigate`: receives navigation requests from the viewer. Your application
  handles them; Audiom does not navigate the host page itself.

Duplicate active container or instance IDs are rejected. Each instance owns its
stores, language, focus handling, storage namespace and audio.

## Instance API

The methods below are synchronous except for `enableSounds()`. Creation is
asynchronous. Stop using an instance after `destroy()`.
Treat returned state as read-only. The `instanceId` property reports the ID
assigned to this viewer. `lngLat(longitude, latitude)` constructs a typed pair;
it does not convert projected coordinates to longitude and latitude.

### `getWorldInfo()`

Returns `{ bbox, crs, mapType, featureCount }`. `bbox` is the loaded data's extent
in the declared CRS; `crs` is that identifier or `null`, rather than a guaranteed
numeric EPSG code. `featureCount` counts world features, including any derived
map structures. It is not necessarily the number of input GeoJSON features.

### `getAvatar()`

Returns `{ position, heading }`. Geographic positions use `[longitude, latitude]`
in degrees. Heading is degrees clockwise from north. The example and the
`LngLat` helpers are for geographic maps; projected or custom coordinate inputs
need an explicit projection contract with the host.

### `moveAvatar(position)`

Moves the avatar using an external `[longitude, latitude]` position. In typed
code, construct it with `lngLat(longitude, latitude)`. Do not pass `[latitude,
longitude]` or internal world coordinates.

### `getEnclosingFeatures()`

Returns the features enclosing the avatar as objects with `id`, `name`, `type`
and `properties`. This is the current available spatial query, not a general
query over an arbitrary region or an unloaded dataset.

### `executeCommand(name)`

Runs a map command, such as `up`, `down`, `left`, `right` or `openMainMenu`.
Command behavior depends on the map and current menu. Unknown command names
throw an error.

### `onAvatarChanged(listener)`

Subscribes to position or heading changes and returns an unsubscribe function.
It does not send the initial state: call `getAvatar()` for that. Destroying the
viewer removes its listeners.

### `enableSounds()`

Returns a promise that enables this instance's sounds and requests audio-context
activation. It preserves the selected speech mode and keyboard focus. Call it
from a user interaction; browser audio policies can still require a gesture
inside an iframe. Rejected activation rejects the promise.

### `focus()`

Moves focus to the control that receives movement keys. Use it when the user
chooses to enter the audio map, rather than stealing focus during page load.

### `destroy()`

Disposes the viewer and its listeners and closes its audio engine. It is safe
to call more than once. The container and instance ID can then be reused.

## Host map contract

Use the message contract instead of `createAudiom` when your application draws
its own map from its own records, as the Experience Builder widget does. Your
host sends those records, the rules that name and sound them, and changes such as
selection, floor and extent, and the runtime sends events back. With
`createAudiom` you supply one prepared map, and no rules are evaluated.

The contract is version 1.5. The browser module exports its in-page runtime,
`createInProcessRuntime(config, host)`, with `CONTRACT_VERSION`,
`compatibleVersion`, `RuntimeError` and `ERROR_CODES`. In the npm package the
runtime is in `@xrnavigation/audiom-runtime/in-process` and the others are in
`@xrnavigation/audiom-runtime/contract`.

[Try the contract example](https://www.audiom.net/sdk/contract.html): a plain HTML page whose source,
with the records and rules in `demo-park.js`, is a complete host. The download
includes it as `contract.html`, with the
[contract JSON Schema](https://www.audiom.net/sdk/schemas/contract-1.5.json) in `schemas/`. The schema's
`methods` and `events` keys list every call and event with its request and result,
for a code generator.

### Messages

Every call, event and answer is one envelope:

```js
{ sessionId: 'my-session', hostViewGeneration: 0, sequence: 0, payload: {} }
```

`sessionId` is the one you gave in `config`. `sequence` is yours to count: each
message you send, whether a call or the answer to an event, has a higher number
than the one before. `hostViewGeneration` starts at `config.hostViewGeneration`
(0 when absent) and never goes down. A call from another session, or with an old
sequence or generation, rejects with the code `stale`.

Each method returns a promise of an envelope holding its result. A call the runtime
refuses rejects with a `RuntimeError` whose `code` is one of `ERROR_CODES`; an
error your own `resolveRules` throws reaches you as you threw it. A usual start is:

1. `hello({ product, version, contractVersion, capabilities })`, with the contract
   version your host is written for, such as `'1.5'`. It answers the runtime's own
   version, and rejects with `incompatibleVersion` when the runtime is older than
   your host or has another major version.
2. `setRules({ name, rules })`, if your host holds its rules.
3. `replaceSources({ snapshot, stateRevision })`, with every source and its
   records. The first one opens the map. Each later one needs a higher
   `stateRevision`.
4. `moveAvatar({ move: { type: 'step', direction: 'up' } })` and the other calls,
   as your users act.

These are the payloads; each travels in an envelope. The schema lists every method
with its payload and result, and the README of the npm package explains how the
audio map responds to them.

### Configuration

- `sessionId` and `container`: required. The viewer mounts in `container`.
- `resolveRules(rulesRef, mapType)`: required. See the next section.
- `options`: the factory options above, without `map` and `requestViewpoint`. Set
  `assetBase` here.
- `start`: `[longitude, latitude]` where the map opens; defaults to the centre of
  the first snapshot's features, or of the navigation extent when it has none.
- `announce(text)`: speaks the runtime's own announcements, such as the answer to
  a selection request; defaults to the viewer's speech.
- `hostViewGeneration`: described above.

### Supplying rules

Rules are layerloader ruleset JSON. Each source names its rules in `rulesRef`:

- `{ type: 'pushed', name }` uses the ruleset your host sent with
  `setRules({ name, rules })`. Pushing a name again replaces that ruleset for later
  calls; a source already applied keeps its rules until the next
  `replaceSources`.
- `{ type: 'url', url }` and `{ type: 'managed', id }` go to your
  `config.resolveRules`, which returns a promise of the ruleset.
- `null` applies no rules: the records' own `name` and `ruleType` attributes are
  used.

Audiom serves rulesets as JSON, readable from any origin, at
`https://www.audiom.net/rules/<slug>.json` and, by numeric ID, at
`https://www.audiom.net/rules/id/<id>.json`. A ruleset that is not public needs
your API key, in an `X-API-Key` header or an `apiKey` query parameter. For
example:

```js
const resolveRules = async (rulesRef) => {
  const url = rulesRef.type === 'url'
    ? rulesRef.url
    : `https://www.audiom.net/rules/id/${rulesRef.id}.json`;
  const response = await fetch(url);
  if (!response.ok) throw new Error(`No rules at ${url}`);
  return response.json();
};
```

### OpenStreetMap around your records

`setBaseLayer` loads the streets, buildings and places of OpenStreetMap around the
avatar, and more as it moves, so that users can walk past your own records:

```js
setBaseLayer({
  layer: {
    type: 'osm',
    serverUrl: 'https://overpass.example.com/api/interpreter',
    rulesRef: { type: 'pushed', name: 'streets' },
  },
});
```

Call it before the first `replaceSources` or at any later time. It stays until you
set another, or `{ layer: null }`.

- You choose the server, an Overpass API interpreter. There is no default, and
  Audiom asks no other. It must answer in OSM XML and allow your page's origin
  (CORS), including the `User-Agent` request header, which Firefox and Safari ask
  about first.
- Each area is 0.005 degrees on a side, about 556 m north to south and narrower
  east to west away from the equator. Every open map asks your server for nine
  areas at the start, at most two at a time, and for three to five more each time
  the avatar enters another area. Check that the server's limits allow that for
  all your users together.
- `rulesRef` works as it does for a source, and names and sounds the features from
  their OpenStreetMap tags. If the rules or the address cannot be used, the call
  rejects with `hostError` and the previous layer stays.
- `setNavigationExtent({ extent: [west, south, east, north] })` limits how far the
  avatar can go.
- The legend lists the layer as "OpenStreetMap", where users can turn it off, and
  shows the credit "© OpenStreetMap contributors". Keep that credit visible.
- `describePoint` gives these features `key: null`, and they send no entered or
  exited events.
- If the server fails, you receive `onRuntimeError` with the code
  `runtimeUnreachable`, and your own records keep working.

### Events your host answers

`host` is an object with one method per event. Each receives an envelope and
returns a promise of an envelope. Unless stated otherwise the answer's payload is
`{ status: 'applied' }`.

- `onAvatarChanged({ position, orientation, visualState })`: after each move or
  turn. `visualState` is currently always `null`.
- `requestViewpoint({ center, scale, rotation })`: when the map opens and after
  each move or turn, for a visual map that follows the avatar. `scale` and
  `rotation` are currently always `null`: keep your own.
- `onFeatureEntered({ key })` and `onFeatureExited({ key })`: the record the avatar
  is now in, or no longer in: after a move, when the map opens, and when new
  records or another floor change what is under it.
- `onFocusChanged({ within })`: keyboard focus entered or left the container.
- `onActivationRequired({ kind })`: the browser is holding sound back. Call
  `resumeAudio({})` from a click or key press.
- `onRuntimeStatus({ status })`: `transportReady`, `loading`, `ready`, `suspended`
  or `destroyed`.
- `onRuntimeError({ code, message, detail })`: something failed, such as a sound
  pack.
- `onRuntimeErrorCleared({ code, message })`: that failure has passed. Sent to
  hosts that said `hello` with 1.2 or newer.
- `onStyleChanged({ statistic, styleMode, labels, floor, hiddenSources })`: what to
  paint on your own map. Sent to hosts that said `hello` with 1.1 or newer. Leave
  this method out if you do not paint Audiom's styles: with it, the viewer keeps
  its colour, pattern and label toggles for your map.
- `requestSelection({ op, keys, baseRevision })`: answer
  `{ status: 'accepted' or 'rejected', selectionRevision }`.
- `requestHostFocus({ target })`: move focus to your map, and answer
  `{ status: 'focused' }` or `{ status: 'blocked' }`.

The runtime sends the last two only when your own code calls
`runtime.requestSelection(op, keys)` or `runtime.requestHostFocus()`.

### Native apps

`native.html` in the download runs the contract over JSON strings, for an app that
shows Audiom in a web view. Serve the whole folder to the web view and write no
JavaScript beyond the two ends of the channel:

1. Before the page loads, define `window.audiomNative.post(json)`. The page calls it
   with each of its messages.
2. When the page sends `{"kind": "ready"}`, and not before, call
   `window.audiomBridge.receive(json)` with each of yours, first `{"kind": "start", "id": 0, "sessionId": "my-session"}`. Add
   `"locale": "de"` for another language.
3. Then send calls, such as
   `{"kind": "call", "id": 1, "method": "hello", "message": {...}}`, where `message` is
   the envelope described above. Each is answered by a `result` or an `error` with the
   same `id`. Answer each `event` message from the page the same way.

Push your rules with `setRules`. `start` carries no position: an app that shows only
the base layer sends an empty snapshot, then `restoreAvatar` or
`setNavigationExtent` to say where the map opens. The [message schema](https://www.audiom.net/sdk/schemas/native-bridge-1.json)
and the README of the npm package describe every message and option.

The same folder is the npm package `@xrnavigation/audiom-sdk`, for an app whose build
installs it. For a Swift app, `audiom-codegen swift <folder>`, a command of
`@xrnavigation/audiom-runtime`, writes the types, the client that sends the calls and
the protocol that receives the events. Install both packages at one version.

### Contract versions

Version 1.2 adds `playHostHit`:
after a move, the host sends the record it hit-tested under the avatar, and the
runtime plays that record's encounter sound (the legend statistic's pitch, or
its step sound) when that record was not in the snapshots it received. It also
adds the event `onRuntimeErrorCleared`: when a reported failure passes, such as
a sound pack that loads on the next sound-on, the host hears it and stops
showing the error. Version 1.3 lets each snapshot source carry the host
layer's field list (`fields`, each with its name, alias and type) and its
display field. A heatmap then offers the layer's numeric fields as its
statistics, by their aliases, instead of guessing from the first records, so a
census tract's text ID is never the statistic; regions are counted and named by
the display field; and the runtime's legend gets the Statistic select. Version
1.4 adds `setRules`, which hands the runtime a ruleset under a name, and a
`pushed` rules reference that uses it by that name, for a host that holds its
rules itself instead of resolving them on request. Version 1.5 adds
`setBaseLayer`, which surrounds the host's records with OpenStreetMap. Hosts on
1.0 to 1.4 still work unchanged.

## React package and source builds

Use `@xrnavigation/audiom-runtime/headless` for the factory API above, or
`@xrnavigation/audiom-runtime/react` for `AudiomViewer`, `RootStore` and its
configuration types. Optional `/data-grid`, `/tactile` and `/markdown` entry
points keep those features separate from the initial viewer.

The React composition requires its own i18next instance with the `viewer`
namespace, its own `RootStore`, and the same `rootElement` in the stores and
viewer config. Set `exportGlobals: false`, pass the map and selected sound pack,
and dispose those stores' audio when removing the composition. The factory
handles that lifecycle for you.

The package's publication target is GitHub Packages under `@xrnavigation`.
Package builds and installations need access to their private dependencies.
A source checkout needs Node 22 and its documented registry credentials.
`npm run build` produces the web application and the complete `dist-runtime/`
directory. `npm run runtime:build` builds the browser distribution alone;
`npm run runtime:package` builds the package modules and declarations.

For a local static preview, run `node scripts/runtime/serve.mjs`, then open
`http://localhost:4173/`. To exercise a deployment prefix, run
`node scripts/runtime/serve.mjs 4173 /releases/audiom/`, then open
`http://localhost:4173/releases/audiom/`.

## Iframe embeds

A saved map uses `/embed/<mapId>?apiKey=<key>`. A saved map definition uses
`/embed/<slug>-<definitionId>?apiKey=<key>`; use the URL generated by its share or
embed controls. Dynamic embeds use `/embed/dynamic` with
their sources and map parameters. Configure `allowedOrigins` to enable their
existing postMessage API, and use exact parent origins for deployment.

The embed API provides movement, current state, loaded-world metadata, enclosing
features, filters, command execution and explicit sound activation. Use the
message shapes documented in the embed guide for these operations.

For supported embed parameters and message examples, see the public
[Audiom embed guide](https://www.audiom.net/sdk/embedding).
