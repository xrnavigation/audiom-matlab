function whereKeysGo()
% whereKeysGo  Prints, in KEYS lines, where the keys go in a figure of MATLAB on Linux.
%   First in figures with one edit field and nothing of Audiom, after each of several ways
%   to give one the focus. Then in Audiom, whose page tells of every key and focus.
repository = fileparts(fileparts(mfilename('fullpath')));
script = fullfile(repository, 'scripts', 'keys.sh');
typed = 0;
messages = {};
plain('as it opened', @(fig, field) [])
plain('figure(fig)', @(fig, field) figure(fig))
plain('focus(field)', @(fig, field) focus(field))
plain('figure(fig), focus(field)', @(fig, field) cellfun(@(run) run(), {@() figure(fig), @() focus(field)}, UniformOutput=false))
plain('focus(field), figure(fig)', @(fig, field) cellfun(@(run) run(), {@() focus(field), @() figure(fig)}, UniformOutput=false))
plain('hidden and shown', @(fig, field) cellfun(@(shown) set(fig, Visible=shown), {'off', 'on'}))
plain('minimized and back', @(fig, field) cellfun(@(state) set(fig, WindowState=state), {'minimized', 'normal'}))
plain('away and back', @(fig, field) shell(sprintf('bash "%s" away Keys', script)))
plain('a click in the field', @(fig, field) click())

folder = tempname;
copyfile(fullfile(repository, 'toolbox'), folder)
page = fullfile(folder, 'sdk', 'matlab.html');
writelines(strrep(fileread(page), '</head>', ['<script>{ const { setup } = window; window.setup = (component) => {' ...
    'setup(component); for (const type of ["keydown", "keyup", "focus", "blur"]) addEventListener(type, (event) =>' ...
    'component.sendEventToMATLAB("key", `${Math.round(performance.now())} ms ${type} ${event.key ?? ""}, focus on ` +' ...
    '`${document.activeElement.innerText?.trim().slice(0, 30)}, in the page ${document.hasFocus()}`), true); }; }</script></head>']), page)
addpath(folder)
audiomKeys('audiom.show', false)
audiomKeys('audiom.show, map.focus()', true)

    function plain(what, give)
        fig = uifigure(Name='Keys', Position=[200 200 560 420]);
        closed = onCleanup(@() delete(fig));
        field = uieditfield(fig, Position=[20 200 500 30], ValueChangingFcn=@hear);
        drawnow
        waitUntil(@() strcmp(where(), 'page'), 5);
        opened = where();
        listening = tempname;
        mkdir(listening)
        shell(sprintf('bash "%s" listen Keys "%s"', script, listening));
        give(fig, field);
        drawnow
        reached = waitUntil(@() strcmp(where(), 'page'), 5);
        if ~contains(what, 'field')
            focus(field)
            drawnow
        end
        typed = 0;
        shell('xdotool key x');
        waitUntil(@heard, 5);
        fprintf('KEYS plain figure, %s: focus was in the %s, got to the page %d, is in the %s, the field heard the key %d\n', ...
            what, opened, reached, where(), typed > 0)
        report(listening)
    end

    function hear(~, ~)
        typed = typed + 1;
    end

    function is = heard
        % An anonymous function would keep the value that typed has when it is made.
        is = typed > 0;
    end

    function audiomKeys(what, again)
        map = audiom.show(stations(), NameVariable="Station");
        fig = ancestor(map.Component, 'figure');
        closed = onCleanup(@() delete(fig));
        own = map.Component.HTMLEventReceivedFcn;
        map.Component.HTMLEventReceivedFcn = @receive;
        messages = {};
        function receive(component, event)
            if strcmp(event.HTMLEventName, 'key')
                messages{end + 1} = event.HTMLEventData;
            else
                own(component, event)
            end
        end
        listening = tempname;
        mkdir(listening)
        shell(sprintf('bash "%s" listen Audiom "%s"', script, listening));
        if again
            map.focus()
        end
        fprintf('KEYS %s: focus is in the %s\n', what, where('Audiom'))
        for key = ["v" "up" "up" "v" "up"]
            place = map.AvatarPosition;
            map.select([])
            pressKey(key)
            if key == "v"
                worked = waitUntil(@() ~isempty(map.SelectedRow), 10);
            else
                worked = waitUntil(@() ~isequal(map.AvatarPosition, place), 10);
            end
            fprintf('KEYS   %s worked %d, focus is in the %s, the page says: %s\n', ...
                key, worked, where('Audiom'), strjoin(["" string(messages)], "; "))
            messages = {};
        end
        report(listening)
    end

    function place = where(title)
        if nargin == 0
            title = 'Keys';
        end
        place = shell(sprintf('bash "%s" where %s', script, title));
    end

    function click()
        screen = get(groot, 'ScreenSize');
        shell(sprintf('xdotool mousemove %d %d click 1', 400, screen(4) - 415));
    end

    function report(listening)
        for file = dir(fullfile(listening, '*.txt')).'
            fprintf('KEYS     %s heard: %s\n', extractBefore(file.name, '.'), shell(sprintf( ...
                'sed -nE "s/^(FocusIn|FocusOut|KeyPress).*/\\1/p; s/.*detail (Notify.*)/\\1,/p" "%s" | tr "\\n" " "', ...
                fullfile(listening, file.name))))
        end
    end
end

function output = shell(command)
% MATLAB's own libraries are not for other programs.
[~, output] = system(['export LD_LIBRARY_PATH=; ' command ' 2>&1']);
output = strtrim(output);
end
