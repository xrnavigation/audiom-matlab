function focusTrace()
% focusTrace  Prints, in FOCUS lines, each time Audiom loses the focus and has it again.
%   In a copy of matlab.html that gives the focus back every time, up to 50 times.
tests = fileparts(mfilename('fullpath'));
folder = tempname;
copyfile(fullfile(fileparts(tests), 'toolbox'), folder)
page = fullfile(folder, 'sdk', 'matlab.html');
html = fileread(page);
html = change(html, 'if (given ||', 'if (window.returns >= 50 ||');
html = change(html, 'given = true;', 'window.returns++;');
html = change(html, '</head>', ['<script>window.returns = 0;' newline ...
    fileread(fullfile(tests, 'focusTrace.js')) newline '</script></head>']);
writelines(html, page)
addpath(folder)

[map, closed] = open('audiom.show and no key for 15 seconds'); %#ok<ASGLU>
waitUntil(@() false, 15);
state(map)
clear closed

[map, closed] = open('V and then Up'); %#ok<ASGLU>
press(map, "v", @() ~isempty(map.SelectedRow))
press(map, "up", movedFrom(map))
waitUntil(@() false, 5);
state(map)
press(map, "up", movedFrom(map))
clear closed

[map, closed] = open('the focus taken by the trace, after 10 seconds'); %#ok<ASGLU>
waitUntil(@() false, 10);
state(map)
for time = 1:3
    say('takes the focus')
    sendEventToHTMLSource(map.Component, 'traceClear', '')
    waitUntil(@() false, 3);
    state(map)
end
press(map, "up", movedFrom(map))
clear closed
end

function html = change(html, from, to)
assert(count(html, from) == 1, 'matlab.html does not have "%s" once', from)
html = strrep(html, from, to);
end

function say(varargin)
fprintf('FOCUS %.0f MATLAB: %s\n', posixtime(datetime('now', TimeZone='UTC')) * 1000, sprintf(varargin{:}))
end

function [map, closed] = open(what)
say('a new figure: %s', what)
map = audiom.show(stations(), NameVariable="Station");
fig = ancestor(map.Component, 'figure');
closed = onCleanup(@() delete(fig));
own = map.Component.HTMLEventReceivedFcn;
map.Component.HTMLEventReceivedFcn = @receive;
    function receive(component, event)
        if strcmp(event.HTMLEventName, 'trace')
            fprintf('FOCUS %s\n', event.HTMLEventData)
        else
            own(component, event)
        end
    end
say('audiom.show has returned')
end

function condition = movedFrom(map)
place = map.AvatarPosition;
condition = @() ~isequal(map.AvatarPosition, place);
end

function press(map, key, condition)
say('presses %s', key)
pressKey(key)
say('%s worked: %d', key, waitUntil(condition, 10))
state(map)
end

function state(map)
sendEventToHTMLSource(map.Component, 'traceState', '')
waitUntil(@() false, 1);
end
