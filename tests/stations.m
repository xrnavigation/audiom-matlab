function data = stations()
% stations  Three stations. The map opens in their middle, on the second one.
data = table(["South"; "Middle"; "North"], [47.6491; 47.6495; 47.6499], [-122.1436; -122.143; -122.1424], ...
    VariableNames=["Station" "Lat" "Lon"]);
end
