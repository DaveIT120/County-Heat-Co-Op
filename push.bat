@echo off
setlocal
pushd "%~dp0" || exit /b 1
git add -A || goto failed
git diff --cached --quiet
if errorlevel 2 goto failed
if not errorlevel 1 goto publish
if "%~1"=="" (
    git commit -m "Update project"
) else (
    git commit -m "%~1"
)
if errorlevel 1 goto failed
:publish
git -c push.autoSetupRemote=true push || goto failed
popd
exit /b 0
:failed
popd
exit /b 1
