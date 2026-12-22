function [list, families, problems] = geometries(kinds, latitudes, longitudes)
% geometries  The contract's geometry of each row, from its latitudes and longitudes.
%   kinds says "point", "line" or "polygon" for each row; latitudes and longitudes are
%   cells of vectors, with NaN between the parts of a shape. A row with no position has
%   the geometry audiom.Null and the family "none".
count = numel(kinds);
list = repmat({audiom.Null()}, count, 1);
families = repmat("none", count, 1);
problems = strings(1, 0);
for row = 1:count
    try
        geometry = convert(kinds(row), double(latitudes{row}(:)), double(longitudes{row}(:)));
    catch problem
        if ~strcmp(problem.identifier, 'audiom:unconvertible')
            rethrow(problem)
        end
        problems(end + 1) = sprintf("row %d: %s", row, problem.message); %#ok<AGROW>
        continue
    end
    list{row} = geometry;
    if ~isa(geometry, 'audiom.Null')
        families(row) = kinds(row);
    end
end
end

function geometry = convert(kind, latitude, longitude)
gap = isnan(latitude) | isnan(longitude);
if all(gap)
    geometry = audiom.Null();
    return
end
% Some data counts longitude from 0 to 360.
if all(longitude(~gap) > 180) && all(longitude(~gap) <= 360)
    longitude = longitude - 360;
end
wrong = find(~gap & ~(abs(latitude) <= 90 & abs(longitude) <= 180), 1);
if ~isempty(wrong)
    error('audiom:unconvertible', 'latitude %g, longitude %g is not a place', ...
        latitude(wrong), longitude(wrong))
end
points = [longitude latitude];
change = diff(double([true; gap; true]));
starts = find(change == -1);
ends = find(change == 1) - 1;
parts = cell(1, numel(starts));
for i = 1:numel(starts)
    parts{i} = points(starts(i):ends(i), :);
end

switch kind
    case "point"
        points = vertcat(parts{:});
        if size(points, 1) == 1
            geometry = audiom.GeometryPoint(coordinates=points);
        else
            geometry = audiom.GeometryMultiPoint(coordinates=points);
        end
    case "line"
        if any(cellfun('size', parts, 1) < 2)
            error('audiom:unconvertible', 'a line has only one point')
        end
        if isscalar(parts)
            geometry = audiom.GeometryLineString(coordinates=parts{1});
        else
            geometry = audiom.GeometryMultiLineString(coordinates=parts);
        end
    case "polygon"
        polygons = polygonsOf(parts);
        if isscalar(polygons)
            geometry = audiom.GeometryPolygon(coordinates=polygons{1});
        else
            geometry = audiom.GeometryMultiPolygon(coordinates=polygons);
        end
end
end

function polygons = polygonsOf(rings)
% Puts each hole in its polygon. MATLAB draws outer boundaries clockwise and holes
% counterclockwise; GeoJSON, whose geometry the contract has, does the opposite.
areas = zeros(1, numel(rings));
for i = 1:numel(rings)
    if ~isequal(rings{i}(1, :), rings{i}(end, :))
        rings{i}(end + 1, :) = rings{i}(1, :);
    end
    if size(rings{i}, 1) < 4
        error('audiom:unconvertible', 'a polygon has a boundary of fewer than three points')
    end
    areas(i) = signedArea(rings{i});
end
outer = find(areas <= 0);
polygons = cell(1, 0);
place = zeros(1, numel(rings));
for i = outer
    polygons{end + 1} = {flipud(rings{i})}; %#ok<AGROW>
    place(i) = numel(polygons);
end
for i = find(areas > 0)
    % The smallest boundary around it, for a hole in an island in a lake.
    around = outer(arrayfun(@(each) isInside(rings{i}, rings{each}), outer));
    if isempty(around)
        % Nothing to be a hole in: a boundary drawn the other way.
        polygons{end + 1} = rings(i); %#ok<AGROW>
    else
        [~, smallest] = min(abs(areas(around)));
        polygon = place(around(smallest));
        polygons{polygon}{end + 1} = flipud(rings{i});
    end
end
end

function area = signedArea(ring)
% Positive for a counterclockwise ring.
x = ring(:, 1) - ring(1, 1);
y = ring(:, 2) - ring(1, 2);
area = sum(x(1:end - 1) .* y(2:end) - x(2:end) .* y(1:end - 1)) / 2;
end

function inside = isInside(ring, around)
inside = all(inpolygon(ring(:, 1), ring(:, 2), around(:, 1), around(:, 2)));
end
