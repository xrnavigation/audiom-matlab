classdef View < handle
    % View  Audiom in a figure of an app.
    %   view = audiom.View(parent) puts Audiom in a figure made with uifigure, or in a
    %   panel, tab or grid layout of one. It fills the figure, panel or tab, and takes
    %   the next cell of a grid. Then send it data: view.update(T).
    %   view = audiom.View(parent, Locale="de") sets the language.
    %   view = audiom.View(parent, HideTouchControls=true) leaves out the buttons that
    %   Audiom shows on a touch screen: arrows, Menu, Jump to GPS Location, Type Command.
    %
    %   audiom.show opens a figure of its own and does all of this.
    properties
        % Called as SelectionFcn(view, rows) when the user selects with V in Audiom.
        SelectionFcn = []
    end
    properties (SetAccess = private)
        % The selected row of the data, or several, or [].
        SelectedRow = []
        % Where the avatar is, [latitude longitude], or [] before there is data.
        AvatarPosition = []
        % The audiom.HostSource that Audiom has, or [].
        Source = []
        % The audiom.Runtime, for calls of the contract that View has no method for.
        Runtime
        % The uihtml component that holds Audiom.
        Component
    end
    properties (Access = private)
        % The reply to hello.
        Greeted
        Options = struct()
        Rules
        Locale
        HideTouchControls
        % The last revision sent, and the one of Source.
        StateRevision = 0
        SourceRevision = 0
        % Whether the focus is in Audiom.
        HasFocus = false
        SelectionRevision = 0
        Axes = []
        Marker = []
    end
    methods
        function obj = View(parent, options)
            arguments
                parent (1,1)
                options.Locale (1,1) string = "en"
                options.HideTouchControls (1,1) logical = false
            end
            if ~isa(parent, 'matlab.ui.container.GridLayout')
                parent = uigridlayout(parent, [1 1], Padding=[0 0 0 0]);
            end
            component = uihtml(parent);
            channel = audiom.internal.Channel(component);
            runtime = audiom.Runtime(@(json) channel.send(json), audiom.internal.ViewHost(obj));
            runtime.RestoreFcn = @() obj.restore();
            component.HTMLEventReceivedFcn = @(~, event) channel.receive(event, runtime);
            component.DeleteFcn = @(~, ~) runtime.disconnect();
            component.HTMLSource = fullfile( ...
                fileparts(fileparts(mfilename('fullpath'))), 'sdk', 'matlab.html');
            obj.Component = component;
            obj.Runtime = runtime;
            obj.Locale = options.Locale;
            obj.HideTouchControls = options.HideTouchControls;
            obj.greet()
        end

        function update(obj, data, varargin)
            % update  Sends data to Audiom, in place of what it has. The avatar stays.
            %   Takes what audiom.show takes. Named arguments given before need not be
            %   given again.
            [data, given] = audiom.internal.sourceArguments(data, varargin{:});
            options = obj.Options;
            for name = fieldnames(given).'
                options.(name{1}) = given.(name{1});
            end
            if isa(data, 'audiom.HostSource')
                source = data;
            else
                forSource = options;
                if isfield(forSource, 'Rules')
                    forSource = rmfield(forSource, 'Rules');
                end
                forSource = namedargs2cell(forSource);
                source = audiom.source(data, forSource{:});
            end
            obj.open();
            if isfield(given, 'Rules')
                obj.Rules = audiom.JsonText(join(readlines(given.Rules, Encoding="UTF-8"), newline));
            end
            if isfield(options, 'Rules')
                source.rulesRef = audiom.RulesRefPushed(name="rules");
            end
            obj.Greeted.wait(180);
            if isfield(given, 'Rules')
                obj.sendRules()
            end
            obj.StateRevision = obj.StateRevision + 1;
            revision = obj.StateRevision;
            obj.sendSource(source, revision)

            selected = obj.idsOf(obj.SelectedRow);
            obj.Options = options;
            obj.Source = source;
            obj.SourceRevision = revision;
            % The same records, wherever their rows are now.
            rows = obj.rowsOf(selected);
            if ~isempty(selected)
                obj.choose(rows).wait();
            end
        end

        function select(obj, rows)
            % select  Selects a row of the data in Audiom, or several; [] selects nothing.
            arguments
                obj (1,1) audiom.View
                rows double {mustBeInteger, mustBePositive}
            end
            count = 0;
            if ~isempty(obj.Source)
                count = numel(obj.Source.records);
            end
            if any(rows > count)
                error('audiom:invalid', 'There is no row %d: Audiom has %d', max(rows), count)
            end
            obj.choose(reshape(rows, 1, [])).wait();
        end

        function moved = moveTo(obj, latitude, longitude)
            % moveTo  Drops the avatar at a place. Says false when it could not go there.
            arguments
                obj (1,1) audiom.View
                latitude (1,1) double {mustBeInRange(latitude, -90, 90)}
                longitude (1,1) double {mustBeInRange(longitude, -180, 180)}
            end
            answer = obj.open().moveAvatar(audiom.MoveAvatarRequest( ...
                move=audiom.MoveAvatarRequestMoveDrop(position=[longitude latitude]))).wait();
            moved = answer.status == "moved";
        end

        function focus(obj)
            % focus  Brings the figure to the front, and puts the focus on the audio map.
            runtime = obj.open();
            figure(ancestor(obj.Component, 'figure'))
            runtime.focusRuntime(audiom.FocusRuntimeRequest(target="map")).wait();
        end

        function attach(obj, axes)
            % attach  Joins geographic axes to Audiom: a marker follows the avatar, the
            %   map moves with it, and a click on the axes drops it there.
            arguments
                obj (1,1) audiom.View
                axes (1,1) matlab.graphics.axis.GeographicAxes
            end
            % Fixed, so that nothing drawn here changes the zoom.
            axes.ZoomLevel = axes.ZoomLevel;
            held = ishold(axes);
            hold(axes, 'on')
            obj.Marker = geoplot(axes, NaN, NaN, Marker="o", MarkerSize=12, LineWidth=2, ...
                LineStyle="none", Color="red", HitTest="off", PickableParts="none", ...
                DisplayName="Audiom avatar", Tag="AudiomAvatar");
            if ~held
                hold(axes, 'off')
            end
            obj.Axes = axes;
            % Axes moved around the world have longitudes beyond 180.
            axes.ButtonDownFcn = @(clicked, ~) obj.moveTo( ...
                clicked.CurrentPoint(1, 1), mod(clicked.CurrentPoint(1, 2) + 180, 360) - 180);
            if ~isempty(obj.AvatarPosition)
                obj.avatarAt(obj.AvatarPosition)
                obj.lookAt(obj.AvatarPosition)
            end
        end
    end
    methods (Access = ?audiom.internal.ViewHost)
        function avatarAt(obj, position)
            obj.AvatarPosition = position;
            if ~isempty(obj.Marker) && isvalid(obj.Marker)
                set(obj.Marker, LatitudeData=position(1), LongitudeData=position(2))
            end
        end

        function focusChanged(obj, within)
            obj.HasFocus = within;
        end

        function lookAt(obj, center)
            if ~isempty(obj.Axes) && isvalid(obj.Axes)
                obj.Axes.MapCenter = center;
            end
        end

        function result = requested(obj, request)
            % requested  Answers the user, who wants something selected.
            asked = strings(1, 0);
            for key = request.keys
                asked(end + 1) = key.recordId; %#ok<AGROW>
            end
            rows = obj.rowsOf(asked);
            % Refuses a request made before Audiom heard of the last selection.
            if request.baseRevision ~= obj.SelectionRevision || numel(rows) ~= numel(asked)
                result = audiom.RequestSelectionResult( ...
                    status="rejected", selectionRevision=obj.SelectionRevision);
                return
            end
            switch request.op
                case "add"
                    rows = union(obj.SelectedRow, rows);
                case "remove"
                    rows = setdiff(obj.SelectedRow, rows);
                case "clear"
                    rows = [];
            end
            obj.choose(rows);
            if ~isempty(obj.SelectionFcn)
                try
                    obj.SelectionFcn(obj, obj.SelectedRow)
                catch problem
                    % The row is selected all the same.
                    warning('audiom:selectionFcn', 'SelectionFcn failed: %s', ...
                        getReport(problem, 'extended', 'hyperlinks', 'off'))
                end
            end
            result = audiom.RequestSelectionResult( ...
                status="accepted", selectionRevision=obj.SelectionRevision);
        end
    end
    methods (Access = private)
        function runtime = open(obj)
            % A call to a page that is gone would wait for another one.
            if ~isvalid(obj.Component)
                error('audiom:closed', 'The figure with Audiom is closed. audiom.show opens another')
            end
            runtime = obj.Runtime;
        end

        function greet(obj)
            obj.Runtime.start(locale=obj.Locale, hideTouchControls=obj.HideTouchControls);
            obj.Greeted = obj.Runtime.hello(audiom.HelloRequest( ...
                product="audiom-matlab", version=string(version('-release')), ...
                contractVersion=obj.Runtime.ContractVersion, capabilities=strings(1, 0)));
        end

        function sendRules(obj)
            obj.Runtime.setRules(audiom.SetRulesRequest(name="rules", rules=obj.Rules)).wait();
        end

        function sendSource(obj, source, revision)
            obj.Runtime.replaceSources(audiom.ReplaceSourcesRequest( ...
                snapshot=audiom.SourceSnapshot(sources=source), stateRevision=revision)).wait(300);
        end

        function restore(obj)
            % Gives a page that MATLAB put in the place of the last one what that one had:
            % data, selection, avatar and focus. With their old revisions, so that a call
            % which is sent again after this is newer.
            position = obj.AvatarPosition;
            hadFocus = obj.HasFocus;
            obj.greet()
            if isempty(obj.Source)
                return
            end
            obj.Greeted.wait(180);
            if isfield(obj.Options, 'Rules')
                obj.sendRules()
            end
            obj.sendSource(obj.Source, obj.SourceRevision)
            if ~isempty(obj.SelectedRow)
                obj.sendSelection().wait();
            end
            obj.moveTo(position(1), position(2));
            if hadFocus
                obj.Runtime.focusRuntime(audiom.FocusRuntimeRequest(target="map")).wait();
            end
        end

        function reply = choose(obj, rows)
            % Keeps the selection, and tells Audiom of it.
            if isempty(rows)
                rows = [];
            end
            obj.SelectedRow = rows;
            obj.SelectionRevision = obj.SelectionRevision + 1;
            reply = obj.sendSelection();
        end

        function reply = sendSelection(obj)
            rows = obj.SelectedRow;
            op = "clear";
            entries = cell(1, numel(rows));
            for i = 1:numel(rows)
                op = "replace";
                record = obj.record(rows(i));
                entries{i} = audiom.SelectionEntry(key=record.key, record=record);
            end
            reply = obj.open().setHostSelection(audiom.SetHostSelectionRequest( ...
                op=op, entries=entries, selectionRevision=obj.SelectionRevision));
        end

        function record = record(obj, row)
            % A source made by hand may hold an array, and audiom.source makes a cell row.
            record = obj.Source.records(row);
            if iscell(record)
                record = record{1};
            end
        end

        function ids = idsOf(obj, rows)
            ids = strings(1, numel(rows));
            for i = 1:numel(rows)
                ids(i) = obj.record(rows(i)).key.recordId;
            end
        end

        function rows = rowsOf(obj, ids)
            % The rows of the records with these ids; one that is not there is left out.
            rows = [];
            if isempty(ids) || isempty(obj.Source)
                return
            end
            [found, rows] = ismember(ids, obj.idsOf(1:numel(obj.Source.records)));
            rows = rows(found);
        end
    end
end
