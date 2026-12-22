classdef ViewHost < audiom.Host
    % ViewHost  Gives the events of Audiom to an audiom.View.
    properties (Access = private)
        View
    end
    methods
        function obj = ViewHost(view)
            obj.View = view;
        end

        function result = onAvatarChanged(obj, request)
            obj.View.avatarAt(flip(request.position))
            result = audiom.Applied();
        end

        function result = requestViewpoint(obj, request)
            % Where the map opens is where the avatar starts.
            obj.View.avatarAt(flip(request.center))
            obj.View.lookAt(flip(request.center))
            result = audiom.Applied();
        end

        function result = requestSelection(obj, request)
            result = obj.View.requested(request);
        end

        function result = onFocusChanged(obj, request)
            obj.View.focusChanged(request.within)
            result = audiom.Applied();
        end

        function result = onRuntimeError(~, request)
            warning('audiom:runtimeError', 'Audiom reports a problem: %s', request.message)
            result = audiom.Applied();
        end
    end
end
