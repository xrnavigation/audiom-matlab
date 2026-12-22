function keyTrace()
% keyTrace  Prints, in KEYS lines, what each key does in Audiom after audiom.show: what
%   the page gets and does, and what MATLAB hears of it.
tests = fileparts(mfilename('fullpath'));
folder = tempname;
copyfile(fullfile(fileparts(tests), 'toolbox'), folder)
page = fullfile(folder, 'sdk', 'matlab.html');
writelines(strrep(fileread(page), '</head>', ...
    ['<script>' newline fileread(fullfile(tests, 'keyTrace.js')) newline '</script></head>']), page)
addpath(folder)
pressAll(["v" "up" "up" "v" "up"])
pressAll(["up" "v" "up"])
end

function pressAll(keys)
started = tic;
fprintf('KEYS a new figure, for %s\n', strjoin(keys, ', '))
map = audiom.show(stations(), NameVariable="Station");
fig = ancestor(map.Component, 'figure');
closed = onCleanup(@() delete(fig));
own = map.Component.HTMLEventReceivedFcn;
map.Component.HTMLEventReceivedFcn = @receive;
    function receive(component, event)
        if strcmp(event.HTMLEventName, 'trace')
            fprintf('KEYS     page: %s\n', event.HTMLEventData)
        else
            data = event.HTMLEventData;
            frame = jsondecode(data.json);
            name = '';
            if isfield(frame, 'event')
                name = frame.event;
            end
            fprintf('KEYS     MATLAB at %.2f s: number %d, %s %s\n', toc(started), data.number, frame.kind, name)
            own(component, event)
        end
    end
windowFacts('of the traced figure')
for key = keys
    place = map.AvatarPosition;
    if key == "v"
        map.select([])
    end
    fprintf('KEYS   MATLAB at %.2f s: presses %s at %s\n', toc(started), key, mat2str(place, 9))
    pressKey(key)
    if key == "v"
        worked = waitUntil(@() ~isempty(map.SelectedRow), 10);
    else
        worked = waitUntil(@() ~isequal(map.AvatarPosition, place), 10);
    end
    fprintf('KEYS   MATLAB at %.2f s: %s worked %d, avatar at %s\n', toc(started), key, worked, ...
        mat2str(map.AvatarPosition, 9))
    % The next key comes at once, as in KeyboardTest, unless this one did nothing.
    if ~worked
        sendEventToHTMLSource(map.Component, 'traceState', '')
        waitUntil(@() false, 1);
    end
end
waitUntil(@() false, 1);
end
