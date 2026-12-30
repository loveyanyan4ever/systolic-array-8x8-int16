@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "ACTION="
for %%T in (open create synth sim impl build sweep verify) do if /I "%~1"=="%%T" set "ACTION=%%T"
if not defined ACTION (
  echo Usage: run.cmd open ^| create ^| synth ^| sim ^| impl ^| build ^| sweep ^| verify
  exit /b 2
)
if not defined VIVADO_BAT for %%F in (E:\xilinx\Vivado\2024.1\bin\vivado.bat C:\Xilinx\Vivado\2024.1\bin\vivado.bat D:\Xilinx\Vivado\2024.1\bin\vivado.bat) do if exist "%%F" set "VIVADO_BAT=%%F"
if not defined VIVADO_BAT for %%F in (vivado.bat) do set "VIVADO_BAT=%%~$PATH:F"
if not exist "%VIVADO_BAT%" (
  echo Set VIVADO_BAT to the full path of Vivado 2024.1 bin\vivado.bat
  exit /b 3
)
rem Use an unused temporary drive letter for paths unsupported by Vivado.
set "MAP="
for %%L in (V W X Y Z U T S R Q P) do if not defined MAP (
  if not exist %%L:\ (
    subst %%L: "%~dp0." >nul 2>&1
    if not errorlevel 1 set "MAP=%%L:"
  )
)
if not defined MAP (
  echo No free temporary drive letter. Use the Tcl scripts in an ASCII path.
  exit /b 4
)
echo Temporary mapping %MAP% to %~dp0
pushd %MAP%\
if not exist build mkdir build
if /i "%ACTION%"=="verify" goto :regress
if /i "%ACTION%"=="open" goto :gui
call "%VIVADO_BAT%" -mode batch -notrace -source scripts/dispatch.tcl -log build/%ACTION%.log -nojournal -tclargs %ACTION%
if errorlevel 1 goto :error
findstr /B /C:"TASK_OK %ACTION%" "build\%ACTION%.log" >nul
if errorlevel 1 goto :error
goto :end
:error
echo Vivado task failed. Review build\%ACTION%.log.
set "RETURN_CODE=1"
goto :unmap
:regress
if not defined PYTHON_EXE if exist E:\anaconda\python.exe set "PYTHON_EXE=E:\anaconda\python.exe"
if not defined PYTHON_EXE set "PYTHON_EXE=python"
"%PYTHON_EXE%" -B python\regress.py
goto :end
:gui
if exist vivado\sa8.xpr goto :launch
call "%VIVADO_BAT%" -mode batch -notrace -source scripts/create.tcl -log build/create.log -nojournal
if errorlevel 1 goto :end
:launch
call "%VIVADO_BAT%" -mode gui -log build/gui.log -nojournal vivado/sa8.xpr
:end
set "RETURN_CODE=%ERRORLEVEL%"
:unmap
popd
subst %MAP% /d
exit /b %RETURN_CODE%
