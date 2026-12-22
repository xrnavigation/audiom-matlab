classdef RoundTripTest < matlab.unittest.TestCase
    % RoundTripTest  The generated client against matlab.html in a real uihtml.
    methods (Test)
        function aStepUpInTheDemoParkMovesTheAvatarNorth(testCase)
            fig = uifigure(Name='Audiom');
            testCase.addTeardown(@delete, fig)
            component = uihtml(fig, Position=[0 0 fig.Position(3:4)]);
            host = RecordingHost();
            runtime = audiom.Runtime( ...
                @(json) sendEventToHTMLSource(component, 'audiom', json), host);
            component.HTMLEventReceivedFcn = @(~, event) runtime.receive(event.HTMLEventData);
            root = fileparts(fileparts(mfilename('fullpath')));
            component.HTMLSource = fullfile(root, 'toolbox', 'sdk', 'matlab.html');

            runtime.start(locale="en").wait(180);
            hello = runtime.hello(audiom.HelloRequest( ...
                product="audiom-matlab tests", version="1", ...
                contractVersion=runtime.ContractVersion, capabilities=strings(1, 0))).wait();
            testCase.verifyEqual(hello.contractVersion, runtime.ContractVersion)

            rules = audiom.JsonText(['{"version":2,"rules":[{"filter":["==",["get","kind"],"park"],' ...
                '"output":{"ruleName":"park","ruleType":"park","name":["get","label"]}}]}']);
            testCase.verifyEqual( ...
                runtime.setRules(audiom.SetRulesRequest(name="demo-park", rules=rules)).wait(), ...
                audiom.Applied())
            applied = runtime.replaceSources(audiom.ReplaceSourcesRequest( ...
                snapshot=audiom.SourceSnapshot(sources=park()), stateRevision=1)).wait(180);
            testCase.verifyEqual(applied, audiom.StateApplied(stateRevision=1))
            testCase.assertNotEmpty(host.Viewpoints)
            opened = host.Viewpoints{1}.center;

            moved = runtime.moveAvatar(audiom.MoveAvatarRequest( ...
                move=audiom.MoveAvatarRequestMoveStep(direction="up"))).wait();
            testCase.verifyEqual(moved.status, "moved")
            started = tic;
            while isempty(host.Avatars) && toc(started) < 60
                drawnow
                pause(0.01)
            end
            testCase.assertNotEmpty(host.Avatars, 'onAvatarChanged never came')
            testCase.verifyGreaterThan(host.Avatars{end}.position(2), opened(2))
            for i = 1:numel(host.Errors)
                fprintf('Audiom reported %s: %s\n', host.Errors{i}.code, host.Errors{i}.message)
            end
            testCase.verifyEmpty(host.Errors)
        end
    end
end

function source = park()
ring = [-122.1436 47.6491; -122.1424 47.6491; -122.1424 47.6503; -122.1436 47.6503; -122.1436 47.6491];
attributes = containers.Map({'label', 'kind'}, {'Demo Park', 'park'}, 'UniformValues', false);
source = audiom.HostSource( ...
    id="areas", name="Demo park", geometryFamily="polygon", mapType="standard", ...
    rulesRef=audiom.RulesRefPushed(name="demo-park"), disposition="bound", recordCount=1, ...
    status=audiom.HostSourceStatusComplete(), ...
    records=audiom.HostRecord( ...
        key=audiom.HostKey(mainDataSourceId="demo", backingLayerId="areas", recordId="park"), ...
        attributes=attributes, ...
        geometry=audiom.GeometryPolygon(coordinates={ring})));
end
