classdef PageLoadsTest < ViewTest
    % PageLoadsTest  The tests of ViewTest, with a page that tells who loads it.
    %   Reads PAGE lines from the log: MATLAB can put another page in the place of the one
    %   of a uihtml. It must have no reason to, unless the test gives it one.
    methods (TestClassSetup)
        function useACopyOfTheToolbox(testCase)
            tests = fileparts(mfilename('fullpath'));
            folder = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            copyfile(fullfile(fileparts(tests), 'toolbox'), folder)
            changeFile(testCase, fullfile(folder, 'sdk', 'matlab.html'), '<head>', ...
                ['<head><script>' fileread(fullfile(tests, 'loads.js')) '</script>'])
            changeFile(testCase, fullfile(folder, '+audiom', 'View.m'), 'channel.receive(event, runtime)', ...
                'pageEvent(event, @() channel.receive(event, runtime))')
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(folder));
            testCase.assertSubstring(fileread(which('audiom.View')), 'pageEvent')
        end
    end
    methods (TestMethodSetup)
        function startCounting(~)
            pageEvent("start");
        end
    end
    methods (TestMethodTeardown)
        function thePageLoadedOnce(testCase)
            if ~testCase.ReplacesPage
                testCase.verifyLessThanOrEqual(pageEvent(), 1, 'MATLAB replaced the page by itself')
            else
                testCase.verifyGreaterThan(pageEvent(), 1, 'the page was not replaced')
            end
        end
    end
    methods (Test)
        function matlabReplacesAPageWithAnError(testCase)
            testCase.ReplacesPage = true;
            map = audiom.show(stations(), NameVariable="Station");
            testCase.addTeardown(@() delete(ancestor(map.Component, 'figure')))
            sendEventToHTMLSource(map.Component, 'breakPage', '')
            % Audiom has to answer all the while.
            replaced = waitUntil(@asked, 60);
            function was = asked
                answer = map.Runtime.describePoint( ...
                    audiom.DescribePointRequest(position=[-122.143 47.6495])).wait(180);
                testCase.assertEqual(answer.features(1).name, "Middle")
                was = pageEvent() > 1;
            end
            testCase.verifyTrue(replaced, 'an error of the page is not what makes MATLAB replace it')
            testCase.verifyTrue(map.moveTo(47.6496, -122.1429))
        end
    end
end
