classdef KeyboardTest < matlab.unittest.TestCase
    % KeyboardTest  Real key presses, sent to the window that has the focus.
    %   Needs a display; on Linux also a window manager and xdotool.
    properties (Access = private)
        % Where the focus went, as probe.js tells it.
        Focus = {}
        % Whether probe.js has taken the focus.
        Cleared = false
        % What became of Audiom's words, as probe.js tells it.
        Speech = {}
    end
    methods (Test)
        function showPutsTheFocusInAudiom(testCase)
            map = audiom.show(stations(), NameVariable="Station");
            testCase.addTeardown(@() delete(ancestor(map.Component, 'figure')))
            chosen = [];
            map.SelectionFcn = @remember;
            function remember(~, rows)
                chosen = rows;
            end
            opened = map.AvatarPosition;

            windowFacts('after audiom.show')
            pressKey("v")
            selected = waitUntil(@() isequal(map.SelectedRow, 2), 30);
            testCase.verifyTrue(selected, 'V did not select the row')
            testCase.verifyEqual(chosen, 2)
            pressKey("up")
            moved = waitUntil(@() map.AvatarPosition(1) > opened(1), 30);
            if ~moved
                windowFacts('when the arrow key did not move the avatar')
            end
            testCase.verifyTrue(moved, 'the arrow key did not move the avatar')
        end

        function everyKeyAfterShowMovesTheAvatar(testCase)
            % In R2023b on Linux the focus went about half a second after the first of
            % these keys. They go on for longer than that, each once the last has moved.
            map = audiom.show(stations(), NameVariable="Station");
            testCase.addTeardown(@() delete(ancestor(map.Component, 'figure')))
            for press = 1:30
                before = map.AvatarPosition(1);
                pressKey("up")
                moved = waitUntil(@() map.AvatarPosition(1) > before, 30);
                if ~moved
                    windowFacts(sprintf('when arrow key %d did not move the avatar', press))
                end
                testCase.assertTrue(moved, sprintf('arrow key %d did not move the avatar', press))
            end
        end

        function aFocusTakenFromOutsideComesBack(testCase)
            % Only R2023b on Linux takes it, so matlab.html gives it back only on Linux.
            if ispc
                return
            end
            [fig, ~, runtime, host] = testCase.open();
            figure(fig)
            testCase.assertEqual(runtime.focusRuntime(audiom.FocusRuntimeRequest(target="map")).wait().status, "focused")
            pressKey("up")
            testCase.assertTrue(waitUntil(@() ~isempty(host.Avatars), 30), 'the arrow key did not move the avatar')
            testCase.Cleared = false;
            sendEventToHTMLSource(findall(fig, 'Type', 'uihtml'), 'probeClearFocus', '')
            testCase.assertTrue(waitUntil(@() testCase.Cleared && ~isempty(testCase.Focus), 30), 'the focus did not come back')
            testCase.verifyTrue(logical(testCase.Focus{end}.inside))
            count = numel(host.Avatars);
            pressKey("up")
            testCase.verifyTrue(waitUntil(@() numel(host.Avatars) > count, 30), 'the arrow key did not move the avatar')
            testCase.verifyTrue(isempty(host.Focus) || host.Focus{end}.within, 'MATLAB was told that the focus is gone')
        end

        function tabGoesIntoAudiomAndOut(testCase)
            [fig, before] = testCase.open();
            figure(fig)
            focus(before)
            there = waitUntil(@() testCase.isAt("Before"), 30);
            if ~there
                windowFacts('when the first field has no focus')
            end
            testCase.assertTrue(there, 'the first field has no focus')
            testCase.pressUntil("tab", "After")
            testCase.pressUntil("shiftTab", "Before")
        end

        function soundAndSpeechStartAfterAKeyPress(testCase)
            [fig, ~, runtime] = testCase.open();
            figure(fig)
            testCase.assertEqual(runtime.focusRuntime(audiom.FocusRuntimeRequest(target="map")).wait().status, "focused")
            % Without a key press, a web view may keep this waiting for one.
            early = runtime.resumeAudio(audiom.ResumeAudioRequest());
            runtime.describePoint(audiom.DescribePointRequest(position=[-122.143 47.6495])).wait();
            fprintf('SPEECH before a key press: %d utterances, sound asked for, answered: %d\n', ...
                numel(testCase.Speech), early.Done)
            pressKey("up")
            try
                early.wait();
                fprintf('SPEECH the early call turned the sound on\n')
            catch problem
                fprintf('SPEECH the early call: %s, %s\n', problem.identifier, problem.message)
            end
            testCase.verifyEqual(runtime.resumeAudio(audiom.ResumeAudioRequest()).wait().status, "applied")
            pressKey("up")
            testCase.assertTrue(waitUntil(@() testCase.heard("given"), 30), 'Audiom gives the voice nothing to say')
            % The hosted runners have no sound output, so there the test ends at the voice.
            if ispc && printVoices() > 0
                testCase.verifyTrue(waitUntil(@() testCase.heard("start"), 60), 'no voice of Windows speaks')
            else
                waitUntil(@() testCase.heard("start") || testCase.heard("error"), 30);
            end
            testCase.verifyFalse(testCase.refusedAfterAKey(), 'the web view still wants a key press')
        end
    end
    methods (Access = private)
        function [fig, before, runtime, host] = open(testCase)
            % Audiom in the page of probe.js, between two fields.
            testCase.Focus = {};
            testCase.Speech = {};
            fig = uifigure(Name='Audiom keyboard test');
            testCase.addTeardown(@delete, fig)
            grid = uigridlayout(fig, [3 1], RowHeight={30, '1x', 30});
            before = uieditfield(grid, Value='Before');
            component = uihtml(grid);
            uieditfield(grid, Value='After');
            channel = audiom.internal.Channel(component);
            host = RecordingHost();
            runtime = audiom.Runtime(@(json) channel.send(json), host);
            component.HTMLEventReceivedFcn = @receive;
            function receive(~, event)
                if strcmp(event.HTMLEventName, 'audiom')
                    channel.receive(event, runtime)
                elseif strcmp(event.HTMLEventName, 'probeFocus')
                    testCase.Focus{end + 1} = jsondecode(event.HTMLEventData);
                elseif strcmp(event.HTMLEventName, 'probeCleared')
                    % What comes now is later than the loss.
                    testCase.Focus = {};
                    testCase.Cleared = true;
                elseif strcmp(event.HTMLEventName, 'probeWindow')
                    fprintf('WINDOWS the web view says: %s\n', event.HTMLEventData)
                elseif strcmp(event.HTMLEventName, 'probeProblem')
                    fprintf('PAGE problem: %s\n', event.HTMLEventData)
                elseif strcmp(event.HTMLEventName, 'probeSpeech')
                    fprintf('SPEECH %s\n', event.HTMLEventData)
                    testCase.Speech{end + 1} = jsondecode(event.HTMLEventData);
                end
            end
            component.HTMLSource = probedPage(testCase);
            runtime.start().wait(180);
            runtime.replaceSources(audiom.ReplaceSourcesRequest(stateRevision=1, ...
                snapshot=audiom.SourceSnapshot(sources=audiom.source(stations())))).wait(180);
        end

        function was = heard(testCase, what)
            % Whether an utterance with words in it came to this.
            was = any(cellfun(@(each) strcmp(each.what, what) && ~isempty(each.text), testCase.Speech));
        end

        function was = refusedAfterAKey(testCase)
            was = any(cellfun(@(each) each.activated && strcmp(each.reason, 'not-allowed'), testCase.Speech));
        end

        function at = isAt(testCase, value)
            at = ~isempty(testCase.Focus) && isequal(string(testCase.Focus{end}.value), value);
        end

        function pressUntil(testCase, key, value)
            % Presses a key until the focus is in the field with this value.
            testCase.Focus = {};
            for press = 1:100
                count = numel(testCase.Focus);
                pressKey(key)
                moved = waitUntil(@() numel(testCase.Focus) > count, 20);
                if ~moved || testCase.isAt(value)
                    break
                end
            end
            inside = 0;
            for i = 1:numel(testCase.Focus)
                place = testCase.Focus{i};
                inside = inside + place.inside;
                fprintf('%s %d: inside Audiom %d, %s "%s" value "%s"\n', key, i, place.inside, ...
                    place.element, string(place.label), string(place.value))
            end
            testCase.verifyTrue(testCase.isAt(value), sprintf('%s did not reach %s', key, value))
            testCase.verifyGreaterThan(inside, 0, sprintf('%s passed Audiom by', key))
        end
    end
end
