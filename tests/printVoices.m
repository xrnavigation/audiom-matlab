function printVoices
% printVoices  Prints whether Windows itself can speak on this machine.
try
    voice = actxserver('SAPI.SpVoice');
    fprintf('SPEECH Windows has %d voices and %d sound outputs\n', ...
        voice.GetVoices('', '').Count, voice.GetAudioOutputs('', '').Count)
    voice.Speak('Audiom', 0);
    fprintf('SPEECH Windows spoke a word by itself\n')
catch problem
    fprintf('SPEECH Windows cannot speak: %s\n', problem.message)
end
end
