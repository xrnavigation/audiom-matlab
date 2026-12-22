function result = source(data, varargin)
% source  Makes an Audiom source from map data, with one record for each row.
%   source = audiom.source(T) reads a geospatial table, or a table with a latitude and
%   a longitude variable.
%   source = audiom.source(S) reads a struct array with the fields Lat and Lon, or X
%   and Y. It needs Mapping Toolbox.
%   source = audiom.source(latitudes, longitudes) reads two arrays, in degrees.
%
%   Longitudes run from -180 to 180. A row whose longitudes are all above 180, up to
%   360, is read as west of Greenwich: 230 is -130.
%
%   Named arguments, all optional:
%     IdVariable: the variable that identifies each record. Without it, the row number does.
%     NameVariable: the variable that names each record.
%     Name: the name of the source. The default is "MATLAB data".
%     LatitudeVariable, LongitudeVariable: the variables with the position of each row
%       of a table without shapes. Without them, the names Latitude, Lat, Longitude,
%       Lon, Long and Lng are found, in upper or lower case.
%     CoordinateReferenceSystem: the projcrs or geocrs of a struct array.
%     GeometryType: "point", "line" or "polygon", for a struct array that has no field
%       Geometry. The default is "point".
%
%   Every other variable becomes an attribute: dates as ISO 8601 text, missing values
%   as null. Projected shapes are converted to latitude and longitude; their datum must
%   be WGS 84 or NAD 83. If any shape cannot be converted, the source is "unsupported":
%   Audiom lists it as not in the audio map, and a warning names the row and the reason.
%
%   audiom.show and the update method of audiom.View take the same arguments.
[data, options] = audiom.internal.sourceArguments(data, varargin{:});
if isfield(options, 'Rules')
    error('audiom:invalid', 'Rules is an argument of audiom.show and of update, not of audiom.source')
end
if isstruct(data)
    [data, left] = fromStruct(data, options);
elseif istabular(data)
    left = strings(1, 0);
else
    error('audiom:invalid', ['audiom.source takes a table, a struct array, or an array of ' ...
        'latitudes and one of longitudes, not a %s'], class(data))
end
if istimetable(data)
    data = timetable2table(data);
end

names = string(data.Properties.VariableNames);
if any(names == "Shape") && isobject(data.Shape) && any(string(properties(data.Shape)) == "CoordinateSystemType")
    [geometries, families, problems] = audiom.internal.shapeGeometries(data.Shape);
    left(end + 1) = "Shape";
else
    latitude = coordinate(data, options, 'LatitudeVariable', ["latitude" "lat"]);
    longitude = coordinate(data, options, 'LongitudeVariable', ["longitude" "lon" "long" "lng"]);
    [geometries, families, problems] = audiom.internal.geometries( ...
        repmat("point", height(data), 1), num2cell(data.(latitude)), num2cell(data.(longitude)));
    left = [left latitude longitude];
end

ids = identities(data, options);
result = audiom.HostSource( ...
    id="data", name="MATLAB data", geometryFamily=familyOf(families), mapType="standard", ...
    rulesRef=audiom.Null(), disposition="bound", recordCount=height(data), ...
    status=audiom.HostSourceStatusComplete(), ...
    records=records(ids, attributes(data, names(~ismember(names, left)), options), geometries));
if isfield(options, 'Name')
    result.name = options.Name;
end
if isfield(options, 'NameVariable')
    result.displayField = options.NameVariable;
end
if ~isempty(problems)
    result.disposition = "unsupported";
    more = "";
    if numel(problems) > 5
        more = sprintf("; and %d more", numel(problems) - 5);
        problems = problems(1:5);
    end
    warning('audiom:unsupported', '"%s" is not in the audio map: %s%s', ...
        result.name, strjoin(problems, '; '), more)
end
end

function [data, left] = fromStruct(data, options)
% Returns the geospatial table, and the names of what is geometry in it.
if isempty(which('struct2geotable'))
    error('audiom:needsMappingToolbox', ['A struct array needs Mapping Toolbox. Without it, give a table ' ...
        'with a latitude and a longitude variable: struct2table makes one'])
