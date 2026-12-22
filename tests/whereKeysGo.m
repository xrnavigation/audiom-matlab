function whereKeysGo()
% whereKeysGo  Prints, in KEYS lines, after what a figure of MATLAB on Linux takes keys.
%   The figure holds one edit field and nothing of Audiom.
folder = tempname;
mkdir(folder)
script = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'scripts', 'keys.sh');
title = 'Keys';
fig = uifigure(Name=title, Position=[200 200 560 420]);
closed = onCleanup(@() delete(fig));
typed = 0;
field = uieditfield(fig, Position=[20 200 500 30], ValueChangingFcn=@hear);
    function hear(~, ~)
        typed = typed + 1;
    end
drawnow
figure(fig)
focus(field)
drawnow
windowFacts('of a figure with an edit field')

tell('listen', sprintf('listen %s "%s"', title, folder))
try_('as it opened', '', false)
try_('XSendEvent to the innermost window', ['send ' title], true)
try_('after another window and back', ['away ' title], false)
try_('after a click in the field', 'click', false)
try_('X focus on the window inside', ['focus middle ' title], false)
try_('X focus on the innermost window', ['focus inner ' title], false)
try_('X focus on the outer window again', ['focus outer ' title], false)

    function try_(what, command, sends)
        if strcmp(command, 'click')
            screen = get(groot, 'ScreenSize');
            shell(sprintf('xdotool mousemove %d %d click 1', 400, screen(4) - 415));
        elseif ~isempty(command)
            tell(what, command)
        end
        before = typed;
        if ~sends
            shell('xdotool key x');
        end
        arrived = waitUntil(@() typed > before, 10);
        fprintf('KEYS %s: the field heard the key: %d\n', what, arrived)
        for file = dir(fullfile(folder, '*.txt')).'
            path = fullfile(folder, file.name);
            % Every event has a line with its kind, and the focus events one with their detail.
            heard = shell(sprintf('grep -oE "^(FocusIn|FocusOut|KeyPress)|synthetic YES|mode Notify.*" "%s" | tr "\\n" " "', path));
            fprintf('KEYS   %s has heard so far: %s\n', extractBefore(file.name, '.'), heard)
        end
    end

    function tell(what, command)
        fprintf('KEYS %s: %s\n', what, shell(sprintf('bash "%s" %s', script, command)))
    end
end

function output = shell(command)
% MATLAB's own libraries are not for other programs.
[~, output] = system(['export LD_LIBRARY_PATH=; ' command ' 2>&1']);
output = strtrim(output);
end
