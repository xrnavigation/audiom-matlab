classdef RuntimeTest < matlab.unittest.TestCase
    % RuntimeTest  The client by itself, with frames the test writes. Needs no window.
    properties (Access = private)
        Sent
        Host
        Runtime
    end
    methods (TestMethodSetup)
        function connect(testCase)
            sent = SentFrames();
            testCase.Sent = sent;
            testCase.Host = RecordingHost();
            testCase.Runtime = audiom.Runtime(@(json) sent.send(json), testCase.Host, "session");
        end
    end
    methods (Test)
        function nothingIsSentBeforeThePageIsReady(testCase)
            testCase.Runtime.start(locale="de", hostViewGeneration=3);
            testCase.Runtime.resumeAudio(audiom.ResumeAudioRequest());
            testCase.verifyEmpty(testCase.Sent.Texts)
            testCase.Runtime.receive('{"kind":"ready"}')
            testCase.verifyEqual(testCase.Sent.Texts, { ...
                '{"kind":"start","id":0,"sessionId":"session","hostViewGeneration":3,"locale":"de"}', ...
                ['{"kind":"call","id":1,"method":"resumeAudio","message":' ...
                '{"sessionId":"session","hostViewGeneration":3,"sequence":0,"payload":{}}}']})
        end

        function aResultAnswersItsOwnCall(testCase)
            testCase.Runtime.receive('{"kind":"ready"}')
            step = testCase.Runtime.moveAvatar(audiom.MoveAvatarRequest( ...
                move=audiom.MoveAvatarRequestMoveStep(direction="up")));
            focus = testCase.Runtime.focusRuntime(audiom.FocusRuntimeRequest(target="map"));
            testCase.Runtime.receive(testCase.result(1, '{"status":"focused"}'))
            testCase.verifyFalse(step.Done)
            testCase.verifyEqual(focus.wait(0), audiom.FocusResult(status="focused"))
            testCase.verifyError(@() step.wait(0), 'audiom:timeout')
            testCase.Runtime.receive(testCase.result(0, '{"status":"blocked"}'))
            testCase.verifyEqual(step.wait(0).status, "blocked")
        end

        function anErrorIsThrownWithItsCode(testCase)
            testCase.Runtime.receive('{"kind":"ready"}')
            reply = testCase.Runtime.resumeAudio(audiom.ResumeAudioRequest());
            testCase.Runtime.receive(['{"kind":"error","id":0,"error":' ...
                '{"code":"stale","message":"An old 100% message","detail":null}}'])
            testCase.verifyError(@() reply.wait(0), 'audiom:stale')
            testCase.verifyEqual(reply.Error.message, 'An old 100% message')
            testCase.verifyEqual(reply.Failure.code, "stale")
        end

        function aPageThatLoadsAgainEndsTheCallsOfTheFirst(testCase)
            testCase.Runtime.receive('{"kind":"ready"}')
            reply = testCase.Runtime.resumeAudio(audiom.ResumeAudioRequest());
            testCase.Runtime.receive('{"kind":"ready"}')
            testCase.verifyError(@() reply.wait(0), 'audiom:sessionReset')
        end

        function anEventReachesTheHostAndIsAnswered(testCase)
            testCase.Runtime.receive('{"kind":"ready"}')
            testCase.Runtime.receive(testCase.event(7, 'onAvatarChanged', ...
                '{"position":[-89.4,43.07],"orientation":90,"visualState":null}'))
            testCase.verifyEqual(testCase.Host.Avatars{1}.position, [-89.4 43.07])
            frame = testCase.Sent.read(1);
            testCase.verifyClass(frame, 'audiom.NativeFrameResult')
            testCase.verifyEqual(frame.id, 7)
            testCase.verifyEqual(audiom.Applied.fromJson(frame.message('payload')), audiom.Applied())
        end

        function aHostThatDoesNothingRefusesASelection(testCase)
            testCase.Runtime.receive('{"kind":"ready"}')
            testCase.Runtime.receive(testCase.event(0, 'requestSelection', ...
                '{"op":"replace","keys":[],"baseRevision":4}'))
            frame = testCase.Sent.read(1);
            testCase.verifyEqual( ...
                audiom.RequestSelectionResult.fromJson(frame.message('payload')), ...
                audiom.RequestSelectionResult(status="rejected", selectionRevision=4))
        end

        function anEventTheClientCannotReadIsRefused(testCase)
            testCase.Runtime.receive('{"kind":"ready"}')
            testCase.verifyWarning( ...
                @() testCase.Runtime.receive(testCase.event(2, 'onAvatarChanged', '{}')), ...
                'audiom:hostError')
            frame = testCase.Sent.read(1);
            testCase.verifyClass(frame, 'audiom.NativeFrameError')
            testCase.verifyEqual(frame.id, 2)
            testCase.verifyEqual(frame.error.code, "hostError")
        end

        function aReplyToNoCallIsNotAnswered(testCase)
            testCase.Runtime.receive('{"kind":"ready"}')
            testCase.verifyWarning( ...
                @() testCase.Runtime.receive(testCase.result(9, 'null')), 'audiom:noCall')
            testCase.verifyWarning( ...
                @() testCase.Runtime.receive('not JSON'), 'audiom:unreadableFrame')
            testCase.verifyEmpty(testCase.Sent.Texts)
        end

        function aRequestWithAWrongValueIsNotSent(testCase)
            testCase.Runtime.receive('{"kind":"ready"}')
            testCase.verifyError(@() audiom.FocusRuntimeRequest(), 'audiom:invalid')
            testCase.verifyError(@() testCase.Runtime.focusRuntime( ...
                audiom.FocusRuntimeRequest(target="nowhere")), 'audiom:invalid')
            testCase.verifyEmpty(testCase.Sent.Texts)
        end
    end
    methods (Access = private)
        function text = result(~, id, payload)
            text = sprintf(['{"kind":"result","id":%d,"message":' ...
                '{"sessionId":"session","hostViewGeneration":0,"sequence":0,"payload":%s}}'], id, payload);
        end
        function text = event(~, id, name, payload)
            text = sprintf(['{"kind":"event","id":%d,"event":"%s","message":' ...
                '{"sessionId":"session","hostViewGeneration":0,"sequence":0,"payload":%s}}'], id, name, payload);
        end
    end
end
