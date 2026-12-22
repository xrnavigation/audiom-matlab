function examples = readmeExamples()
% readmeExamples  The MATLAB code of README.md: a struct with a field for each section
%   that has some, all its code together. Leaves out what needs Mapping Toolbox where
%   there is none.
examples = struct();
for section = regexp([newline readmeText()], '\n#+ ', 'split')
    lines = splitlines(section{1});
    heading = lines{1};
    code = regexp(section{1}, '```matlab\n(.*?)```', 'tokens');
    if isempty(code) || (contains(heading, 'Mapping Toolbox') && isempty(which('readgeotable')))
        continue
    end
    code = [code{:}];
    examples.(matlab.lang.makeValidName(heading)) = strjoin(code, newline);
end
end
