@echo off
setlocal DisableDelayedExpansion
set "OLDCP="
for /f "tokens=2 delims=:" %%P in ('chcp') do set "OLDCP=%%P"
chcp 65001 >nul
set "TCLDIR="
set "ACTION="
set "SHOW_USAGE="
set "MISSING_GIT="
set "RESULT=1"
for /f "delims=" %%G in ('git.exe --exec-path 2^>nul') do set "TCLDIR=%%G/../../bin"
set "TCLSH=%TCLDIR%/tclsh.exe"
if not exist "%TCLSH%" set "TCLSH=%TCLDIR%/tclsh86.exe"
if not defined TCLDIR goto notfound
if not exist "%TCLSH%" goto notfound
if not "%~2"=="" goto usage
if "%~1"=="" goto run
if /i "%~1"=="test" goto test
for %%A in (check install install-all uninstall) do if /i "%~1"=="%%A" set "ACTION=%%A"
if not defined ACTION goto usage
:run
"%TCLSH%" -encoding utf-8 "%~dp0manage.tcl" %ACTION%
set "RESULT=%ERRORLEVEL%"
goto done
:test
"%TCLSH%" -encoding utf-8 "%~dp0tests\run.tcl"
set "RESULT=%ERRORLEVEL%"
goto done
:usage
set "SHOW_USAGE=1"
goto done
:notfound
set "MISSING_GIT=1"
:done
if defined SHOW_USAGE echo 用法：git-gui-zh.cmd check ^| install ^| install-all ^| uninstall ^| test
if defined MISSING_GIT echo 找不到 Git 自带的 Tcl。请确认已安装 Git for Windows 的 Git Gui 组件，且 git.exe 在 PATH 中。
if "%~1"=="" (
  echo.
  echo 按任意键关闭此窗口。
  pause >nul
)
if defined OLDCP chcp %OLDCP% >nul
exit /b %RESULT%
