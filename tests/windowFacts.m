function windowFacts(when)
% windowFacts  Prints which window has the focus. Only on Linux.
if isunix
    script = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'scripts', 'windows.sh');
    [~, output] = system(sprintf('LD_LIBRARY_PATH= timeout 20 bash "%s" 2>&1', script));
    fprintf('WINDOWS %s\n%s', when, output)
end
end
