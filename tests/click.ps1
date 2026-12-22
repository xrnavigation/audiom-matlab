# Clicks with the left button at a place on the screen.
param([Parameter(Mandatory)][int] $X, [Parameter(Mandatory)][int] $Y)
$ErrorActionPreference = 'Stop'
$mouse = Add-Type -PassThru -Name Mouse -Namespace Audiom -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
[DllImport("user32.dll")] public static extern void mouse_event(uint flags, int x, int y, uint data, System.UIntPtr extra);
'@
if (-not $mouse::SetCursorPos($X, $Y)) { throw "The mouse cannot go to $X, $Y" }
$mouse::mouse_event(2, 0, 0, 0, [System.UIntPtr]::Zero)
$mouse::mouse_event(4, 0, 0, 0, [System.UIntPtr]::Zero)
