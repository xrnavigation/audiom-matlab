function page = probedPage(testCase)
% probedPage  A copy of matlab.html with probe.js in it, and the SDK files beside it.
%   uihtml reads only files beside the page and below it.
tests = fileparts(mfilename('fullpath'));
temporary = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
folder = fullfile(temporary.Folder, 'sdk');
copyfile(fullfile(fileparts(tests), 'toolbox', 'sdk'), folder)
page = fullfile(folder, 'matlab.html');
html = fileread(page);
probe = ['<script>' fileread(fullfile(tests, 'probe.js')) '</script></head>'];
withProbe = strrep(html, '</head>', probe);
testCase.assertNotEqual(withProbe, html)
writelines(withProbe, page)
end
