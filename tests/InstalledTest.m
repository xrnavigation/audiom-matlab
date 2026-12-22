classdef InstalledTest < matlab.unittest.TestCase
    % InstalledTest  audiom.show from the installed Audiom.mltbx. Needs a display.
    methods (Test)
        function showWorksFromTheInstalledToolbox(testCase)
            file = which('audiom.show');
            fprintf('audiom.show is %s\n', file)
            repository = fileparts(fileparts(mfilename('fullpath')));
            testCase.assertNotEmpty(file)
            testCase.assertFalse(startsWith(file, repository), 'this is not the installed one')

            map = audiom.show(stations(), NameVariable="Station");
            testCase.addTeardown(@() delete(ancestor(map.Component, 'figure')))
            answer = map.Runtime.describePoint( ...
                audiom.DescribePointRequest(position=flip(map.AvatarPosition))).wait();
            testCase.verifyEqual(answer.features(1).name, "Middle")
        end
    end
end
