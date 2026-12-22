classdef Writer
    % Writer  Writes JSON by the contract's types, and refuses what does not fit them.
    %   A list is always a list, unlike with jsonencode, which writes a list of one
    %   number as a number.
    methods (Static)
        function json = object(entries)
            % Absent properties are empty entries.
            entries = entries(~cellfun('isempty', entries));
            json = ['{' strjoin(entries, ',') '}'];
        end

        function entry = optional(name, value, write)
            if isa(value, 'audiom.Absent')
                entry = '';
            else
                entry = ['"' name '":' write(value)];
            end
        end

        function json = nullable(value, write)
            if isa(value, 'audiom.Null')
                json = 'null';
            else
                json = write(value);
            end
        end

        function json = nested(value, className, where)
            if ~isa(value, className) || ~isscalar(value)
                error('audiom:invalid', '%s must be one %s', where, className)
            end
            json = value.toJson();
        end

        function json = text(value, where)
            isText = (isstring(value) && isscalar(value) && ~ismissing(value)) || ...
                (ischar(value) && (isrow(value) || isempty(value)));
            if ~isText
                error('audiom:invalid', '%s must be text', where)
            end
            json = quote(char(value));
        end

        function json = number(value, where)
            if ~isnumeric(value) || ~isscalar(value) || ~isreal(value) || ~isfinite(value)
                error('audiom:invalid', '%s must be one finite number', where)
            end
            if isinteger(value)
                json = sprintf('%d', value);
            else
                texts = digits(double(value));
                json = texts{1};
            end
        end

        function json = integer(value, where)
            if ~isnumeric(value) || ~isscalar(value) || ~isreal(value) || ...
                    ~(value >= 0 && value <= flintmax - 1 && value == fix(value))
                error('audiom:invalid', '%s must be a whole number from 0 to 2^53 - 1', where)
            end
            json = sprintf('%.0f', double(value));
        end

        function json = boolean(value, where)
            if ~islogical(value) || ~isscalar(value)
                error('audiom:invalid', '%s must be true or false', where)
            end
            if value
                json = 'true';
            else
                json = 'false';
            end
        end

        function json = choice(value, choices, where)
            json = audiom.internal.Writer.text(value, where);
            if ~any(string(value) == choices)
                error('audiom:invalid', '%s must be one of %s, not %s', where, strjoin(choices, ', '), json)
            end
        end

        function json = tuple(value, width, where)
            if ~isnumeric(value) || ~isequal(size(value), [1 width])
                error('audiom:invalid', '%s must be a row of %d numbers', where, width)
            end
            json = audiom.internal.Writer.tuples(value, width, where);
            json = json(2:end - 1);
        end

        function json = tuples(value, width, where)
            if isnumeric(value) && isempty(value)
                json = '[]';
                return
            end
            if ~isnumeric(value) || ~isreal(value) || ~ismatrix(value) || ...
                    size(value, 2) ~= width || ~all(isfinite(value), 'all')
                error('audiom:invalid', '%s must be a matrix of finite numbers with %d columns', where, width)
            end
            texts = reshape(string(digits(double(value))), [], width);
            rows = "[" + join(texts, ",", 2) + "]";
            json = char("[" + join(rows, ",", 1) + "]");
        end

        function json = list(value, write, where)
            if isnumeric(value) && isempty(value)
                value = {};
            end
            if ischar(value) || ~(isvector(value) || isempty(value))
                error('audiom:invalid', '%s must be a cell row or an array', where)
            end
            items = cell(1, numel(value));
            for i = 1:numel(value)
                if iscell(value)
                    items{i} = write(value{i});
                else
                    items{i} = write(value(i));
                end
            end
            json = ['[' strjoin(items, ',') ']'];
        end

        function json = map(value, where)
            if ~isa(value, 'containers.Map') || ~strcmp(value.KeyType, 'char')
                error('audiom:invalid', '%s must be a containers.Map with text keys', where)
            end
            names = sort(keys(value));
            entries = cell(size(names));
            for i = 1:numel(names)
                item = audiom.internal.Writer.json(value(names{i}), [where '.' names{i}]);
                entries{i} = [quote(names{i}) ':' item];
            end
            json = ['{' strjoin(entries, ',') '}'];
        end

        function out = json(value, where)
            % json  Writes a value where the contract takes any JSON.
            if isa(value, 'audiom.JsonText')
                out = value.text;
            elseif isa(value, 'audiom.Null')
                out = 'null';
            elseif isa(value, 'containers.Map')
                out = audiom.internal.Writer.map(value, where);
            elseif iscell(value)
                out = audiom.internal.Writer.list(value, @(item) audiom.internal.Writer.json(item, where), where);
            elseif islogical(value)
                out = audiom.internal.Writer.boolean(value, where);
            elseif isnumeric(value)
                out = audiom.internal.Writer.number(value, where);
            elseif isstring(value) || ischar(value)
                out = audiom.internal.Writer.text(value, where);
            else
                error('audiom:invalid', ...
                    '%s must be a containers.Map, a cell row, text, a number, true or false, audiom.Null or audiom.JsonText, not %s', ...
                    where, class(value))
            end
        end
    end
end

function json = quote(text)
text = strrep(strrep(text, '\', '\\'), '"', '\"');
if any(text < ' ')
    for control = unique(text(text < ' '))
        text = strrep(text, control, sprintf('\\u%04x', double(control)));
    end
end
json = ['"' text '"'];
end

function texts = digits(values)
% The text of each number that reads back as the same number, short where it can be.
values = values(:);
texts = compose('%.15g', values);
long = str2double(texts) ~= values;
if any(long)
    texts(long) = compose('%.17g', values(long));
end
end

% Generated by audiom-codegen from contract 1.5. Do not edit.
