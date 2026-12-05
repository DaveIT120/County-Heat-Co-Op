@echo off
setlocal
pushd "%~dp0" || exit /b 1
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
"%engine%" --path "." %*
set "result=%errorlevel%"
if not "%result%"=="0" pause
popd
exit /b %result%
