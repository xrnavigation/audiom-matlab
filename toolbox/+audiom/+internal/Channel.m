classdef Channel < handle
    % Channel  Carries the frames of an audiom.Runtime to matlab.html in a uihtml, and back.
    %   Once MATLAB has replaced a page, it can deliver each event twice. So both sides
    %   number their events, and leave out a number they have had. See matlab-page.js.
    properties (SetAccess = private)
        % The name of the page of now, which it chose itself.
        Page = ''
    end
    properties (Access = private)
        Component
        Sent = 0
        Received = 0
    end
    methods
        function obj = Channel(component)
            obj.Component = component;
        end

        function send(obj, json)
            obj.Sent = obj.Sent + 1;
            sendEventToHTMLSource(obj.Component, 'audiom', struct('number', obj.Sent, 'json', json))
        end

        function receive(obj, event, runtime)
            % receive  Gives runtime the frame of an event of the component, if it is new.
            if ~strcmp(event.HTMLEventName, 'audiom')
                return
            end
            data = event.HTMLEventData;
            if ~strcmp(data.page, obj.Page)
                if data.number ~= 1
                    % Late, from a page that is gone.
                    return
                end
                obj.Page = data.page;
                obj.Received = 0;
            end
            if data.number > obj.Received
                obj.Received = data.number;
                runtime.receive(data.json)
            end
        end
    end
end
