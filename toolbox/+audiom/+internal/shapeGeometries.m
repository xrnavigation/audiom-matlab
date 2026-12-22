function [geometries, families, problems] = shapeGeometries(shapes)
% shapeGeometries  The contract's geometry of each shape of a geospatial table.
%   Needs Mapping Toolbox, which the shapes come from.
count = numel(shapes);
kinds = strings(count, 1);
for row = 1:count
    kinds(row) = shapes(row).Geometry;
end
geometries = repmat({audiom.Null()}, count, 1);
families = repmat("none", count, 1);
problems = strings(1, 0);
if count == 0
    return
end

% All the shapes of a table have one coordinate system.
projection = [];
if shapes(1).CoordinateSystemType == "planar"
    projection = shapes(1).ProjectedCRS;
    if isempty(projection)
        problems = "every row: the shapes are projected, and have no projected coordinate reference system";
        return
    end
    system = projection.GeographicCRS;
else
    system = shapes(1).GeographicCRS;
end
% Shapes with latitudes and longitudes and no coordinate system are taken as WGS 84.
if ~isempty(system) && ~isKnownDatum(system.Datum)
    problems = sprintf("every row: the datum is %s, not WGS 84 or NAD 83", system.Datum);
    return
end

first = cell(count, 1);
second = cell(count, 1);
for kind = unique(kinds).'
    % geotable2table fails on an array of points and lines, or of any two kinds.
    same = find(kinds == kind);
    coordinates = geotable2table(table(reshape(shapes(same), [], 1), VariableNames="Shape"), ["First" "Second"]);
    if iscell(coordinates.First)
        first(same) = coordinates.First;
        second(same) = coordinates.Second;
    else
        first(same) = num2cell(coordinates.First);
        second(same) = num2cell(coordinates.Second);
    end
end
if ~isempty(projection)
    for row = 1:count
        [first{row}, second{row}] = projinv(projection, first{row}, second{row});
    end
end
[geometries, families, problems] = audiom.internal.geometries(kinds, first, second);
end

function known = isKnownDatum(datum)
% By the names of EPSG, of its ensemble and of Esri.
plain = regexprep(lower(char(datum)), '[^a-z0-9]', '');
known = ismember(plain, {'worldgeodeticsystem1984', 'worldgeodeticsystem1984ensemble', ...
    'wgs1984', 'dwgs1984', 'wgs84', 'northamericandatum1983', 'northamerican1983', ...
    'dnorthamerican1983', 'nad83'});
end
