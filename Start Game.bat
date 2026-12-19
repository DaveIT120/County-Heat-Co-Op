@echo off
setlocal
pushd "%~dp0" || exit /b 1
if /i "%~1"=="--shortcut" goto shortcut
if exist "bin\County Heat Co-Op.exe" goto packaged
set "engine="
if defined GODOT_EXE call :check_engine "%GODOT_EXE%"
if not defined engine for %%G in ("bin\Godot_v4*-stable_win64.exe" "Godot_v4*-stable_win64.exe") do if not defined engine call :check_engine "%%~fG"
if not defined engine for %%G in (godot4.exe godot.exe) do if not defined engine call :check_engine "%%~$PATH:G"
if defined engine goto play
echo County Heat requires Godot 4.5 or later in the 4.x series.
echo Select a compatible executable or put it in the bin folder.
for /f "usebackq delims=" %%G in (`powershell.exe -NoProfile -STA -Command "Add-Type -AssemblyName System.Windows.Forms; $p = New-Object System.Windows.Forms.OpenFileDialog; $p.Title = 'Select Godot 4.5 or later'; $p.Filter = 'Godot executable (*.exe)|*.exe'; if ($p.ShowDialog() -eq 'OK') { $p.FileName }"`) do call :check_engine "%%G"
if defined engine goto play
popd
exit /b 1

:check_engine
if "%~1"=="" exit /b 0
if not exist "%~1" exit /b 0
for /f "tokens=1,2 delims=." %%V in ('"%~1" --version') do if "%%V"=="4" if %%W GEQ 5 set "engine=%~1"
if not defined engine echo Skipping incompatible Godot executable "%~1".
exit /b 0

:play
echo Starting with "%engine%"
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
