@echo off
rem Makes ChipOS open when you press Home on the remote.
rem Fire OS always opens Amazon's home screen on Home and cannot change that without root. This turns
rem on ChipOS's small Accessibility service, which notices Amazon's home screen opening and opens
rem ChipOS instead. It only sees which app's window opened, never your screen's content. Android
rem delays this by about 5 seconds after Home is pressed, and Amazon's screen shows meanwhile.
rem Run "adb connect <FIRE-TV-IP>:5555" first, and install ChipOS before this.
rem Other accessibility services, such as a screen reader, stay on.
rem Undo: scripts\disable-home-button.bat

rem The first line makes a missing home-button.sh count as a failure too.
cmd /c exit 1
adb shell sh -s enable < "%~dp0home-button.sh"
if not "%errorlevel%"=="0" (
  echo Not done, see the message above. If the Fire TV could not be reached, nothing was changed.
  echo Check that "adb devices" shows one Fire TV, as "device".
  pause
  exit /b 1
)
echo.
echo Done. Open another app and press Home: ChipOS appears after a few seconds.
echo You may need to run this again after reinstalling ChipOS.
pause
