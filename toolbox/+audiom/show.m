function map = show(data, varargin)
% show  Opens a figure with Audiom in it, sends it map data, and puts the focus there.
%   map = audiom.show(T) shows a geospatial table, or a table with a latitude and a
%   longitude variable.
%   map = audiom.show(S) shows a struct array.
%   map = audiom.show(latitudes, longitudes) shows two arrays.
%   map = audiom.show(source) shows what audiom.source made.
%   Longitudes above 180, up to 360, are read as west of Greenwich: 230 is -130.
%
%   audiom.show(..., Rules="rules.json") says how the records sound: the file holds an
%   Audiom ruleset. The other named arguments are those of audiom.source; NameVariable
%   and IdVariable are the ones to know.
%
%   audiom.show(..., HideTouchControls=true) leaves out the buttons that Audiom shows on
%   a touch screen: arrows, Menu, Jump to GPS Location, Type Command.
%
%   map is an audiom.View:
%     map.SelectedRow is the row you selected with V in Audiom.
%     map.update(T) sends a changed table again.
%     map.focus() goes back to Audiom.
% The one argument that is for the view and not for its data.
at = find(cellfun(@(each) any(strcmpi(each, 'HideTouchControls'), 'all'), varargin));
forView = varargin([at at + 1]);
varargin([at at + 1]) = [];
figure = uifigure(Name="Audiom");
try
    map = audiom.View(figure, forView{:});
    map.update(data, varargin{:})
    map.focus()
catch problem
    delete(figure)
    rethrow(problem)
end
if nargout == 0
    clear map
end
end
