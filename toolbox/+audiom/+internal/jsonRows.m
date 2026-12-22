function rows = jsonRows(values)
% jsonRows  The value of a table variable in each row, as the contract's JSON.
%   Dates are ISO 8601 text, and a missing value is audiom.Null.
if istabular(values)
    error('audiom:notJson', 'it is a %s itself', class(values))
end
rows = cell(size(values, 1), 1);
for row = 1:numel(rows)
    rows{row} = one(values(row, :));
end
end

function json = one(value)
if ischar(value)
    if isempty(value)
        % The missing value of a cell array of text.
        json = audiom.Null();
    else
        json = string(value);
    end
elseif isempty(value)
    json = audiom.Null();
elseif ~isscalar(value)
    json = cell(1, numel(value));
    for i = 1:numel(value)
        json{i} = one(value(i));
    end
elseif iscell(value)
    json = one(value{1});
elseif islogical(value)
    json = value;
elseif isnumeric(value) && isreal(value)
    json = value;
    if ~isfinite(value)
        json = audiom.Null();
    end
elseif isstring(value) || iscategorical(value) || isdatetime(value) || isduration(value) || iscalendarduration(value)
    if ismissing(value)
        json = audiom.Null();
    elseif isdatetime(value)
        json = isoText(value);
    else
        json = string(value);
    end
else
    error('audiom:notJson', 'a %s is not text, a number, a date, or true or false', class(value))
end
end

function text = isoText(date)
format = "uuuu-MM-dd'T'HH:mm:ss";
if mod(second(date), 1) ~= 0
    format = format + ".SSS";
end
if ~isempty(date.TimeZone)
    format = format + "XXX";
end
text = string(date, format);
end
