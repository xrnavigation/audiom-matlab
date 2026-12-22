#!/usr/bin/env node
// Regenerates the code and the SDK files from the pinned npm packages: npm run generate
// To try another audiom-codegen: npm run generate -- path/to/generate.mjs
import { spawnSync } from 'node:child_process';
import { cp, readdir, readFile, rename, rm, writeFile } from 'node:fs/promises';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const root = resolve(here, '..');
const installed = (name) => resolve(root, 'node_modules', name);

async function pinnedCodegen() {
	const runtime = installed('@xrnavigation/audiom-runtime');
	const { bin } = JSON.parse(
		await readFile(resolve(runtime, 'package.json'), 'utf8'),
	);
	return resolve(runtime, bin['audiom-codegen']);
}
const codegen = spawnSync(
	process.execPath,
	[process.argv[2] ?? (await pinnedCodegen()), 'matlab', root],
	{ stdio: 'inherit' },
);
if (codegen.status !== 0) process.exit(codegen.status ?? 1);

const sdk = resolve(root, 'toolbox/sdk');
await rm(sdk, { recursive: true, force: true });
await cp(resolve(installed('@xrnavigation/audiom-sdk'), 'dist'), sdk, {
	recursive: true,
});

// uihtml refuses these by their names; matlab-page.js asks for them by the new ones.
for (const path of await readdir(sdk, { recursive: true }))
	if (/\.(mp3|webp)$/.test(path))
		await rename(resolve(sdk, path), resolve(sdk, `${path}.png`));

// matlab.html is native.html with the script that joins it to uihtml.
const page = await readFile(resolve(sdk, 'native.html'), 'utf8');
const script = (await readFile(resolve(here, 'matlab-page.js'), 'utf8'))
	.trimEnd()
	.split(/\r?\n/)
	.map((line) => line && `\t\t\t${line}`)
	.join('\n');
const parts = page.split('\t</head>');
if (parts.length !== 2) throw new Error('native.html has no </head> to put the script before');
await writeFile(
	resolve(sdk, 'matlab.html'),
	parts.join(`\t\t<script>\n${script}\n\t\t</script>\n\t</head>`),
);
console.log('toolbox/sdk');
