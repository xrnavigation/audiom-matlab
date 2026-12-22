function pressKey(key)
% pressKey  Presses a real key, for the window that has the focus: "tab", "shiftTab",
%   "up", or a letter.
persistent shell
if ispc
    names = struct('tab', '{TAB}', 'shiftTab', '+{TAB}', 'up', '{UP}');
else
    names = struct('tab', 'Tab', 'shiftTab', 'shift+Tab', 'up', 'Up');
end
name = char(key);
if isfield(names, name)
    name = names.(name);
end
if ispc
    if isempty(shell)
        shell = actxserver('WScript.Shell');
    end
    shell.SendKeys(name, true);
else
    % MATLAB's own libraries are not for other programs.
    [status, output] = system(['LD_LIBRARY_PATH= timeout 20 xdotool key ' name]);
    assert(status == 0, 'xdotool: %s', output)
end
end
