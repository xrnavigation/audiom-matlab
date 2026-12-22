function changeFile(testCase, file, from, to)
% changeFile  Replaces text that must be in a copy of a file.
before = fileread(file);
testCase.assertNumElements(strfind(before, from), 1, sprintf('%s in %s', from, file))
handle = fopen(file, 'w', 'n', 'UTF-8');
fwrite(handle, strrep(before, from, to), 'char');
fclose(handle);
end
