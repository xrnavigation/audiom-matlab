classdef (Abstract) Client < handle
    % Client  Audiom on a page at the other end of a channel of JSON texts.
    %   client = Client(send, host) sends each frame with send(json), and gives the
    %   events of Audiom to host, an audiom.Host. The page must get the frames in the
    %   order of the calls of send. Give each frame that comes back to receive, in the
    %   order the page sent them.
    %
    %   Nothing is sent before the page says it is ready; calls made earlier wait for
    %   that. When the page is gone, call disconnect.
    %
    %   A web view can put another page in the place of this one by itself. Then every
    %   unanswered call fails, unless RestoreFcn is set.
    properties (Abstract, Constant)
        % The codes of the contract's errors.
        ErrorCodes
    end
    properties (SetAccess = immutable)
        % The name of this session in every message.
        SessionId
    end
    properties
        % Called as RestoreFcn() when another page has taken the place of the last one, to
        % start it and give it what the last one had. Then the calls that were not answered
        % are sent again. Two are not, as they could happen twice: a step of moveAvatar,
        % and playHostHit. They fail with audiom:sessionReset.
        RestoreFcn = []
    end
    properties (SetAccess = private)
        % The generation of the app's map view. Audiom refuses messages from an older one.
        HostViewGeneration = 0
    end
    properties (SetAccess = immutable, GetAccess = protected)
        Host
    end
    properties (Access = private)
        Send
        Sequence = 0
        NextId = 0
        % The start and the calls not yet answered, by frame id.
        Waiting
        Ready = false
        % Frames made before the page was ready.
        Held = {}
        % Counts the pages this client has lost, whose events no longer want an answer.
        LostPages = 0
        % The first id the page of now can answer.
        FirstId = 0
    end
    methods (Abstract, Access = protected)
        json = handleEvent(obj, event, payload)
    end
    methods
        function obj = Client(send, host, sessionId)
            arguments
                send (1,1) function_handle
                host (1,1) audiom.Host
                sessionId (1,1) string = ""
            end
            if sessionId == ""
                % The name of a temporary file is unique.
                [~, sessionId] = fileparts(tempname);
            end
            obj.Send = send;
            obj.Host = host;
            obj.SessionId = sessionId;
            obj.Waiting = containers.Map('KeyType', 'double', 'ValueType', 'any');
        end

        function nextHostView(obj)
            % nextHostView  The app has a new map view: later messages carry the next generation.
            obj.HostViewGeneration = obj.HostViewGeneration + 1;
        end

        function receive(obj, text)
            % receive  Takes one frame from the page.
            try
                frame = audiom.NativeFrame.fromJson(audiom.internal.Reader.parse(text));
            catch problem
                obj.refuse(text, problem)
                return
            end
            switch class(frame)
                case 'audiom.NativeFrameReady'
                    % The same client gets a second one when its page loads again.
                    if obj.Ready && ~isempty(obj.RestoreFcn)
                        obj.restore()
                        return
                    elseif obj.Ready
                        obj.disconnect(MException('audiom:sessionReset', 'The Audiom page loaded again'))
                    end
                    obj.Ready = true;
                    frames = obj.Held;
                    obj.Held = {};
                    for i = 1:numel(frames)
                        obj.Send(frames{i})
                    end
                case 'audiom.NativeFrameResult'
                    obj.settle(frame.id, frame.message, [], [])
                case 'audiom.NativeFrameError'
                    failure = frame.error;
                    obj.settle(frame.id, [], ...
                        MException(char("audiom:" + failure.code), '%s', failure.message), failure)
                case 'audiom.NativeFrameEvent'
                    obj.answer(frame.id, frame.event, frame.message)
                otherwise
                    obj.refuse(text, MException('audiom:hostError', 'Only the app sends this frame'))
            end
        end

        function disconnect(obj, problem)
            % disconnect  The page is gone, or a frame did not reach it: every
            %   unanswered call fails with problem, an MException. Calls made from now
            %   on wait for a page to be ready.
            arguments
                obj (1,1) audiom.internal.Client
                problem (1,1) MException = MException('audiom:sessionReset', 'The Audiom page is gone')
            end
            obj.Ready = false;
            obj.Held = {};
            calls = obj.losePage();
            for i = 1:numel(calls)
                calls{i}.reply.reject(problem, [])
            end
        end
    end
    methods (Access = protected)
        function reply = begin(obj, generation, makeFrame)
            obj.HostViewGeneration = generation;
            reply = obj.request(audiom.Reply(), makeFrame, @(message) [], 'start');
        end

        function reply = call(obj, method, payload, read)
            reply = obj.request(audiom.Reply(), ...
                @(id) audiom.NativeFrameCall(id=id, method=method, message=obj.stamp(payload)), ...
                @(message) read(payloadOf(message)), repeatable(method, payload));
        end
    end
    methods (Access = private)
        function calls = losePage(obj)
            % Forgets the page, and returns the calls it did not answer, the oldest first.
            obj.LostPages = obj.LostPages + 1;
            obj.FirstId = obj.NextId;
            calls = values(obj.Waiting);
            obj.Waiting = containers.Map('KeyType', 'double', 'ValueType', 'any');
        end

        function restore(obj)
            calls = obj.losePage();
            try
                obj.RestoreFcn()
            catch problem
                for i = 1:numel(calls)
                    calls{i}.reply.reject(problem, [])
                end
                rethrow(problem)
            end
            for i = 1:numel(calls)
                call = calls{i};
                switch call.again
                    case 'start'
                        % RestoreFcn started this page.
                        call.reply.resolve([])
                    case 'yes'
                        obj.request(call.reply, call.make, call.read, call.again);
                    otherwise
                        call.reply.reject(MException('audiom:sessionReset', ['The Audiom page was ' ...
                            'replaced during this call. It may have happened, so it was not sent again']), [])
                end
            end
        end

        function reply = request(obj, reply, makeFrame, read, again)
            id = obj.NextId;
            obj.NextId = id + 1;
            frame = makeFrame(id);
            text = frame.toJson();
            obj.Waiting(id) = struct('reply', reply, 'read', read, 'make', makeFrame, 'again', again);
            try
                obj.post(text)
            catch problem
                remove(obj.Waiting, id);
                rethrow(problem)
            end
        end

        function settle(obj, id, message, problem, failure)
            if isnumeric(id) && id < obj.FirstId
                % From a page that is gone, or of a call sent to it.
                return
            end
            if ~isnumeric(id) || ~isKey(obj.Waiting, id)
                % Never answered: two sides answering each other's errors would not stop.
                if isempty(problem)
                    reason = 'it was answered already';
                else
                    reason = problem.message;
                end
                warning('audiom:noCall', 'No call waits for a reply from Audiom: %s', reason)
                return
            end
            call = obj.Waiting(id);
            remove(obj.Waiting, id);
            if isempty(problem)
                try
                    result = call.read(message);
                catch problem
                    call.reply.reject(problem, [])
                    return
                end
                call.reply.resolve(result)
            else
                call.reply.reject(problem, failure)
            end
        end

        function answer(obj, id, event, message)
            page = obj.LostPages;
            try
                output = obj.handleEvent(event, payloadOf(message));
                % Another page numbers its own events from the start.
                if page ~= obj.LostPages
                    return
                end
                % Stamped as it is sent, so that a slow answer does not carry an old sequence.
                frame = audiom.NativeFrameResult(id=id, message=obj.stamp(output));
                obj.post(frame.toJson())
            catch problem
                if page == obj.LostPages
                    obj.fail(id, problem)
                end
            end
        end

        function fail(obj, id, problem)
            code = extractAfter(string(problem.identifier), "audiom:");
            if ismissing(code) || ~any(code == obj.ErrorCodes)
                code = "hostError";
                % Audiom gets the message, and the person who wrote the host the whole report.
                warning('audiom:hostError', '%s', getReport(problem, 'extended', 'hyperlinks', 'off'))
            end
            failure = audiom.RuntimeFailure(code=code, message=problem.message, detail=audiom.Null());
            frame = audiom.NativeFrameError(id=id, error=failure);
            try
                obj.post(frame.toJson())
            catch unsent
                warning('audiom:unsent', 'Audiom got no answer to an event: %s', unsent.message)
            end
        end

        function refuse(obj, text, problem)
            % Answers a frame this client cannot read, so that neither side waits for ever.
            id = [];
            kind = "";
            try
                frame = audiom.internal.Reader.parse(text);
                id = audiom.internal.Reader.integer(frame('id'), 'id');
                kind = frame('kind');
            catch
                % Not a frame, or one without an id: nobody waits for its answer.
            end
            if isempty(id)
                warning('audiom:unreadableFrame', 'Unreadable frame from the Audiom page: %s', problem.message)
            elseif isequal(kind, "result") || isequal(kind, "error")
                % The id of a reply numbers one of this client's calls, any other an event.
                obj.settle(id, [], problem, [])
            else
                obj.fail(id, problem)
            end
        end

        function message = stamp(obj, payload)
            message = audiom.internal.Message( ...
                sessionId=obj.SessionId, ...
                hostViewGeneration=obj.HostViewGeneration, ...
                sequence=obj.Sequence, ...
                payload=audiom.JsonText(payload, Check=false));
            message = audiom.JsonText(message.toJson(), Check=false);
            obj.Sequence = obj.Sequence + 1;
        end

        function post(obj, text)
            if obj.Ready
                obj.Send(text)
            else
                obj.Held{end + 1} = text;
            end
        end
    end
end

function again = repeatable(method, payload)
% Whether a call does the same when it is done twice: 'yes' or 'no'.
again = 'yes';
isStep = strcmp(method, 'moveAvatar') && contains(payload, '"type":"step"');
if isStep || strcmp(method, 'playHostHit')
    again = 'no';
end
end

function payload = payloadOf(message)
envelope = audiom.internal.Message.fromJson(message);
payload = envelope.payload;
end

% Generated by audiom-codegen from contract 1.5. Do not edit.
