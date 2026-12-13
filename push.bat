@echo off
setlocal
pushd "%~dp0" || goto missing_folder

git rev-parse --is-inside-work-tree >nul 2>&1 || goto missing_repo
set "branch="
for /f "delims=" %%B in ('git branch --show-current') do set "branch=%%B"
if not "%branch%"=="develop" goto wrong_branch

for /f "delims=" %%F in ('git ls-files -u') do goto unresolved_merge
git rev-parse --quiet --verify MERGE_HEAD >nul 2>&1
if not errorlevel 1 goto finish_merge

echo Saving local changes...
git add -A || goto failed
git diff --cached --quiet
if errorlevel 2 goto failed
if not errorlevel 1 goto update_branch
if "%~1"=="" (
    git commit -m "Update project" || goto failed
) else (
    git commit -m "%~1" || goto failed
)
goto update_branch

:finish_merge
echo Finishing the resolved merge...
git commit -m "Merge develop updates" || goto failed

:update_branch
echo Merging the latest develop changes...
git fetch origin develop || goto failed
git merge --no-edit FETCH_HEAD || goto merge_failed

echo Pushing develop...
git push origin develop || goto failed
echo.
echo Develop is up to date on origin.
popd
exit /b 0

:merge_failed
for /f "delims=" %%F in ('git ls-files -u') do goto unresolved_merge
goto failed

:unresolved_merge
echo.
echo Resolve the conflicted files shown by git status, then stage them with git add.
echo Run push.bat again to finish the merge and push.
goto failed

:wrong_branch
echo Switch to the develop branch before running push.bat.
goto failed

:missing_repo
echo Run the copy of push.bat inside the cloned Git repository.
goto failed

:missing_folder
echo The project folder could not be opened.
pause
exit /b 1

:failed
echo.
echo Push did not complete. Check the Git message above.
popd
pause
exit /b 1
