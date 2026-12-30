@echo off
rem Turns the ChipOS Home button interception off again.
rem Other accessibility services, such as a screen reader, stay on.
rem The first line makes a missing home-button.sh count as a failure too.
cmd /c exit 1
adb shell sh -s disable < "%~dp0home-button.sh"
if not "%errorlevel%"=="0" (
  echo Not done, see the message above. If the Fire TV could not be reached, nothing was changed.
  echo Check that "adb devices" shows one Fire TV, as "device".
  pause
  exit /b 1
)
echo.
echo Home goes back to Amazon's home screen.
pause
