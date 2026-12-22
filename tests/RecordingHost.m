classdef RecordingHost < audiom.Host
    % RecordingHost  Keeps the events the tests look at.
    properties
        Avatars = {}
        Viewpoints = {}
        Errors = {}
        Focus = {}
    end
    methods
        function result = onAvatarChanged(obj, request)
            obj.Avatars{end + 1} = request;
            result = audiom.Applied();
        end
        function result = requestViewpoint(obj, request)
            obj.Viewpoints{end + 1} = request;
            result = audiom.Applied();
        end
        function result = onFocusChanged(obj, request)
            obj.Focus{end + 1} = request;
            result = audiom.Applied();
        end
        function result = onRuntimeError(obj, request)
            obj.Errors{end + 1} = request;
            result = audiom.Applied();
        end
    end
end
