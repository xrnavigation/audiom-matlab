function text = readmeText()
% readmeText  README.md, with a newline character at the end of each line.
text = fileread(fullfile(fileparts(fileparts(mfilename('fullpath'))), 'README.md'));
text = strrep(text, sprintf('\r\n'), newline);
end
