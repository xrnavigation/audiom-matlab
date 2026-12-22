classdef PageLoadsTest < ViewTest
    % PageLoadsTest  The tests of ViewTest, with a page that tells who loads it.
    %   Reads PAGE lines from the log: MATLAB can load the page of a uihtml again.
    methods (TestClassSetup)
        function useACopyOfTheToolbox(testCase)
            tests = fileparts(mfilename('fullpath'));
            folder = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            copyfile(fullfile(fileparts(tests), 'toolbox'), folder)
            testCase.change(fullfile(folder, 'sdk', 'matlab.html'), '<head>', ...
                ['<head><script>' fileread(fullfile(tests, 'loads.js')) '</script>'])
            testCase.change(fullfile(folder, '+audiom', 'View.m'), 'obj.receive(event.HTMLEventData)', ...
                'pageEvent(event, @(text) obj.receive(text))')
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(folder));
            testCase.assertSubstring(fileread(which('audiom.View')), 'pageEvent')
        end
    end
    methods (Access = private)
        function change(testCase, file, from, to)
            before = fileread(file);
            after = strrep(before, from, to);
            testCase.assertNotEqual(after, before)
            handle = fopen(file, 'w', 'n', 'UTF-8');
            fwrite(handle, after, 'char');
            fclose(handle);
        end
    end
end
