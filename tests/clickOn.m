function clickOn(axes, right, up)
% clickOn  Clicks with the real mouse, so many pixels from the middle of axes in a figure.
fig = ancestor(axes, 'figure');
units = axes.Units;
axes.Units = 'pixels';
box = axes.InnerPosition;
axes.Units = units;
screen = get(groot, 'ScreenSize');
place = fig.InnerPosition(1:2) + box(1:2) + box(3:4) / 2 + [right up];
place = round([place(1), screen(4) - place(2)]);
if ispc
    command = sprintf('powershell -NoProfile -ExecutionPolicy Bypass -File "%s" %d %d', ...
        fullfile(fileparts(mfilename('fullpath')), 'click.ps1'), place);
else
    % MATLAB's own libraries are not for other programs.
    command = sprintf('LD_LIBRARY_PATH= timeout 20 xdotool mousemove %d %d click 1', place);
end
[status, output] = system(command);
assert(status == 0, 'the click failed: %s', output)
end
