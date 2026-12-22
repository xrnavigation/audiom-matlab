classdef Runtime < audiom.internal.Client
    % Runtime  Calls Audiom on a page, with one method for each method of the contract.
    %   runtime = audiom.Runtime(send, host) sends each message with send(json) and
    %   gives the events of Audiom to host, an audiom.Host. Give each message that
    %   comes back to runtime.receive(json).
    %
    %   Each method returns an audiom.Reply at once: result = runtime.hello(...).wait().
    properties (Constant)
        % The contract these files were generated from.
        ContractVersion = "1.5"
        ErrorCodes = ["stale", "sessionReset", "timeout", "tooLarge", "incompatibleVersion", "runtimeUnreachable", "notInUniverse", "activationRequired", "hostError"]
    end
    methods
        function obj = Runtime(varargin)
            obj@audiom.internal.Client(varargin{:});
        end

        function reply = start(obj, options)
            % start  Starts Audiom on the page. Once for each page, before any other call.
            %   Named arguments, all optional:
            %     hostViewGeneration: whole number
            %     locale: text
            %     rulesBase: text
            %     paintsStyles: true or false
            %     hideWelcome: true or false
            %     hideTouchControls: true or false
            arguments
                obj
                options.hostViewGeneration
                options.locale
                options.rulesBase
                options.paintsStyles
                options.hideWelcome
                options.hideTouchControls
            end
            generation = 0;
            if isfield(options, 'hostViewGeneration')
                generation = options.hostViewGeneration;
            end
            given = namedargs2cell(options);
            reply = obj.begin(generation, @(id) audiom.NativeFrameStart(given{:}, id=id, sessionId=obj.SessionId));
        end

        function reply = hello(obj, request)
            % hello  Takes audiom.HelloRequest, and answers audiom.HelloResult.
            reply = obj.call('hello', audiom.internal.Writer.nested(request, 'audiom.HelloRequest', 'hello'), @(x) audiom.HelloResult.fromJson(x));
        end

        function reply = describeSource(obj, request)
            % describeSource  Takes audiom.DescribeSourceRequest, and answers audiom.DescribeSourceResult.
            reply = obj.call('describeSource', audiom.internal.Writer.nested(request, 'audiom.DescribeSourceRequest', 'describeSource'), @(x) audiom.DescribeSourceResult.fromJson(x));
        end

        function reply = replaceSources(obj, request)
            % replaceSources  Takes audiom.ReplaceSourcesRequest, and answers audiom.StateApplied.
            reply = obj.call('replaceSources', audiom.internal.Writer.nested(request, 'audiom.ReplaceSourcesRequest', 'replaceSources'), @(x) audiom.StateApplied.fromJson(x));
        end

        function reply = setEffectiveState(obj, request)
            % setEffectiveState  Takes audiom.SetEffectiveStateRequest, and answers audiom.StateApplied.
            reply = obj.call('setEffectiveState', audiom.internal.Writer.nested(request, 'audiom.SetEffectiveStateRequest', 'setEffectiveState'), @(x) audiom.StateApplied.fromJson(x));
        end

        function reply = setHostSelection(obj, request)
            % setHostSelection  Takes audiom.SetHostSelectionRequest, and answers audiom.SetHostSelectionResult.
            reply = obj.call('setHostSelection', audiom.internal.Writer.nested(request, 'audiom.SetHostSelectionRequest', 'setHostSelection'), @(x) audiom.SetHostSelectionResult.fromJson(x));
        end

        function reply = openFeatureContent(obj, request)
            % openFeatureContent  Takes audiom.FeatureReference, and answers audiom.Applied.
            reply = obj.call('openFeatureContent', audiom.internal.Writer.nested(request, 'audiom.FeatureReference', 'openFeatureContent'), @(x) audiom.Applied.fromJson(x));
        end

        function reply = restoreAvatar(obj, request)
            % restoreAvatar  Takes audiom.RestoreAvatarRequest, and answers audiom.Applied.
            reply = obj.call('restoreAvatar', audiom.internal.Writer.nested(request, 'audiom.RestoreAvatarRequest', 'restoreAvatar'), @(x) audiom.Applied.fromJson(x));
        end

        function reply = focusRuntime(obj, request)
            % focusRuntime  Takes audiom.FocusRuntimeRequest, and answers audiom.FocusResult.
            reply = obj.call('focusRuntime', audiom.internal.Writer.nested(request, 'audiom.FocusRuntimeRequest', 'focusRuntime'), @(x) audiom.FocusResult.fromJson(x));
        end

        function reply = setHostLifecycle(obj, request)
            % setHostLifecycle  Takes audiom.SetHostLifecycleRequest, and answers audiom.Applied.
            reply = obj.call('setHostLifecycle', audiom.internal.Writer.nested(request, 'audiom.SetHostLifecycleRequest', 'setHostLifecycle'), @(x) audiom.Applied.fromJson(x));
        end

        function reply = reportHostError(obj, request)
            % reportHostError  Takes audiom.RuntimeFailure, and answers audiom.Applied.
            reply = obj.call('reportHostError', audiom.internal.Writer.nested(request, 'audiom.RuntimeFailure', 'reportHostError'), @(x) audiom.Applied.fromJson(x));
        end

        function reply = moveAvatar(obj, request)
            % moveAvatar  Takes audiom.MoveAvatarRequest, and answers audiom.MoveAvatarResult.
            reply = obj.call('moveAvatar', audiom.internal.Writer.nested(request, 'audiom.MoveAvatarRequest', 'moveAvatar'), @(x) audiom.MoveAvatarResult.fromJson(x));
        end

        function reply = resumeAudio(obj, request)
            % resumeAudio  Takes audiom.ResumeAudioRequest, and answers audiom.Applied.
            reply = obj.call('resumeAudio', audiom.internal.Writer.nested(request, 'audiom.ResumeAudioRequest', 'resumeAudio'), @(x) audiom.Applied.fromJson(x));
        end

        function reply = describePoint(obj, request)
            % describePoint  Takes audiom.DescribePointRequest, and answers audiom.DescribePointResult.
            reply = obj.call('describePoint', audiom.internal.Writer.nested(request, 'audiom.DescribePointRequest', 'describePoint'), @(x) audiom.DescribePointResult.fromJson(x));
        end

        function reply = evaluateRecords(obj, request)
            % evaluateRecords  Takes audiom.EvaluateRecordsRequest, and answers audiom.EvaluateRecordsResult.
            reply = obj.call('evaluateRecords', audiom.internal.Writer.nested(request, 'audiom.EvaluateRecordsRequest', 'evaluateRecords'), @(x) audiom.EvaluateRecordsResult.fromJson(x));
        end

        function reply = setStepSize(obj, request)
            % setStepSize  Takes audiom.SetStepSizeRequest, and answers audiom.Applied.
            reply = obj.call('setStepSize', audiom.internal.Writer.nested(request, 'audiom.SetStepSizeRequest', 'setStepSize'), @(x) audiom.Applied.fromJson(x));
        end

        function reply = setNavigationExtent(obj, request)
            % setNavigationExtent  Takes audiom.SetNavigationExtentRequest, and answers audiom.Applied.
            reply = obj.call('setNavigationExtent', audiom.internal.Writer.nested(request, 'audiom.SetNavigationExtentRequest', 'setNavigationExtent'), @(x) audiom.Applied.fromJson(x));
        end

        function reply = playHostHit(obj, request)
            % playHostHit  Takes audiom.PlayHostHitRequest, and answers audiom.PlayHostHitResult.
            reply = obj.call('playHostHit', audiom.internal.Writer.nested(request, 'audiom.PlayHostHitRequest', 'playHostHit'), @(x) audiom.PlayHostHitResult.fromJson(x));
        end

        function reply = setRules(obj, request)
            % setRules  Takes audiom.SetRulesRequest, and answers audiom.Applied.
            reply = obj.call('setRules', audiom.internal.Writer.nested(request, 'audiom.SetRulesRequest', 'setRules'), @(x) audiom.Applied.fromJson(x));
        end

        function reply = setBaseLayer(obj, request)
            % setBaseLayer  Takes audiom.SetBaseLayerRequest, and answers audiom.Applied.
            reply = obj.call('setBaseLayer', audiom.internal.Writer.nested(request, 'audiom.SetBaseLayerRequest', 'setBaseLayer'), @(x) audiom.Applied.fromJson(x));
        end
    end
    methods (Access = protected)
        function json = handleEvent(obj, event, payload)
            switch event
                case "onAvatarChanged"
                    result = obj.Host.onAvatarChanged(audiom.OnAvatarChangedRequest.fromJson(payload));
                    json = audiom.internal.Writer.nested(result, 'audiom.Applied', 'onAvatarChanged');
                case "requestSelection"
                    result = obj.Host.requestSelection(audiom.RequestSelectionRequest.fromJson(payload));
                    json = audiom.internal.Writer.nested(result, 'audiom.RequestSelectionResult', 'requestSelection');
                case "requestViewpoint"
                    result = obj.Host.requestViewpoint(audiom.RequestViewpointRequest.fromJson(payload));
                    json = audiom.internal.Writer.nested(result, 'audiom.Applied', 'requestViewpoint');
                case "requestHostFocus"
                    result = obj.Host.requestHostFocus(audiom.RequestHostFocusRequest.fromJson(payload));
                    json = audiom.internal.Writer.nested(result, 'audiom.FocusResult', 'requestHostFocus');
                case "onFocusChanged"
                    result = obj.Host.onFocusChanged(audiom.OnFocusChangedRequest.fromJson(payload));
                    json = audiom.internal.Writer.nested(result, 'audiom.Applied', 'onFocusChanged');
                case "onActivationRequired"
                    result = obj.Host.onActivationRequired(audiom.OnActivationRequiredRequest.fromJson(payload));
                    json = audiom.internal.Writer.nested(result, 'audiom.Applied', 'onActivationRequired');
                case "onFeatureEntered"
                    result = obj.Host.onFeatureEntered(audiom.FeatureReference.fromJson(payload));
                    json = audiom.internal.Writer.nested(result, 'audiom.Applied', 'onFeatureEntered');
                case "onFeatureExited"
                    result = obj.Host.onFeatureExited(audiom.FeatureReference.fromJson(payload));
                    json = audiom.internal.Writer.nested(result, 'audiom.Applied', 'onFeatureExited');
                case "onRuntimeStatus"
                    result = obj.Host.onRuntimeStatus(audiom.OnRuntimeStatusRequest.fromJson(payload));
                    json = audiom.internal.Writer.nested(result, 'audiom.Applied', 'onRuntimeStatus');
                case "onRuntimeError"
                    result = obj.Host.onRuntimeError(audiom.RuntimeFailure.fromJson(payload));
                    json = audiom.internal.Writer.nested(result, 'audiom.Applied', 'onRuntimeError');
                case "onStyleChanged"
                    result = obj.Host.onStyleChanged(audiom.OnStyleChangedRequest.fromJson(payload));
                    json = audiom.internal.Writer.nested(result, 'audiom.Applied', 'onStyleChanged');
                case "onRuntimeErrorCleared"
                    result = obj.Host.onRuntimeErrorCleared(audiom.OnRuntimeErrorClearedRequest.fromJson(payload));
                    json = audiom.internal.Writer.nested(result, 'audiom.Applied', 'onRuntimeErrorCleared');
                otherwise
                    error('audiom:hostError', 'No contract event %s', event)
            end
        end
    end
end

% Generated by audiom-codegen from contract 1.5. Do not edit.
