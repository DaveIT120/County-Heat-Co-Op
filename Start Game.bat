@echo off
setlocal
pushd "%~dp0" || exit /b 1
if /i "%~1"=="--shortcut" goto shortcut
if exist "bin\County Heat Co-Op.exe" goto packaged
set "engine=%GODOT_EXE%"
if defined engine if exist "%engine%" goto play
set "engine="
for %%G in (godot.exe godot4.exe) do if not defined engine set "engine=%%~$PATH:G"
if defined engine goto play
for %%G in ("Godot_v4*-stable_win64.exe") do if exist "%%~fG" set "engine=%%~fG"
if defined engine goto play
set "engine=%TEMP%\county-heat-godot-4.3\Godot_v4.3-stable_win64.exe"
if exist "%engine%" goto play
echo Select your Godot 4 executable to start County Heat.
set "engine="
for /f "usebackq delims=" %%G in (`powershell.exe -NoProfile -STA -Command "Add-Type -AssemblyName System.Windows.Forms; $p = New-Object System.Windows.Forms.OpenFileDialog; $p.Title = 'Select Godot 4'; $p.Filter = 'Godot executable (*.exe)|*.exe'; if ($p.ShowDialog() -eq 'OK') { $p.FileName }"`) do set "engine=%%G"
if not defined engine exit /b 1

:play
echo Checking Godot asset imports...
start "" /wait "%engine%" --headless --path "." --import
set "result=%errorlevel%"
if not "%result%"=="0" (
    echo Godot could not import the project. Check the errors above.
    pause
    popd
    exit /b %result%
)
"%engine%" --path "." %*
set "result=%errorlevel%"
if not "%result%"=="0" pause
popd
exit /b %result%

:packaged
"bin\County Heat Co-Op.exe" %*
set "result=%errorlevel%"
popd
exit /b %result%

:shortcut
set "COUNTY_HEAT_SHORTCUT_DIRECTORY=%~2"
powershell.exe -NoProfile -Command "$ErrorActionPreference = 'Stop'; $directory = $env:COUNTY_HEAT_SHORTCUT_DIRECTORY; if (-not $directory) { $directory = [Environment]::GetFolderPath('DesktopDirectory') }; $game = (Get-Location).Path; $shell = New-Object -ComObject WScript.Shell; $path = Join-Path $directory 'County Heat Co-Op.lnk'; $link = $shell.CreateShortcut($path); $link.TargetPath = Join-Path $game 'Start Game.bat'; $link.WorkingDirectory = $game; $link.IconLocation = (Join-Path $game 'assets/branding/county-heat.ico') + ',0'; $link.Description = 'County Heat Co-Op'; $link.Save(); Write-Output $path"
set "result=%errorlevel%"
popd
exit /b %result%
