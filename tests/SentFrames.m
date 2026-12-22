classdef SentFrames < handle
    % SentFrames  Stands in for the page: keeps the frames a client sends.
    properties
        Texts = {}
    end
    methods
        function send(obj, text)
            obj.Texts{end + 1} = text;
        end
        function frame = read(obj, i)
            frame = audiom.NativeFrame.fromJson(audiom.internal.Reader.parse(obj.Texts{i}));
        end
    end
end
