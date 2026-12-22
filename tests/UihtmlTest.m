classdef UihtmlTest < matlab.unittest.TestCase
    % UihtmlTest  What a real uihtml does with matlab.html and the SDK files.
    %   Opens a copy of matlab.html with probe.js in it, and prints what happened for
    %   each check, so that the log of a failed run says why.
    properties (Access = private)
        Problems = {}
        Checks = {}
        Numbers = []
        Echoes = {}
        PageReady = false
        ModuleReady = false
        ProbeDone = false
        Frames = {}
        Resized = 0
    end
    methods (Test)
        function theWebViewRunsAudiom(testCase)
            fprintf('UIHTML MATLAB %s on %s\n', version, computer)
            page = probedPage(testCase);
            fig = uifigure(Name='Audiom probe');
            testCase.addTeardown(@delete, fig)
            component = uihtml(fig, Position=[0 0 fig.Position(3:4)]);
            component.HTMLEventReceivedFcn = @(~, event) testCase.receive(event);
            component.HTMLSource = page;

            waitUntil(@() testCase.PageReady, 180);
            testCase.say('setup ran', testCase.PageReady, '')
            testCase.assertTrue(testCase.PageReady, 'uihtml never called setup')

            count = 1000;
            for number = 0:count - 1
                sendEventToHTMLSource(component, 'probeOrder', number)
            end
            sendEventToHTMLSource(component, 'probeOrderEnd', count)
            texts = testCase.textsToEcho();
            for i = 1:numel(texts)
                sendEventToHTMLSource(component, 'probeEcho', texts{i})
            end
            sendEventToHTMLSource(component, 'probeFiles', testCase.fileList(fileparts(page)))

            waitUntil(@() testCase.ProbeDone, 600);
            testCase.say('the probe finished', testCase.ProbeDone, '')
            waitUntil(@() testCase.ModuleReady, 60);
            testCase.say('the module script ran, and Audiom sent ready', testCase.ModuleReady, '')
            testCase.say('events to MATLAB keep their order', isequal(testCase.Numbers, 0:count - 1), ...
                sprintf('%d of %d arrived', numel(testCase.Numbers), count))
            waitUntil(@() numel(testCase.Echoes) >= numel(texts), 60);
            for i = 1:numel(texts)
                testCase.sayEcho(texts, i)
            end
            testCase.checkFrame(component, 'once Audiom is ready')
            % What gives MATLAB a reason to set the frame's attributes again.
            count = testCase.Resized;
            fig.Position(3:4) = fig.Position(3:4) + 60;
            component.Position(3:4) = fig.Position(3:4);
            testCase.say('the page got its new size', waitUntil(@() testCase.Resized > count, 60), '')
            testCase.checkFrame(component, 'after the figure changed its size')
            figure(fig)
            field = uieditfield(fig);
            focus(field)
            testCase.checkFrame(component, 'after another control had the focus')
            if ispc
                try
                    voices = actxserver('SAPI.SpVoice').GetVoices('', '');
                    fprintf('UIHTML     speech: Windows itself has %d voices\n', voices.Count)
                catch problem
                    fprintf('UIHTML     speech: no answer from Windows: %s\n', problem.message)
                end
            end
            for i = 1:numel(testCase.Problems)
                fprintf('UIHTML page problem: %s\n', testCase.Problems{i})
            end

            testCase.verifyEmpty(testCase.Problems, 'the page has problems')
            failed = {};
            for i = 1:numel(testCase.Checks)
                if ~testCase.Checks{i}.ok
                    failed{end + 1} = testCase.Checks{i}.check; %#ok<AGROW>
                end
            end
            testCase.verifyEmpty(failed, sprintf('%s; ', failed{:}))
        end
    end
    methods (Access = private)
        function json = fileList(testCase, folder)
            % As dir names it, which on Windows can be longer than the path it is given.
            top = dir(folder);
            folder = top(1).folder;
            files = dir(fullfile(folder, '**', '*'));
            files = files(~[files.isdir]);
            list = cell(1, numel(files));
            for i = 1:numel(files)
                path = fullfile(files(i).folder, files(i).name);
                path = strrep(path(numel(folder) + 2:end), '\', '/');
                % By the names Audiom asks for.
                path = regexprep(path, '\.(mp3|webp)\.png$', '.$1');
                list{i} = struct('path', path, 'size', files(i).bytes);
            end
            json = jsonencode(struct('files', {list}, 'names', {testCase.giveNames(folder)}));
        end

        function checkFrame(testCase, component, when)
            count = numel(testCase.Frames);
            drawnow
            sendEventToHTMLSource(component, 'probeFrame', '')
            waitUntil(@() numel(testCase.Frames) > count, 60);
            testCase.assertGreaterThan(numel(testCase.Frames), count, 'the page does not answer')
            frame = testCase.Frames{end};
            good = isequal(frame.title, 'Audiom') && ~isequal(frame.tabindex, '-1');
            testCase.say(['Tab can reach the frame ' when], good, jsonencode(frame))
        end

        function names = giveNames(~, folder)
            % Copies one sound to several names, to see which of them uihtml refuses.
            extensions = {'mp3', 'webp', 'png', 'ico', 'wav', 'oga', 'ogg', 'webm', 'm4a', 'bin', 'txt'};
            mkdir(folder, 'names')
            names = cell(size(extensions));
            for i = 1:numel(extensions)
                names{i} = ['sound.' extensions{i}];
                copyfile(fullfile(folder, 'audio', 'accommodation_short.mp3.png'), ...
                    fullfile(folder, 'names', names{i}))
            end
        end

        function texts = textsToEcho(~)
            special = ['quote " backslash \ slash / ' char([233 26085 26412 55357 56832 8232 10 9])];
            texts = {'{"list":[1],"none":null}', '123', 'true', special, ...
                repmat('0123456789', 1, 1e5), repmat('0123456789', 1, 5e5)};
        end

        function receive(testCase, event)
            switch event.HTMLEventName
                case 'probe'
                    data = jsondecode(event.HTMLEventData);
                    testCase.say(data.check, data.ok, data.detail)
                case 'probeNote'
                    fprintf('UIHTML     %s\n', event.HTMLEventData)
                case 'probeProblem'
                    testCase.Problems{end + 1} = event.HTMLEventData;
                case 'probeOrder'
                    testCase.Numbers(end + 1) = event.HTMLEventData;
                case 'probeEcho'
                    testCase.Echoes{end + 1} = event.HTMLEventData;
                case 'probeReady'
                    testCase.PageReady = true;
                case 'probeFrame'
                    testCase.Frames{end + 1} = jsondecode(event.HTMLEventData);
                case 'probeResized'
                    testCase.Resized = testCase.Resized + 1;
                case 'probeDone'
                    testCase.ProbeDone = true;
                case 'audiom'
                    fprintf('UIHTML frame from Audiom, a %s: %s\n', ...
                        class(event.HTMLEventData), string(event.HTMLEventData))
                    testCase.ModuleReady = true;
            end
        end

        function say(testCase, check, ok, detail)
            words = {'NO ', 'yes'};
            fprintf('UIHTML %s %s: %s\n', words{ok + 1}, check, detail)
            testCase.Checks{end + 1} = struct('check', check, 'ok', logical(ok));
        end

        function sayEcho(testCase, texts, i)
            check = sprintf('text %d comes back unchanged', i);
            if i > numel(testCase.Echoes)
                testCase.say(check, false, 'it never came')
                return
            end
            echo = testCase.Echoes{i};
            same = (ischar(echo) || isstring(echo)) && strcmp(echo, texts{i});
            testCase.say(check, same, sprintf('sent %d characters, got a %s of %d', ...
                numel(texts{i}), class(echo), numel(echo)))
        end
    end
end
