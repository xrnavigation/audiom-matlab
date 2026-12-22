function pageEvent(event, receive)
% pageEvent  Prints what loads.js says, and gives receive what Audiom says.
if strcmp(event.HTMLEventName, 'page')
    fprintf('PAGE %s\n', event.HTMLEventData)
else
    receive(event.HTMLEventData)
end
end
