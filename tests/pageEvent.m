function loads = pageEvent(event, receive)
% pageEvent  Prints what loads.js says, and calls receive() for what Audiom says.
%   loads = pageEvent() is how many pages have loaded since pageEvent("start").
persistent seen
if nargin == 0
    loads = numel(unique(seen));
elseif isstring(event)
    seen = strings(1, 0);
elseif strcmp(event.HTMLEventName, 'page')
    fprintf('PAGE %s\n', event.HTMLEventData)
    if contains(event.HTMLEventData, ' load ')
        % MATLAB can deliver a line twice.
        seen(end + 1) = event.HTMLEventData;
    end
else
    receive()
end
end
