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

        function theCallsGoToThePageThatTakesItsPlace(testCase)
            runtime = testCase.Runtime;
            sent = testCase.Sent;
            restored = 0;
            runtime.RestoreFcn = @restore;
            function restore
                restored = restored + 1;
                runtime.start();
            end
            runtime.receive('{"kind":"ready"}')
            started = runtime.start();
            drop = runtime.moveAvatar(audiom.MoveAvatarRequest( ...
                move=audiom.MoveAvatarRequestMoveDrop(position=[1 2])));
            step = runtime.moveAvatar(audiom.MoveAvatarRequest( ...
                move=audiom.MoveAvatarRequestMoveStep(direction="up")));
            testCase.verifyEqual(restored, 0)

            runtime.receive('{"kind":"ready"}')
            testCase.verifyEqual(restored, 1)
            testCase.assertNumElements(sent.Texts, 5)
            testCase.verifyClass(sent.read(4), 'audiom.NativeFrameStart')
            again = sent.read(5);
            testCase.verifyEqual(again.id, 4)
            testCase.verifySubstring(sent.Texts{5}, '"position":[1,2]')
            testCase.verifyTrue(started.Done)
            testCase.verifyEmpty(started.Error)
            testCase.verifyError(@() step.wait(0), 'audiom:sessionReset')

            % What the last page still says, or says of the calls it got, is no news.
            testCase.verifyWarningFree(@() runtime.receive(testCase.result(1, '{"status":"blocked"}')))
            testCase.verifyFalse(drop.Done)
            runtime.receive(testCase.result(4, '{"status":"moved"}'))
            testCase.verifyEqual(drop.wait(0).status, "moved")
        end

        function theChannelLeavesOutWhatItHadBefore(testCase)
            channel = audiom.internal.Channel([]);
            testCase.Runtime.start();
            give('one', 1, '{"kind":"ready"}')
            give('one', 1, '{"kind":"ready"}')
            testCase.verifyNumElements(testCase.Sent.Texts, 1)
            call = testCase.Runtime.resumeAudio(audiom.ResumeAudioRequest());
            % Another page, and a late event of the first.
            give('two', 1, '{"kind":"ready"}')
            give('one', 2, '{"kind":"ready"}')
            testCase.verifyEqual(channel.Page, 'two')
            testCase.verifyError(@() call.wait(0), 'audiom:sessionReset')
            function give(page, number, json)
                channel.receive(struct('HTMLEventName', 'audiom', 'HTMLEventData', ...
                    struct('page', page, 'number', number, 'json', json)), testCase.Runtime)
            end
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
