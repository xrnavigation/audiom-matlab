classdef SourceTest < matlab.unittest.TestCase
    % SourceTest  audiom.source on tables and arrays. Needs no window and no toolbox.
    methods (Test)
        function aTableOfPositions(testCase)
            stations = table(["K1"; "K2"], [41.5; 42], [-70.6; -69], [12; 30], ...
                VariableNames=["Station" "lat" "LON" "Depth"]);
            source = audiom.source(stations, IdVariable="Station", NameVariable="Station", Name="Moorings");
            testCase.verifyEqual(source.name, "Moorings")
            testCase.verifyEqual(source.geometryFamily, "point")
            testCase.verifyEqual(source.disposition, "bound")
            testCase.verifyEqual(source.recordCount, 2)
            testCase.verifyEqual(source.displayField, "Station")
            record = source.records{2};
            testCase.verifyEqual(record.key.recordId, "K2")
            testCase.verifyEqual(record.geometry, audiom.GeometryPoint(coordinates=[-69 42]))
            testCase.verifyEqual(sort(keys(record.attributes)), {'Depth', 'Station', 'name'})
            testCase.verifyEqual(record.attributes('Depth'), 30)
            testCase.verifyEqual(record.attributes('name'), "K2")
        end

        function theContractTakesTheSource(testCase)
            source = audiom.source(table([1; 2], [3; 4], ["a"; missing], VariableNames=["Lat" "Lon" "addr:street"]));
            json = source.toJson();
            back = audiom.HostSource.fromJson(audiom.internal.Reader.parse(json));
            testCase.verifyEqual(back.toJson(), json)
            testCase.verifySubstring(json, '"addr:street":null')
        end

        function twoArrays(testCase)
            source = audiom.source([10 20 30], [-1 -2 -3]);
            testCase.verifyEqual(source.recordCount, 3)
            testCase.verifyEqual(source.records{3}.key.recordId, "3")
            testCase.verifyEqual(source.records{3}.geometry.coordinates, [-3 30])
            testCase.verifyEqual(double(source.records{3}.attributes.Count), 0)
            named = audiom.source([10 20], [-1 -2], Name="Track");
            testCase.verifyEqual(named.name, "Track")
        end

        function namedPositionVariables(testCase)
            both = table(1, 2, 3, 4, VariableNames=["Lat" "Lon" "ShipLat" "ShipLon"]);
            source = audiom.source(both, LatitudeVariable="ShipLat", LongitudeVariable="ShipLon");
            testCase.verifyEqual(source.records{1}.geometry.coordinates, [4 3])
            testCase.verifyEqual(sort(keys(source.records{1}.attributes)), {'Lat', 'Lon'})
        end

        function datesAndMissingValues(testCase)
            values = table([1; 2], [1; 2], ...
                [datetime(2026, 7, 4, 9, 30, 0); NaT], ...
                [datetime(2026, 7, 4, 9, 30, 0.25, TimeZone="America/New_York"); NaT(TimeZone="America/New_York")], ...
                [5; NaN], ["a"; missing], {'b'; ''}, categorical(["c"; missing]), [true; false], ...
                [1 2; 3 NaN], seconds([90; NaN]), [intmax('int64'); 1], ...
                VariableNames=["Lat" "Lon" "Date" "Zoned" "Number" "Text" "Chars" "Kind" "Flag" "Pair" "Time" "Big"]);
            source = audiom.source(values);
            first = source.records{1}.attributes;
            second = source.records{2}.attributes;
            testCase.verifyEqual(first('Date'), "2026-07-04T09:30:00")
            testCase.verifyEqual(first('Zoned'), "2026-07-04T09:30:00.250-04:00")
            testCase.verifyEqual(first('Number'), 5)
            testCase.verifyEqual(first('Text'), "a")
            testCase.verifyEqual(first('Chars'), "b")
            testCase.verifyEqual(first('Kind'), "c")
            testCase.verifyEqual(first('Flag'), true)
            testCase.verifyEqual(first('Pair'), {1, 2})
            testCase.verifyClass(first('Time'), 'string')
            testCase.verifySubstring(source.toJson(), '"Big":9223372036854775807')
            for name = ["Date" "Zoned" "Number" "Text" "Chars" "Kind" "Time"]
                testCase.verifyClass(second(char(name)), 'audiom.Null', name)
            end
            testCase.verifyEqual(second('Pair'), {3, audiom.Null()})
        end

        function aVariableThatIsNoAttributeIsLeftOut(testCase)
            values = table(1, 2, struct('a', 1), VariableNames=["Lat" "Lon" "Thing"]);
            source = audiom.source(values);
            [~, warned] = lastwarn;
            testCase.verifyEqual(warned, 'audiom:attribute')
            testCase.verifyEqual(double(source.records{1}.attributes.Count), 0)
        end

        function aRowWithoutAPositionIsKept(testCase)
            source = audiom.source([10 NaN], [20 30]);
            testCase.verifyEqual(source.disposition, "bound")
            testCase.verifyClass(source.records{2}.geometry, 'audiom.Null')
        end

        function longitudesFrom0To360(testCase)
            source = audiom.source([10 20], [230 180]);
            testCase.verifyEqual(source.records{1}.geometry.coordinates, [-130 10])
            testCase.verifyEqual(source.records{2}.geometry.coordinates, [180 20])
        end

        function aPlaceThatIsNoneIsUnsupported(testCase)
            source = audiom.source([10 95], [20 30]);
            testCase.verifyEqual(source.disposition, "unsupported")
            [message, warned] = lastwarn;
            testCase.verifyEqual(warned, 'audiom:unsupported')
            testCase.verifySubstring(message, 'row 2: latitude 95, longitude 30 is not a place')
        end

        function rowsAreTimesToo(testCase)
            track = timetable(datetime(2026, 1, [1; 2]), [1; 2], [3; 4], VariableNames=["Lat" "Lon"]);
            source = audiom.source(track);
            testCase.verifyEqual(source.records{2}.attributes('Time'), "2026-01-02T00:00:00")
        end

        function aTableWithoutRows(testCase)
            source = audiom.source(table(zeros(0, 1), zeros(0, 1), VariableNames=["Lat" "Lon"]));
            testCase.verifyEqual(source.recordCount, 0)
            testCase.verifyEqual(source.geometryFamily, "none")
        end

        function whatIsNoMapDataIsRefused(testCase)
            twice = table([1; 2], [3; 4], ["a"; "a"], VariableNames=["Lat" "Lon" "Id"]);
            refused = {
                @() audiom.source("a.csv")
                @() audiom.source([1 2])
                @() audiom.source([1 2], [1 2 3])
                @() audiom.source(table(1, VariableNames="Depth"))
                @() audiom.source(twice, IdVariable="Id")
                @() audiom.source(twice, IdVariable="Number")
                @() audiom.source(twice, NameVariable="Number")
                @() audiom.source(twice, LatitudeVariable="Id")
                @() audiom.source(twice, Rules=string([mfilename('fullpath') '.m']))};
            for i = 1:numel(refused)
                testCase.verifyError(refused{i}, 'audiom:invalid', func2str(refused{i}))
            end
        end
    end
end
