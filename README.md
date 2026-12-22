# Audiom for MATLAB

Audiom shows a map as sound and speech, driven from the keyboard. This repository holds a MATLAB toolbox that opens Audiom in a MATLAB window.

The toolbox is being built and has no release yet. It needs MATLAB R2023b or later.

## What is here

- `toolbox/+audiom/`: the classes of Audiom's messages, generated. `audiom.Runtime` has one method for each call, and `audiom.Host` one for each event.
- `toolbox/sdk/`: the files of the Audiom browser SDK, and `matlab.html`, the page that `uihtml` opens. `uihtml` answers 404 for `.mp3` and `.webp` files, so these have `.png` added to their names, and `matlab.html` asks for them by those names.
- `tests/`: the tests.

## Working on it

`npm run generate` rewrites the generated classes, `tests/ContractExamplesTest.m` and `toolbox/sdk/` from the npm packages pinned in `package.json`. Those packages are on GitHub Packages: `npm ci` reads them with the token in the environment variable `NPM_TOKEN`, a GitHub token that may read them.

`npm test` tests `matlab.html` in Chromium, without MATLAB. It needs `npm ci --omit=dev` and `npx playwright install chromium`, and no token.

In MATLAB, from the folder of this repository:

```matlab
addpath("toolbox", "tests")
runtests("tests")
```
