function windowChange(change)
% windowChange  What a person could do with the figure Audiom on Linux: go to another
%   window and back, or click in it.
switch change
    case "away and back"
        command = ['root=$(xwininfo -root | awk "/Window id/ {print \$4}"); ' ...
            'window=$(xdotool search --onlyvisible --name "^Audiom$" | tail -1); ' ...
            'xdotool windowfocus --sync $root; timeout 10 xdotool windowactivate --sync $window windowfocus $window'];
    case "click"
        command = ['window=$(xdotool search --onlyvisible --name "^Audiom$" | tail -1); ' ...
            'xdotool mousemove --window $window 5 5 click 1'];
end
[~, output] = system(['export LD_LIBRARY_PATH=; ' command ' 2>&1']);
fprintf('WINDOWS %s: %s\n', change, output)
windowFacts(sprintf('after "%s"', change))
end
