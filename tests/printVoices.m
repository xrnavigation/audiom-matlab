function outputs = printVoices
% printVoices  Prints whether Windows itself can speak on this machine, and returns the
%   number of its sound outputs. Without one, no voice of Windows can speak.
outputs = 0;
try
    voice = actxserver('SAPI.SpVoice');
    outputs = voice.GetAudioOutputs('', '').Count;
    fprintf('SPEECH Windows has %d voices and %d sound outputs\n', ...
        voice.GetVoices('', '').Count, outputs)
    voice.Speak('Audiom', 0);
    fprintf('SPEECH Windows spoke a word by itself\n')
catch problem
    fprintf('SPEECH Windows cannot speak: %s\n', problem.message)
end
end
