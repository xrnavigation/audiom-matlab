classdef Reader
    % Reader  Reads JSON, and checks it against what the contract says is there.
    %   An object is a containers.Map, a list a cell row, text a string, and null
    %   audiom.Null, so that every name survives and null is not an empty list.
    %   jsondecode renames keys such as addr:street and reads null as [].
    methods (Static)
        function value = parse(text)
            text = char(text);
            [tokens, between] = regexp(text, ...
                ['"[^"\\]*(?:\\.[^"\\]*)*"' ...
                '|-?(?:0|[1-9]\d*)(?:\.\d+)?(?:[eE][+-]?\d+)?' ...
                '|true|false|null|[{}\[\]:,]'], 'match', 'split');
            gaps = [between{:}];
            if ~all(ismember(gaps, sprintf(' \t\r\n')))
                error('audiom:invalid', 'Not JSON: %s', shorten(text))
            end
            % No value starts with a space, so the text ends where a value must not.
            tokens = [tokens, {' ', ' ', ' '}];
            [value, next] = readValue(tokens, 1);
            if next ~= numel(tokens) - 2
                error('audiom:invalid', 'Not one JSON value: %s', shorten(text))
            end
        end

        function data = object(value, where)
            if ~isa(value, 'containers.Map')
                error('audiom:invalid', '%s is not a JSON object', where)
            end
            data = value;
        end

        function value = get(data, key, where)
            if ~isKey(data, key)
                error('audiom:invalid', '%s has no %s', where, key)
            end
            value = data(key);
        end

        function value = optional(data, key, read, readsNull)
            % A null where null is no value counts as absent.
            if ~isKey(data, key) || (~readsNull && isa(data(key), 'audiom.Null'))
                value = audiom.Absent();
            else
                value = read(data(key));
            end
        end

        function value = nullable(value, read)
            if ~isa(value, 'audiom.Null')
                value = read(value);
            end
        end

        function value = text(value, where)
            if ~isstring(value)
                error('audiom:invalid', '%s is not text', where)
            end
        end

        function value = number(value, where)
            if ~isa(value, 'double')
                error('audiom:invalid', '%s is not a number', where)
            end
        end

        function value = integer(value, where)
            if ~isa(value, 'double') || value < 0 || value > flintmax - 1 || value ~= fix(value)
                error('audiom:invalid', '%s is not a whole number from 0 to 2^53 - 1', where)
            end
        end

        function value = boolean(value, where)
            if ~islogical(value)
                error('audiom:invalid', '%s is not true or false', where)
            end
        end

        function value = choice(value, choices, where)
            if ~isstring(value) || ~any(value == choices)
                error('audiom:invalid', '%s is not one of %s', where, strjoin(choices, ', '))
            end
        end

        function row = tuple(value, width, where)
            if ~iscell(value) || numel(value) ~= width || ~all(cellfun('isclass', value, 'double'))
                error('audiom:invalid', '%s is not a list of %d numbers', where, width)
            end
            row = [value{:}];
        end

        function rows = tuples(value, width, where)
            rows = zeros(numel(audiom.internal.Reader.items(value, where)), width);
            for i = 1:size(rows, 1)
                rows(i, :) = audiom.internal.Reader.tuple(value{i}, width, where);
            end
        end

        function row = texts(value, where)
            row = strings(1, numel(audiom.internal.Reader.items(value, where)));
            for i = 1:numel(row)
                row(i) = audiom.internal.Reader.text(value{i}, where);
            end
        end

        function row = list(value, read, where)
            row = audiom.internal.Reader.items(value, where);
            for i = 1:numel(row)
                row{i} = read(row{i});
            end
        end

        function row = objects(value, read, none, where)
            % A list of objects of one class is an array of it.
            row = audiom.internal.Reader.list(value, read, where);
            if isempty(row)
                row = none;
            else
                row = [row{:}];
            end
        end

        function value = items(value, where)
            if ~iscell(value)
                error('audiom:invalid', '%s is not a list', where)
            end
        end
    end
end

function [value, at] = readValue(tokens, at)
token = tokens{at};
at = at + 1;
switch token(1)
    case '{'
        value = containers.Map('KeyType', 'char', 'ValueType', 'any');
        if strcmp(tokens{at}, '}')
            at = at + 1;
            return
        end
        while true
            name = tokens{at};
            if name(1) ~= '"' || ~strcmp(tokens{at + 1}, ':')
                error('audiom:invalid', 'Not JSON: a name and a colon must stand before %s', shorten(name))
            end
            [item, at] = readValue(tokens, at + 2);
            value(unquote(name)) = item;
            [ended, at] = readEnd(tokens, at, '}');
            if ended
                return
            end
        end
    case '['
        value = cell(1, 0);
        if strcmp(tokens{at}, ']')
            at = at + 1;
            return
        end
        while true
            [item, at] = readValue(tokens, at);
            value{end + 1} = item; %#ok<AGROW>
            [ended, at] = readEnd(tokens, at, ']');
            if ended
                return
            end
        end
    case '"'
        value = string(unquote(token));
    case 't'
        value = true;
    case 'f'
        value = false;
    case 'n'
        value = audiom.Null();
    case {'-', '0', '1', '2', '3', '4', '5', '6', '7', '8', '9'}
        value = str2double(token);
    otherwise
        error('audiom:invalid', 'Not JSON: a value is missing')
end
end

function [ended, at] = readEnd(tokens, at, last)
ended = strcmp(tokens{at}, last);
if ~ended && ~strcmp(tokens{at}, ',')
    error('audiom:invalid', 'Not JSON: a comma or %s is missing', last)
end
at = at + 1;
end

function text = unquote(token)
text = token(2:end - 1);
if ~any(text == '\')
    return
end
[escapes, parts] = regexp(text, '\\(?:u[0-9a-fA-F]{4}|["\\/bfnrt])', 'match', 'split');
if any([parts{:}] == '\')
    error('audiom:invalid', 'Not JSON: an unknown escape in %s', shorten(token))
end
for i = 1:numel(escapes)
    letter = escapes{i}(2);
    switch letter
        case 'u'
            % A character outside the first 65536 is two escapes, and two chars.
            escapes{i} = char(hex2dec(escapes{i}(3:6)));
        case 'b'
            escapes{i} = char(8);
        case 'f'
            escapes{i} = char(12);
        case 'n'
            escapes{i} = newline;
        case 'r'
            escapes{i} = char(13);
        case 't'
            escapes{i} = char(9);
        otherwise
            escapes{i} = letter;
    end
end
pieces = [parts; [escapes, {''}]];
text = [pieces{:}];
end

function text = shorten(text)
if numel(text) > 100
    text = [text(1:100) '...'];
end
end

% Generated by audiom-codegen from contract 1.5. Do not edit.
