function packageToolbox(version)
% packageToolbox  Builds Audiom.mltbx from the folder toolbox, in the current folder.
arguments
    version (1,1) string
end
toolbox = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'toolbox');
% The identifier says it is the same toolbox in every version.
options = matlab.addons.toolbox.ToolboxOptions(toolbox, "65ff3b66-ae44-4179-959f-e9b36dd52b19");
options.ToolboxName = "Audiom";
options.ToolboxVersion = version;
options.Summary = "Explore map data as sound and speech, from the keyboard";
options.AuthorCompany = "XR Navigation";
options.ToolboxMatlabPath = toolbox;
options.MinimumMatlabRelease = "R2023b";
options.MaximumMatlabRelease = "";
options.OutputFile = fullfile(pwd, 'Audiom.mltbx');
matlab.addons.toolbox.packageToolbox(options)
end
