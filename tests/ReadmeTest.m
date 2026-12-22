classdef ReadmeTest < matlab.unittest.TestCase
    % ReadmeTest  Runs the MATLAB code of README.md, section by section. Needs a display.
    properties (TestParameter)
        example = readmeExamples()
    end
    methods (Test)
        function theExampleRuns(testCase, example)
            folder = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            testCase.applyFixture(matlab.unittest.fixtures.CurrentFolderFixture(folder));
            % The files that the examples read.
            rules = regexp(readmeText(), '```json\n(.*?)```', 'tokens', 'once');
            writelines(rules{1}, 'rules.json')
            writelines(['{"type":"FeatureCollection","features":[' ...
                '{"type":"Feature","properties":{"Station":"South"},"geometry":' ...
                '{"type":"Point","coordinates":[-122.1436,47.6491]}},' ...
                '{"type":"Feature","properties":{"Station":"North"},"geometry":' ...
                '{"type":"Point","coordinates":[-122.1424,47.6499]}}]}'], 'stations.geojson')

            testCase.addTeardown(@() delete(findall(groot, Type='figure')))
            fprintf('README\n%s\n', example)
            testCase.verifyWarningFree(@() evaluate(example))
            testCase.verifyNotEmpty(findall(groot, Type='figure'), 'the example opened no figure')
        end
    end
end

function evaluate(code)
eval(code)
end
