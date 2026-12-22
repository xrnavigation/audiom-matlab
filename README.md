# Audiom for MATLAB

Audiom shows a map as sound and speech, and you explore it from the keyboard. This toolbox opens Audiom in a MATLAB window with your own map data: a geospatial table, a table with latitudes and longitudes, a struct array, or two arrays.

It needs MATLAB R2023b or later. Its tests run in R2023b and in the newest release, on Windows and on Ubuntu.

## Install

1. Download `Audiom.mltbx` from the [releases of this repository](https://github.com/xrnavigation/audiom-matlab/releases).
2. In MATLAB, go to the folder with the file and run `matlab.addons.install("Audiom.mltbx")`.
3. `help audiom.show` now describes the main command.

## A first map

In the Command Window:

```matlab
T = table(["South"; "Middle"; "North"], [47.6491; 47.6495; 47.6499], [-122.1436; -122.143; -122.1424], ...
    VariableNames=["Station" "Latitude" "Longitude"]);
map = audiom.show(T, NameVariable="Station");
```

A window named Audiom opens, with three stations in it, and the focus is on the audio map. `NameVariable` is the variable with the name that Audiom speaks for each row.

1. Audiom opens with its sounds off. Press Shift+Tab until you reach the button "Enable sounds and skip to map", and press Enter. The sounds are on now, and the focus is back on the map.
2. Press the arrow keys to move. Audiom speaks where you are, with a voice of your computer.
3. If you use a screen reader, press backslash. Audiom then gives its words to the screen reader instead.
4. Press V on a station to select it.
5. Go back to the Command Window, on Windows with Alt+Tab, and ask for the row you selected:

```matlab
map.SelectedRow
T(map.SelectedRow, :)
```

`map.focus()` in the Command Window takes you back to the audio map. Once you close the window, `audiom.show` opens another.

## Keys

The keys work while the focus is on the audio map.

| Key | What it does |
| --- | --- |
| Up, Down, Left, Right | Move one step |
| Control with an arrow key | Move to the next feature in that direction |
| Minus and equals | Make the steps smaller and larger |
| A | Say what is where you are |
| S | Say what is near you |
| M | List all features of the map |
| Slash | Search for a feature |
| V | Select the feature you are on, for MATLAB. If there are several, a menu asks which |
| Backslash | Change between the voice of Audiom and your screen reader |
| H | Help, with all the other keys, and a tutorial |
| Tab, Shift+Tab | Go through the buttons of Audiom, and out of it to the next control of the window |

On a touch screen, Audiom also shows buttons: arrows, Menu, Jump to GPS Location and Type Command. `audiom.show(T, HideTouchControls=true)` leaves them out.

## Sound

A web page may play sound only after a key press or a click in it, and Audiom is a web page inside the MATLAB window. You can ask for the sounds from MATLAB:

```matlab
map = audiom.show([47.6491 47.6495 47.6499], [-122.1436 -122.143 -122.1424]);
reply = map.Runtime.resumeAudio(audiom.ResumeAudioRequest());
```

If you have not pressed a key in Audiom yet, the sounds start with the next key you press there. `reply.wait()` says so with the error `audiom:activationRequired`.

## Tables and arrays

A table needs one variable for the latitude and one for the longitude. Audiom finds them by the names Latitude or Lat, and Longitude, Lon, Long or Lng, in upper or lower case. Name them yourself if yours are called something else:

```matlab
T = table([101; 102; 103], ["South"; "Middle"; "North"], [47.6491; 47.6495; 47.6499], ...
    [-122.1436; -122.143; -122.1424], VariableNames=["Number" "Station" "NorthSouth" "EastWest"]);
map = audiom.show(T, NameVariable="Station", IdVariable="Number", ...
    LatitudeVariable="NorthSouth", LongitudeVariable="EastWest");
```

`IdVariable` is a variable that is different in every row. With it, Audiom knows a row again after you change the table. Without it, the row number counts.

When the data changes, send it again. The arguments from before still hold, and you stay where you are in the map:

```matlab
T.NorthSouth(3) = 47.6498;
map.update(T)
```

Two arrays work too:

```matlab
map = audiom.show([47.6491 47.6495 47.6499], [-122.1436 -122.143 -122.1424]);
```

Every other variable of a table becomes an attribute of its feature.

## Shapes, with Mapping Toolbox

With Mapping Toolbox, `audiom.show` takes a geospatial table with points, lines or polygons, such as `readgeotable` makes from a shapefile or a GeoJSON file:

```matlab
T = readgeotable("stations.geojson");
map = audiom.show(T, NameVariable="Station");
```

It also takes a struct array with the fields Lat and Lon, or X and Y:

```matlab
S = struct("Lat", {47.6491; 47.6499}, "Lon", {-122.1436; -122.1424}, "Station", {"South"; "North"});
map = audiom.show(S, NameVariable="Station");
```

`help audiom.source` tells about `GeometryType` and `CoordinateReferenceSystem`, for struct arrays with lines, polygons or projected coordinates.

## Rules

Rules say how each feature is called and how it sounds. This file, `rules.json`, gives each station the name "Station" and its own name:

```json
{
  "version": 2,
  "rules": [
    {
      "filter": ["has", "Station"],
      "output": {
        "ruleName": "station",
        "ruleType": "station",
        "name": ["concat", "Station ", ["get", "Station"]]
      }
    }
  ]
}
```

```matlab
T = table(["South"; "North"], [47.6491; 47.6499], [-122.1436; -122.1424], ...
    VariableNames=["Station" "Latitude" "Longitude"]);
map = audiom.show(T, Rules="rules.json");
```

## Audiom in your own app

`audiom.View` puts Audiom in a figure made with `uifigure`, or in a panel, tab or grid layout of one:

```matlab
T = table(["South"; "Middle"; "North"], [47.6491; 47.6495; 47.6499], [-122.1436; -122.143; -122.1424], ...
    VariableNames=["Station" "Latitude" "Longitude"]);
app = uifigure(Name="Stations");
layout = uigridlayout(app, [1 2]);
view = audiom.View(layout);
view.update(T, NameVariable="Station")
view.SelectionFcn = @(view, rows) disp(T.Station(rows));
```

`SelectionFcn` runs when the user presses V. The view can also be driven:

```matlab
view.select(2)
moved = view.moveTo(47.6496, -122.1429);
view.AvatarPosition
view.focus()
```

`view.select([])` selects nothing. `moveTo` says false when Audiom cannot go to that place. `audiom.View(layout, Locale="de")` sets the language, and `audiom.View(layout, HideTouchControls=true)` leaves out the buttons for a touch screen.

A map in geographic axes can follow Audiom. A marker shows where you are, and a click on the axes takes you there:

```matlab
gx = geoaxes(uifigure(Name="Map"));
geoscatter(gx, T.Latitude, T.Longitude, "filled")
view.attach(gx)
```

## Every call of Audiom

`audiom.show` returns an `audiom.View`, and its `Runtime` has a method for every call of Audiom's contract. Each takes one request and returns a reply at once. `wait` waits for the answer:

```matlab
T = table(["South"; "Middle"; "North"], [47.6491; 47.6495; 47.6499], [-122.1436; -122.143; -122.1424], ...
    VariableNames=["Station" "Latitude" "Longitude"]);
map = audiom.show(T, NameVariable="Station");
answer = map.Runtime.describePoint(audiom.DescribePointRequest(position=[-122.143 47.6495])).wait();
answer.features(1).name

step = audiom.MoveAvatarRequestMoveStep(direction="up");
map.Runtime.moveAvatar(audiom.MoveAvatarRequest(move=step)).wait();
```

Positions in these requests are longitude first. A call that Audiom refuses throws an error whose identifier is `audiom:` and the code of the contract. `methods("audiom.Runtime")` lists the calls, and `help audiom.Runtime.moveAvatar` tells about one.

## Limits

- Shapes must be on the datum WGS 84 or NAD 83. Projected shapes are converted. If a shape cannot be converted, a warning names its row, and the map does not have that data.
- Longitudes run from -180 to 180. A row whose longitudes are all above 180, up to 360, is read as west of Greenwich: 230 is -130.
- You move within the area that your data covers. If all points have the same latitude, there is no room to move up or down.
- MATLAB can load the page inside the window again, after an error in it. The data, the selection, your place and the focus come back by themselves. The sounds are off then, until you turn them on again.
- On Ubuntu, the keys were tested in R2023b with the window manager Xfwm4. With Openbox, Metacity and Mutter, windows of R2023b lost the keyboard, with Audiom in them or without, so the keys did not reach Audiom. The newest release was tested with Openbox, and the keys work there.
- Struct arrays and geospatial tables need Mapping Toolbox. Everything else needs MATLAB alone.

## Working on the toolbox

- `toolbox/+audiom/` holds the toolbox. `show.m`, `source.m`, `View.m` and some of `+internal` are written by hand; the rest is generated from Audiom's contract.
- `toolbox/sdk/` holds the files of the Audiom browser SDK, and `matlab.html`, the page that `uihtml` opens. `uihtml` answers 404 for `.mp3` and `.webp` files, so these have `.png` added to their names, and `matlab.html` asks for them by those names.
- `tests/` holds the tests. `ReadmeTest` runs the MATLAB code of this file.

`npm run generate` rewrites the generated classes, `tests/ContractExamplesTest.m` and `toolbox/sdk/` from the npm packages pinned in `package.json`. Those packages are on GitHub Packages: `npm ci` reads them with the token in the environment variable `NPM_TOKEN`, a GitHub token that may read them.

`npm test` tests `matlab.html` in Chromium, without MATLAB. It needs `npm ci --omit=dev` and `npx playwright install chromium`, and no token.

In MATLAB, from the folder of this repository, `addpath("toolbox", "tests")` and then `runtests("tests")` run the other tests. A push of a tag such as `v1.0.0` makes a release with `Audiom.mltbx`, when all tests have passed.
