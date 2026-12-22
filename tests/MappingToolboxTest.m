classdef MappingToolboxTest < matlab.unittest.TestCase
    % MappingToolboxTest  audiom.source on geospatial tables and struct arrays. Needs no window.
    methods (Test)
        function points(testCase)
            shapes = geopointshape([48.9; -33.9], [2.4; 151.2]);
            shapes.GeographicCRS = geocrs(4326);
            source = audiom.source(table(shapes, ["Paris"; "Sydney"], VariableNames=["Shape" "City"]), ...
                NameVariable="City");
            testCase.verifyEqual(source.disposition, "bound")
            testCase.verifyEqual(source.geometryFamily, "point")
            testCase.verifyEqual(source.records{2}.geometry, audiom.GeometryPoint(coordinates=[151.2 -33.9]))
            testCase.verifyEqual(sort(keys(source.records{2}.attributes)), {'City', 'name'})
        end

        function linesWithParts(testCase)
            shapes = geolineshape({[1 2 3], [1 2 NaN 5 6]}, {[10 20 30], [10 20 NaN 50 60]}).';
            source = audiom.source(table(shapes, VariableNames="Shape"));
            testCase.verifyEqual(source.geometryFamily, "line")
            testCase.verifyEqual(source.records{1}.geometry, ...
                audiom.GeometryLineString(coordinates=[10 1; 20 2; 30 3]))
            testCase.verifyEqual(source.records{2}.geometry, ...
                audiom.GeometryMultiLineString(coordinates={[10 1; 20 2], [50 5; 60 6]}))
        end

        function polygonsWithHolesAndParts(testCase)
            % Outer boundaries clockwise and holes counterclockwise, as MATLAB has them.
            [outerLat, outerLon] = box(0, 0, 10, true);
            [holeLat, holeLon] = box(2, 2, 3, false);
            [islandLat, islandLon] = box(3, 3, 1, true);
            [farLat, farLon] = box(20, 20, 5, true);
            [farHoleLat, farHoleLon] = box(21, 21, 1, false);
            shapes = geopolyshape( ...
                {[outerLat NaN holeLat], [outerLat NaN farLat NaN holeLat NaN farHoleLat NaN islandLat]}, ...
                {[outerLon NaN holeLon], [outerLon NaN farLon NaN holeLon NaN farHoleLon NaN islandLon]}).';
            source = audiom.source(table(shapes, VariableNames="Shape"));
            testCase.verifyEqual(source.geometryFamily, "polygon")

            rings = source.records{1}.geometry.coordinates;
            testCase.verifyClass(source.records{1}.geometry, 'audiom.GeometryPolygon')
            testCase.verifyNumElements(rings, 2)
            testCase.verifyEqual(sortrows(rings{1}(1:4, :)), [0 0; 0 10; 10 0; 10 10])
            testCase.verifyEqual(rings{1}(1, :), rings{1}(end, :))
            testCase.verifyGreaterThan(turning(rings{1}), 0, 'an outer boundary is counterclockwise in GeoJSON')
            testCase.verifyLessThan(turning(rings{2}), 0, 'a hole is clockwise in GeoJSON')

            polygons = source.records{2}.geometry.coordinates;
            testCase.verifyClass(source.records{2}.geometry, 'audiom.GeometryMultiPolygon')
            testCase.verifyEqual(sort(cellfun('length', polygons)), [1 2 2])
            for i = 1:numel(polygons)
                corner = min(polygons{i}{1});
                switch corner(1)
                    case 0
                        testCase.verifyEqual(min(polygons{i}{2}), [2 2])
                    case 20
                        testCase.verifyEqual(min(polygons{i}{2}), [21 21])
                    otherwise
                        testCase.verifyEqual(corner, [3 3])
                        testCase.verifyNumElements(polygons{i}, 1)
                end
            end
        end

        function pointsAndLinesInOneTable(testCase)
            shapes = [geopointshape(1, 2); geolineshape([1 2], [3 4])];
            source = audiom.source(table(shapes, VariableNames="Shape"));
            testCase.verifyEqual(source.geometryFamily, "mixed")
            testCase.verifyClass(source.records{1}.geometry, 'audiom.GeometryPoint')
            testCase.verifyClass(source.records{2}.geometry, 'audiom.GeometryLineString')
        end

        function projectedShapesAreConverted(testCase)
            % Massachusetts, in metres, on NAD 83.
            projection = projcrs(26986);
            [x, y] = projfwd(projection, [42.36 42.46], [-71.06 -71.35]);
            shapes = maplineshape(x, y);
            shapes.ProjectedCRS = projection;
            source = audiom.source(table(shapes, VariableNames="Shape"));
            testCase.verifyEqual(source.disposition, "bound")
            testCase.verifyEqual(source.records{1}.geometry.coordinates, ...
                [-71.06 42.36; -71.35 42.46], AbsTol=1e-7)
        end

        function aGeoJsonFile(testCase)
            folder = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            file = fullfile(folder, 'streets.geojson');
            writelines(['{"type":"FeatureCollection","features":[' ...
                '{"type":"Feature","properties":{"street":"Main"},"geometry":' ...
                '{"type":"LineString","coordinates":[[-71.06,42.36],[-71.05,42.37]]}},' ...
                '{"type":"Feature","properties":{"street":"High"},"geometry":' ...
                '{"type":"LineString","coordinates":[[-71.04,42.35],[-71.03,42.34],[-71.02,42.35]]}}]}'], file)
            source = audiom.source(readgeotable(file), NameVariable="street");
            testCase.verifyEqual(source.disposition, "bound")
            testCase.verifyEqual(source.geometryFamily, "line")
            testCase.verifyEqual(source.records{2}.geometry.coordinates, ...
                [-71.04 42.35; -71.03 42.34; -71.02 42.35], AbsTol=1e-9)
            testCase.verifyEqual(source.records{1}.attributes('name'), "Main")
        end

        function anotherDatumIsUnsupported(testCase)
            shapes = geopointshape([48; 49], [2; 3]);
            shapes.GeographicCRS = geocrs(4267);
            data = table(shapes, VariableNames="Shape");
            source = audiom.source(data);
            testCase.verifyEqual(source.disposition, "unsupported")
            testCase.verifyEqual(source.recordCount, 2)
            [message, warned] = lastwarn;
            testCase.verifyEqual(warned, 'audiom:unsupported')
            testCase.verifySubstring(message, 'North American Datum 1927')
        end

        function projectedShapesWithoutASystemAreUnsupported(testCase)
            data = table(mappointshape(1000, 2000), VariableNames="Shape");
            source = audiom.source(data);
            testCase.verifyEqual(source.disposition, "unsupported")
        end

        function aStructArrayWithLatAndLon(testCase)
            data = struct('Lat', {41; 42}, 'Lon', {-70; -71}, 'Name', {'A'; 'B'});
            source = audiom.source(data, NameVariable="Name");
            testCase.verifyEqual(source.geometryFamily, "point")
            testCase.verifyEqual(source.records{2}.geometry.coordinates, [-71 42])
            testCase.verifyEqual(sort(keys(source.records{2}.attributes)), {'Name', 'name'})
        end

        function aStructArrayOfLines(testCase)
            data = struct('Geometry', 'Line', 'BoundingBox', [3 1; 4 2], 'Lat', [1 2 NaN], 'Lon', [3 4 NaN], 'Road', 7);
            source = audiom.source(data);
            testCase.verifyEqual(source.records{1}.geometry, audiom.GeometryLineString(coordinates=[3 1; 4 2]))
            testCase.verifyEqual(keys(source.records{1}.attributes), {'Road'})
            source = audiom.source(rmfield(data, 'Geometry'), GeometryType="line");
            testCase.verifyEqual(source.geometryFamily, "line")
        end

        function aStructArrayWithXAndY(testCase)
            projection = projcrs(26986);
            [x, y] = projfwd(projection, 42.36, -71.06);
            source = audiom.source(struct('X', x, 'Y', y), CoordinateReferenceSystem=projection);
            testCase.verifyEqual(source.records{1}.geometry.coordinates, [-71.06 42.36], AbsTol=1e-7)
        end
    end
end

function [latitudes, longitudes] = box(west, south, size, clockwise)
longitudes = west + size * [0 0 1 1 0];
latitudes = south + size * [0 1 1 0 0];
if ~clockwise
    longitudes = flip(longitudes);
    latitudes = flip(latitudes);
end
end

function area = turning(ring)
area = sum(ring(1:end - 1, 1) .* ring(2:end, 2) - ring(2:end, 1) .* ring(1:end - 1, 2));
end