end
fields = string(fieldnames(data)).';
geographic = ["latitude" "lat" "longitude" "lon" "long"];
if any(ismember(lower(fields), geographic))
    coordinates = geographic;
else
    coordinates = ["x" "y"];
end
left = fields(ismember(lower(fields), coordinates) | ismember(fields, ["Geometry" "BoundingBox"]));
named = struct();
for name = ["CoordinateReferenceSystem" "GeometryType"]
    if isfield(options, name)
        named.(name) = options.(name);
    end
end
named = namedargs2cell(named);
data = struct2geotable(data(:), named{:});
end

function name = coordinate(data, options, option, usual)
names = string(data.Properties.VariableNames);
if isfield(options, option)
    name = options.(option);
    requireVariable(data, name, option)
else
    name = names(ismember(lower(names), usual));
    if numel(name) ~= 1
        error('audiom:invalid', ['The table has %d variables named %s, in any case, and no geospatial ' ...
            'shapes. Name the variable with %s'], numel(name), strjoin(usual, ' or '), option)
    end
end
values = data.(name);
if ~isnumeric(values) || ~iscolumn(values)
    error('audiom:invalid', 'The variable %s must be a column of numbers, in degrees', name)
end
end

function requireVariable(data, name, option)
names = string(data.Properties.VariableNames);
if ~any(names == name)
    error('audiom:invalid', 'The data has no variable %s, which %s names. It has %s', ...
        name, option, strjoin(names, ', '))
end
end

function ids = identities(data, options)
if ~isfield(options, 'IdVariable')
    ids = string((1:height(data)).');
    return
end
requireVariable(data, options.IdVariable, 'IdVariable')
values = audiom.internal.jsonRows(data.(options.IdVariable));
ids = strings(height(data), 1);
for row = 1:numel(values)
    value = values{row};
    if isnumeric(value)
        % string would round to five digits.
        ids(row) = compose("%.15g", double(value));
    elseif isstring(value) && isscalar(value)
        ids(row) = value;
    else
        error('audiom:invalid', 'Row %d has no value in %s, which IdVariable names', row, options.IdVariable)
    end
end
[~, first] = unique(ids, 'stable');
again = setdiff(1:numel(ids), first);
if ~isempty(again)
    error('audiom:invalid', 'Two rows have "%s" in %s, which must identify each row', ...
        ids(again(1)), options.IdVariable)
end
end

function maps = attributes(data, names, options)
maps = cell(height(data), 1);
for row = 1:numel(maps)
    maps{row} = containers.Map('KeyType', 'char', 'ValueType', 'any');
end
columns = containers.Map('KeyType', 'char', 'ValueType', 'any');
for name = names
    try
        columns(char(name)) = audiom.internal.jsonRows(data.(name));
    catch problem
        if ~strcmp(problem.identifier, 'audiom:notJson')
            rethrow(problem)
        end
        warning('audiom:attribute', 'Audiom does not get the variable %s: %s', name, problem.message)
    end
end
if isfield(options, 'NameVariable')
    requireVariable(data, options.NameVariable, 'NameVariable')
    if ~isKey(columns, char(options.NameVariable))
        error('audiom:invalid', 'The variable %s, which NameVariable names, holds no names', options.NameVariable)
    end
    % Audiom speaks the attribute called name.
    columns('name') = columns(char(options.NameVariable));
end
for key = keys(columns)
    column = columns(key{1});
    for row = 1:numel(maps)
        map = maps{row};
        map(key{1}) = column{row}; %#ok<NASGU> a handle
    end
end
end

function list = records(ids, attributes, geometries)
list = cell(1, numel(ids));
for row = 1:numel(ids)
    list{row} = audiom.HostRecord( ...
        key=audiom.HostKey(mainDataSourceId="data", backingLayerId="data", recordId=ids(row)), ...
        attributes=attributes{row}, geometry=geometries{row});
end
end

function family = familyOf(families)
families = unique(families(families ~= "none"));
if isempty(families)
    family = "none";
elseif isscalar(families)
    family = families;
else
    family = "mixed";
end
end
