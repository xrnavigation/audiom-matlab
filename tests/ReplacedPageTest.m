classdef ReplacedPageTest < matlab.unittest.TestCase
    % ReplacedPageTest  What makes MATLAB put another page in the place of the one of a
    %   uihtml. Prints for each way to open Audiom how many pages there were, in VARIANT
    %   lines. Only what matlab.html ships with must do with one.
    properties (TestParameter)
        parent = struct('inTheFigure', false, 'inAGrid', true)
        source = struct('beforeTheFigureIsDrawn', false, 'afterTheFigureIsDrawn', true)
        frame = struct('withOurTitleAndTabindex', true, 'withTheFrameAsMatlabMadeIt', false)
        notices = struct('keptFromMatlab', true, 'heardByMatlab', false)
    end
    methods (Test)
        function howManyPages(testCase, parent, source, frame, notices)
            page = testCase.page(frame, notices);
            pages = zeros(1, 3);
            for i = 1:numel(pages)
                pages(i) = testCase.open(page, parent, source);
            end
            fprintf('VARIANT grid %d, source after drawing %d, our title and tabindex %d, notices kept from MATLAB %d: pages %s\n', ...
                parent, source, frame, notices, mat2str(pages))
            if notices
                testCase.verifyEqual(pages, ones(size(pages)))
            end
        end
    end
    methods (Access = private)
        function file = page(testCase, frame, notices)
            folder = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            copyfile(fullfile(fileparts(fileparts(mfilename('fullpath'))), 'toolbox', 'sdk'), folder)
            file = fullfile(folder, 'matlab.html');
            if ~frame
                changeFile(testCase, file, 'const frame = window.frameElement;', 'const frame = null;')
            end
            if ~notices
                changeFile(testCase, file, 'event.stopImmediatePropagation()', 'void 0')
            end
        end

        function count = open(~, page, inGrid, afterDrawing)
            fig = uifigure(Name='Audiom pages');
            closed = onCleanup(@() delete(fig));
            if inGrid
                component = uihtml(uigridlayout(fig, [1 1], Padding=[0 0 0 0]));
            else
                component = uihtml(fig, Position=[0 0 fig.Position(3:4)]);
            end
            channel = audiom.internal.Channel(component);
            runtime = audiom.Runtime(@(json) channel.send(json), RecordingHost());
            pages = {};
            component.HTMLEventReceivedFcn = @receive;
            function receive(~, event)
                pages{end + 1} = event.HTMLEventData.page;
                channel.receive(event, runtime)
            end
            if afterDrawing
                drawnow
            end
            component.HTMLSource = page;
            runtime.RestoreFcn = @() runtime.start();
            runtime.start().wait(180);
            runtime.replaceSources(audiom.ReplaceSourcesRequest(stateRevision=1, ...
                snapshot=audiom.SourceSnapshot(sources=audiom.source(stations())))).wait(180);
            runtime.focusRuntime(audiom.FocusRuntimeRequest(target="map")).wait();
            % The notice comes with a frame that is drawn after this.
            waitUntil(@isReplaced, 3);
            count = numel(unique(pages));
            function is = isReplaced
                is = numel(unique(pages)) > 1;
            end
        end
    end
end
