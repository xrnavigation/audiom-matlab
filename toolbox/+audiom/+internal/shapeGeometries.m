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

coordinates = geotable2table(table(shapes(:), VariableNames="Shape"), ["First" "Second"]);
first = coordinates.First;
second = coordinates.Second;
if ~iscell(first)
    first = num2cell(first);
    second = num2cell(second);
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
