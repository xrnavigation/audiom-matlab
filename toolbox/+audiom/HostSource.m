classdef HostSource
    % HostSource  An object of the Audiom contract.
    %   Make one with its properties as named arguments:
    %     id: text
    %     name: text
    %     geometryFamily: "point" or "line" or "polygon" or "mixed" or "none"
    %     mapType: "standard" or "indoor" or "heatmap"
    %     rulesRef: audiom.RulesRef, or audiom.Null
    %     disposition: "bound" or "visualOnly" or "unsupported"
    %     recordCount: whole number
    %     status: audiom.HostSourceStatus
    %     records: list of: audiom.HostRecord
    %     fields: list of: audiom.SourceField; optional
    %     displayField: text, or audiom.Null; optional
    properties
        id
        name
        geometryFamily
        mapType
        rulesRef
        disposition
        recordCount
        status
        records
        fields = audiom.Absent()
        displayField = audiom.Absent()
    end
    methods
        function obj = HostSource(options)
            arguments
                options.id
                options.name
                options.geometryFamily
                options.mapType
                options.rulesRef
                options.disposition
                options.recordCount
                options.status
                options.records
                options.fields
                options.displayField
            end
            obj = audiom.internal.fill(obj, options, {'id', 'name', 'geometryFamily', 'mapType', 'rulesRef', 'disposition', 'recordCount', 'status', 'records'});
        end

        function json = toJson(obj)
            json = audiom.internal.Writer.object({ ...
                ['"id":' audiom.internal.Writer.text(obj.id, 'HostSource.id')], ...
                ['"name":' audiom.internal.Writer.text(obj.name, 'HostSource.name')], ...
                ['"geometryFamily":' audiom.internal.Writer.choice(obj.geometryFamily, ["point", "line", "polygon", "mixed", "none"], 'HostSource.geometryFamily')], ...
                ['"mapType":' audiom.internal.Writer.choice(obj.mapType, ["standard", "indoor", "heatmap"], 'HostSource.mapType')], ...
                ['"rulesRef":' audiom.internal.Writer.nullable(obj.rulesRef, @(x0) audiom.internal.Writer.nested(x0, 'audiom.RulesRef', 'HostSource.rulesRef'))], ...
                ['"disposition":' audiom.internal.Writer.choice(obj.disposition, ["bound", "visualOnly", "unsupported"], 'HostSource.disposition')], ...
                ['"recordCount":' audiom.internal.Writer.integer(obj.recordCount, 'HostSource.recordCount')], ...
                ['"status":' audiom.internal.Writer.nested(obj.status, 'audiom.HostSourceStatus', 'HostSource.status')], ...
                ['"records":' audiom.internal.Writer.list(obj.records, @(x0) audiom.internal.Writer.nested(x0, 'audiom.HostRecord', 'HostSource.records'), 'HostSource.records')], ...
                audiom.internal.Writer.optional('fields', obj.fields, @(x) audiom.internal.Writer.list(x, @(x0) audiom.internal.Writer.nested(x0, 'audiom.SourceField', 'HostSource.fields'), 'HostSource.fields')), ...
                audiom.internal.Writer.optional('displayField', obj.displayField, @(x) audiom.internal.Writer.nullable(x, @(x0) audiom.internal.Writer.text(x0, 'HostSource.displayField')))});
        end
    end
    methods (Static)
        function obj = fromJson(value)
            data = audiom.internal.Reader.object(value, 'HostSource');
            obj = audiom.HostSource( ...
                id=audiom.internal.Reader.text(audiom.internal.Reader.get(data, 'id', 'HostSource'), 'HostSource.id'), ...
                name=audiom.internal.Reader.text(audiom.internal.Reader.get(data, 'name', 'HostSource'), 'HostSource.name'), ...
                geometryFamily=audiom.internal.Reader.choice(audiom.internal.Reader.get(data, 'geometryFamily', 'HostSource'), ["point", "line", "polygon", "mixed", "none"], 'HostSource.geometryFamily'), ...
                mapType=audiom.internal.Reader.choice(audiom.internal.Reader.get(data, 'mapType', 'HostSource'), ["standard", "indoor", "heatmap"], 'HostSource.mapType'), ...
                rulesRef=audiom.internal.Reader.nullable(audiom.internal.Reader.get(data, 'rulesRef', 'HostSource'), @(x0) audiom.RulesRef.fromJson(x0)), ...
                disposition=audiom.internal.Reader.choice(audiom.internal.Reader.get(data, 'disposition', 'HostSource'), ["bound", "visualOnly", "unsupported"], 'HostSource.disposition'), ...
                recordCount=audiom.internal.Reader.integer(audiom.internal.Reader.get(data, 'recordCount', 'HostSource'), 'HostSource.recordCount'), ...
                status=audiom.HostSourceStatus.fromJson(audiom.internal.Reader.get(data, 'status', 'HostSource')), ...
                records=audiom.internal.Reader.objects(audiom.internal.Reader.get(data, 'records', 'HostSource'), @audiom.HostRecord.fromJson, audiom.HostRecord.empty(1, 0), 'HostSource.records'), ...
                fields=audiom.internal.Reader.optional(data, 'fields', @(x) audiom.internal.Reader.objects(x, @audiom.SourceField.fromJson, audiom.SourceField.empty(1, 0), 'HostSource.fields'), false), ...
                displayField=audiom.internal.Reader.optional(data, 'displayField', @(x) audiom.internal.Reader.nullable(x, @(x0) audiom.internal.Reader.text(x0, 'HostSource.displayField')), true));
        end
    end
end

% Generated by audiom-codegen from contract 1.5. Do not edit.
