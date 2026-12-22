classdef ViewTest < matlab.unittest.TestCase
    % ViewTest  audiom.show and audiom.View with a real uihtml. Needs a display.
    methods (Test)
        function showOpensAudiomWithTheData(testCase)
            map = testCase.show(stations(), NameVariable="Station");
            testCase.verifyEqual(map.AvatarPosition, [47.6495 -122.143], AbsTol=1e-6)
            testCase.verifyEqual(testCase.namesAt(map, 47.6495, -122.143), "Middle")
        end

        function updateKeepsTheAvatarAndTheSelectedRecord(testCase)
            data = stations();
            map = testCase.show(data, NameVariable="Station", IdVariable="Station");
            testCase.assertTrue(map.moveTo(47.6496, -122.1429))
            testCase.assertTrue(waitUntil(@() abs(map.AvatarPosition(1) - 47.6496) < 1e-6, 60))
            map.select(1)

            data = flip(data);
            data.Lat(1) = 47.6498;
            map.update(data)
            testCase.verifyEqual(map.SelectedRow, 3)
            testCase.verifyEqual(map.AvatarPosition, [47.6496 -122.1429], AbsTol=1e-6)
            testCase.verifyEqual(testCase.namesAt(map, 47.6498, -122.1424), "North")
            map.update(data(1:2, :))
            testCase.verifyEmpty(map.SelectedRow)
            testCase.verifyTrue(map.moveTo(47.6496, -122.1429), 'Audiom still answers')
        end

        function rulesNameTheRecords(testCase)
            folder = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            file = fullfile(folder, 'rules.json');
            writelines(['{"version":2,"rules":[{"filter":["has","Station"],"output":{' ...
                '"ruleName":"station","ruleType":"station","name":["concat","Station ",["get","Station"]]}}]}'], file)
            map = testCase.show(stations(), Rules=file);
            testCase.verifyEqual(testCase.namesAt(map, 47.6495, -122.143), "Station Middle")
            map.update(stations())
            testCase.verifyEqual(testCase.namesAt(map, 47.6495, -122.143), "Station Middle")
        end

        function aSourceMadeBefore(testCase)
            map = testCase.show(audiom.source(stations(), NameVariable="Station"));
            testCase.verifyEqual(testCase.namesAt(map, 47.6495, -122.143), "Middle")
        end

        function selecting(testCase)
            map = testCase.show(stations(), IdVariable="Station");
            heard = {};
            map.SelectionFcn = @remember;
            function remember(view, rows)
                heard{end + 1} = {view, rows};
            end
            testCase.verifyEmpty(map.SelectedRow)
            testCase.ask(map, "replace", "North", 0)
            testCase.verifyEqual(map.SelectedRow, 3)
            testCase.verifyEqual(heard, {{map, 3}})
            testCase.ask(map, "add", "South", 1)
            testCase.verifyEqual(map.SelectedRow, [1 3])
            testCase.ask(map, "remove", "North", 2)
            testCase.verifyEqual(map.SelectedRow, 1)
            % One made before Audiom knew of the last selection, and one of a record that is not there.
            testCase.ask(map, "replace", "Middle", 0)
            testCase.ask(map, "replace", "East", 3)
            testCase.verifyEqual(map.SelectedRow, 1)
            testCase.verifyNumElements(heard, 3)

            map.select(2)
            testCase.verifyEqual(map.SelectedRow, 2)
            map.select([])
            testCase.verifyEmpty(map.SelectedRow)
            testCase.verifyError(@() map.select(4), 'audiom:invalid')
            testCase.verifyNumElements(heard, 3, 'a selection made in MATLAB is no news to it')
        end

        function anErrorInSelectionFcnIsAWarning(testCase)
            map = testCase.show(stations());
            map.SelectionFcn = @(~, ~) error('mine:broken', 'broken');
            testCase.verifyWarning(@() testCase.ask(map, "replace", "1", 0), 'audiom:selectionFcn')
            testCase.verifyEqual(map.SelectedRow, 1)
        end

        function geographicAxesFollowTheAvatar(testCase)
            map = testCase.show(stations());
            fig = uifigure(Name='Map');
            testCase.addTeardown(@delete, fig)
            gx = geoaxes(fig);
            geoplot(gx, 47.65, -122.14, 'b.')
            geolimits(gx, [47.6 47.7], [-122.2 -122.1])
            zoom = gx.ZoomLevel;
            map.attach(gx)
            marker = findobj(gx, Tag="AudiomAvatar");
            testCase.verifyEqual([marker.LatitudeData marker.LongitudeData], [47.6495 -122.143], AbsTol=1e-6)
            testCase.verifyNumElements(gx.Children, 2, 'what was in the axes stays')

            testCase.assertTrue(map.moveTo(47.6496, -122.1429))
            testCase.verifyTrue(waitUntil(@() abs(marker.LatitudeData - 47.6496) < 1e-6, 60))
            testCase.verifyEqual(gx.MapCenter, [47.6496 -122.1429], AbsTol=1e-4)
            testCase.verifyEqual(gx.ZoomLevel, zoom, AbsTol=1e-6)
        end

        function aClickOnTheAxesDropsTheAvatar(testCase)
            % The two figures lie side by side, so that the click hits the axes.
            fig = uifigure(Name='Map', Position=[20 80 460 360]);
            testCase.addTeardown(@delete, fig)
            gx = geoaxes(fig);
            geolimits(gx, [47 49], [-123 -121])
            map = testCase.show([47 48 49], [-123 -122 -121]);
            set(ancestor(map.Component, 'figure'), Position=[520 80 460 360])
            map.attach(gx)
            drop = gx.ButtonDownFcn;
            clicked = [];
            gx.ButtonDownFcn = @click;
            function click(axes, event)
                clicked = axes.CurrentPoint(1, 1:2);
                drop(axes, event);
            end
            opened = map.AvatarPosition;
            drawnow
            clickOn(gx, 40, 40)
            testCase.assertTrue(waitUntil(@wasClicked, 60), 'the axes got no click')
            function was = wasClicked
                was = ~isempty(clicked);
            end
            fprintf('The click was at %g, %g\n', clicked)
            testCase.verifyGreaterThan(clicked, opened, 'the click was up and to the right')
            testCase.verifyTrue(waitUntil(@() max(abs(map.AvatarPosition - clicked)) < 1e-6, 60))
        end

        function aCallThatRunsWhenThePageIsReplacedIsAnswered(testCase)
            map = testCase.show(stations(), NameVariable="Station", IdVariable="Station");
            isRestored = testCase.takeThePageAway(map);
            % No page is there to answer them.
            names = map.Runtime.describePoint(audiom.DescribePointRequest(position=[-122.143 47.6495]));
            drop = map.Runtime.moveAvatar(audiom.MoveAvatarRequest( ...
                move=audiom.MoveAvatarRequestMoveDrop(position=[-122.1429 47.6496])));
            testCase.assertFalse(names.Done)
            testCase.givePage(map)
            data = stations();
            data.Lat(1) = 47.6492;
            map.update(data)

            testCase.assertTrue(waitUntil(isRestored, 180), 'no other page came')
            testCase.verifyEqual(names.wait(180).features(1).name, "Middle")
            testCase.verifyEqual(drop.wait().status, "moved")
            testCase.verifyEqual(testCase.namesAt(map, 47.6492, -122.1436), "South")
            testCase.verifyTrue(waitUntil(@() max(abs(map.AvatarPosition - [47.6496 -122.1429])) < 1e-6, 60))
        end

        function aPageThatLoadsAgainGetsEverythingBack(testCase)
            map = testCase.show(stations(), NameVariable="Station", IdVariable="Station");
            testCase.assertTrue(map.moveTo(47.6496, -122.1429))
            testCase.assertTrue(waitUntil(@() abs(map.AvatarPosition(1) - 47.6496) < 1e-6, 60))
            map.select(1)
            isRestored = testCase.takeThePageAway(map);
            testCase.givePage(map)
            testCase.assertTrue(waitUntil(isRestored, 180), 'no other page came')
            testCase.verifyEqual(testCase.namesAt(map, 47.6495, -122.143), "Middle")
            testCase.verifyTrue(waitUntil(@() max(abs(map.AvatarPosition - [47.6496 -122.1429])) < 1e-6, 60))
            testCase.verifyEqual(map.SelectedRow, 1)
            map.update(stations())
            testCase.verifyEqual(map.SelectedRow, 1)
        end

        function matlabReplacesAPageWithAnError(testCase)
            map = testCase.show(stations(), NameVariable="Station");
            restore = map.Runtime.RestoreFcn;
            pages = 0;
            map.Runtime.RestoreFcn = @again;
            function again
                restore()
                pages = pages + 1;
            end
            % The same page, with an error to order.
            folder = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            page = fullfile(folder, 'matlab.html');
            copyfile(fileparts(map.Component.HTMLSource), folder)
            changeFile(testCase, page, '</head>', ['<script>{ const { setup } = window; window.setup = (component) => {' ...
                'component.addEventListener("breakPage", () => setTimeout(() => { throw new Error("broken"); }, 0));' ...
                'setup(component); }; }</script></head>'])
            map.Component.HTMLSource = page;
            testCase.assertTrue(waitUntil(@isThere, 180), 'the page with the error did not come')
            % An anonymous function would keep the value that pages has when it is made.
            function is = isThere
                is = pages == 1;
            end
            sendEventToHTMLSource(map.Component, 'breakPage', '')
            % Audiom has to answer all the while.
            replaced = waitUntil(@asked, 60);
            function was = asked
                testCase.assertEqual(testCase.namesAt(map, 47.6495, -122.143), "Middle")
                was = pages > 1;
            end
            testCase.verifyTrue(replaced, 'an error of the page is not what makes MATLAB replace it')
            testCase.verifyTrue(map.moveTo(47.6496, -122.1429))
        end

        function theButtonsForATouchScreenCanBeLeftOut(testCase)
            testCase.verifyEqual(testCase.startOf(testCase.show(stations())), {"en", false})
            map = testCase.show([47.6491 47.6495], [-122.1436 -122.143], HideTouchControls=true, Name="Stations");
            testCase.verifyEqual(testCase.startOf(map), {"en", true})
            testCase.verifyEqual(map.Source.name, "Stations")
            fig = uifigure(Name='App');
            testCase.addTeardown(@delete, fig)
            view = audiom.View(fig, Locale="de", HideTouchControls=true);
            view.update(stations())
            testCase.verifyEqual(testCase.startOf(view), {"de", true})
        end

        function moveToSaysWhenItCannot(testCase)
            map = testCase.show(stations());
            testCase.verifyFalse(map.moveTo(10, 10))
        end

        function aViewInAGridOfAnApp(testCase)
            fig = uifigure(Name='App');
            testCase.addTeardown(@delete, fig)
            grid = uigridlayout(fig, [2 1]);
            uibutton(grid);
            view = audiom.View(grid, Locale="de");
            view.update(stations())
            testCase.verifyEqual(view.Component.Parent, grid)
            testCase.verifyEqual(view.Component.Layout.Row, 2)
        end

        function closingTheFigureEndsTheCalls(testCase)
            map = testCase.show(stations());
            reply = map.Runtime.resumeAudio(audiom.ResumeAudioRequest());
            delete(ancestor(map.Component, 'figure'))
            if isempty(reply.Error)
                testCase.verifyTrue(reply.Done)
            else
                testCase.verifyMatches(reply.Error.identifier, 'audiom:(sessionReset|activationRequired)')
            end
            testCase.verifyError(@() map.update(stations()), 'audiom:closed')
        end

        function badDataLeavesNoFigure(testCase)
            before = findall(groot, Type='figure');
            testCase.verifyError(@() audiom.show(table(1, VariableNames="Depth")), 'audiom:invalid')
            testCase.verifyEqual(findall(groot, Type='figure'), before)
        end
    end
    methods (Access = private)
        function map = show(testCase, varargin)
            map = audiom.show(varargin{:});
            testCase.addTeardown(@close)
            function close
                if isvalid(map.Component)
                    delete(ancestor(map.Component, 'figure'))
                end
            end
        end

        function isRestored = takeThePageAway(~, map)
            % With givePage, how the documentation of uihtml loads a page again.
            restore = map.Runtime.RestoreFcn;
            done = false;
            map.Runtime.RestoreFcn = @again;
            isRestored = @tell;
            map.Component.HTMLSource = '';
            drawnow
            function again
                restore()
                done = true;
            end
            function is = tell
                is = done;
            end
        end

        function told = startOf(testCase, map)
            % What the view starts Audiom with, as another page in the same place hears it.
            told = {};
            own = map.Component.HTMLEventReceivedFcn;
            map.Component.HTMLEventReceivedFcn = @receive;
            function receive(component, event)
                if strcmp(event.HTMLEventName, 'started')
                    data = event.HTMLEventData;
                    told = {string(data.locale), data.hideTouchControls};
                else
                    own(component, event)
                end
            end
            folder = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            page = fullfile(folder, 'matlab.html');
            copyfile(fileparts(map.Component.HTMLSource), folder)
            changeFile(testCase, page, '</head>', ['<script>{ const { setup } = window; window.setup = (component) => {' ...
                'component.addEventListener("audiom", ({ Data }) => { const frame = JSON.parse(Data.json);' ...
                'if (frame.kind === "start") component.sendEventToMATLAB("started", frame); });' ...
                'setup(component); }; }</script></head>'])
            map.Component.HTMLSource = page;
            testCase.assertTrue(waitUntil(@heard, 180), 'the other page was not started')
            function is = heard
                is = ~isempty(told);
            end
        end

        function givePage(~, map)
            map.Component.HTMLSource = fullfile( ...
                fileparts(fileparts(which('audiom.View'))), 'sdk', 'matlab.html');
        end

        function names = namesAt(~, map, latitude, longitude)
            answer = map.Runtime.describePoint(audiom.DescribePointRequest(position=[longitude latitude])).wait();
            names = strings(1, 0);
            for feature = answer.features
                % A wall around the data has no key.
                if ~isa(feature.key, 'audiom.Null')
                    names(end + 1) = feature.name; %#ok<AGROW>
                end
            end
        end

        function ask(~, map, op, id, revision)
            % What the page sends when the user presses V; KeyboardTest presses it.
            map.Runtime.receive(sprintf(['{"kind":"event","id":1000000,"event":"requestSelection","message":' ...
                '{"sessionId":"%s","hostViewGeneration":0,"sequence":1000000,"payload":{"op":"%s","keys":' ...
                '[{"mainDataSourceId":"data","backingLayerId":"data","recordId":"%s"}],"baseRevision":%d}}}'], ...
                map.Runtime.SessionId, op, id, revision))
        end
    end
end
