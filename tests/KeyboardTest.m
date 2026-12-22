classdef KeyboardTest < matlab.unittest.TestCase
    % KeyboardTest  Real key presses, sent to the window that has the focus.
    %   Needs a display; on Linux also a window manager and xdotool.
    properties (Access = private)
        % Where the focus went, as probe.js tells it.
        Focus = {}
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
            if ~selected && isunix
                % Tells what the window needs before keys arrive in Audiom. The test has failed all the same.
                for change = ["away and back" "click"]
                    windowChange(change)
                    pressKey("v")
                    fprintf('WINDOWS after "%s", V selects the row: %d\n', change, ...
                        waitUntil(@() isequal(map.SelectedRow, 2), 30))
                end
            end
            testCase.verifyTrue(selected, 'V did not select the row')
            testCase.verifyEqual(chosen, 2)
            pressKey("up")
            testCase.verifyTrue(waitUntil(@() map.AvatarPosition(1) > opened(1), 30), ...
                'the arrow key did not move the avatar')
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
            if ispc
                printVoices()
                testCase.verifyTrue(waitUntil(@() testCase.heard("start"), 60), 'no voice of Windows speaks')
            else
                waitUntil(@() testCase.heard("start") || testCase.heard("error"), 30);
            end
            testCase.verifyFalse(testCase.refusedAfterAKey(), 'the web view still wants a key press')
        end
    end
    methods (Access = private)
        function [fig, before, runtime] = open(testCase)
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
            runtime = audiom.Runtime(@(json) channel.send(json), RecordingHost());
            component.HTMLEventReceivedFcn = @receive;
            function receive(~, event)
                if strcmp(event.HTMLEventName, 'audiom')
                    channel.receive(event, runtime)
                elseif strcmp(event.HTMLEventName, 'probeFocus')
                    testCase.Focus{end + 1} = jsondecode(event.HTMLEventData);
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
