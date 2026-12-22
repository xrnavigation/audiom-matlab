function [data, options] = sourceArguments(data, varargin)
% sourceArguments  Reads the arguments that audiom.source, audiom.show and update share.
%   Two arrays come back as a table. options has only the fields that were given.
if isnumeric(data)
    if isempty(varargin) || ~isnumeric(varargin{1}) || numel(data) ~= numel(varargin{1})
        error('audiom:invalid', 'Give as many longitudes as latitudes, in two arrays')
    end
    data = table(data(:), varargin{1}(:), VariableNames=["Latitude" "Longitude"]);
    varargin(1) = [];
end
options = named(varargin{:});
end

function options = named(options)
arguments
    options.IdVariable (1,1) string
    options.NameVariable (1,1) string
    options.Name (1,1) string
    options.LatitudeVariable (1,1) string
    options.LongitudeVariable (1,1) string
    options.CoordinateReferenceSystem (1,1)
    options.GeometryType (1,1) string {mustBeMember(options.GeometryType, ["point" "line" "polygon"])}
    options.Rules (1,1) string {mustBeFile}
end
end
