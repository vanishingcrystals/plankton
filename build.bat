@echo off
rem build.bat - builds Plankton on Windows with FreeBASIC 1.10 (64-bit)
rem
rem   build            plankton.exe and bin\kbrun.exe
rem   build help       docs\plankton.hlp (needs Python and ..\kalkulbasic)

if "%1"=="help" goto help

fbc -s gui -mt src\plankton.bas res\plankton.rc -x plankton.exe || goto failed
if not exist bin mkdir bin
fbc -s console kbrun\kbrun.bas -x bin\kbrun.exe || goto failed
echo done
goto :eof

:help
python tools\mkhelp.py ..\kalkulbasic\docs docs\plankton.hlp || goto failed
goto :eof

:failed
echo build failed
exit /b 1
