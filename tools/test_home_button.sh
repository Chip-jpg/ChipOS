#!/bin/sh
# Tests scripts/home-button.sh with a stand-in for the Fire TV's "settings" command.
# Usage:  sh tools/test_home_button.sh
script="$(dirname "$0")/../scripts/home-button.sh"
failed=0
STATE=$(mktemp -d) || exit 1
export STATE
trap 'rm -f "$STATE/settings" "$STATE/enabled_accessibility_services" "$STATE/accessibility_enabled"; rmdir "$STATE"' EXIT

cat > "$STATE/settings" <<'EOF'
#!/bin/sh
[ -n "$BROKEN" ] && { echo "Can't find service: settings"; exit 20; }
case $1 in
  get) cat "$STATE/$3" 2>/dev/null || echo null ;;
  put) echo "$4" > "$STATE/$3" ;;
  delete) rm -f "$STATE/$3" ;;
esac
EOF
chmod +x "$STATE/settings"
PATH="$STATE:$PATH"

# start <list> <accessibility_enabled>
start() {
  settings put secure enabled_accessibility_services "$1"
  settings put secure accessibility_enabled "$2"
}

# check <enable or disable> <exit code> <list> <accessibility_enabled>
check() {
  sh -s "$1" < "$script" > /dev/null
  got="$? $(settings get secure enabled_accessibility_services) $(settings get secure accessibility_enabled)"
  if [ "$got" != "$2 $3 $4" ]; then
    echo "FAILED: $1 gave: $got"
    echo "        expected: $2 $3 $4"
    failed=1
  fi
}

chipos=app.chipos.launcher/app.chipos.launcher.HomeKeyService
short=app.chipos.launcher/.HomeKeyService
reader='com.example.reader/com.example.reader.Main$Service'
# Not ChipOS, although the names look like it.
other=app.chipos.launcher2/.HomeKeyService:app.chipos.launcher/.HomeKeyService2

# Never set, or empty. Everything runs twice: the second time changes nothing.
for list in null ""; do
  start "$list" 0
  for i in 1 2; do check enable 0 "$chipos" 1; done
  for i in 1 2; do check disable 0 null 0; done
done

# One or several other services stay, in the same order, and accessibility stays on.
for list in "$reader" "$reader:$other"; do
  start "$list" 1
  for i in 1 2; do check enable 0 "$list:$chipos" 1; done
  for i in 1 2; do check disable 0 "$list" 1; done
done

# ChipOS first, in the middle, last, in its short form, or listed more than once.
for list in "$chipos:$reader:$other" "$reader:$short:$other" "$reader:$other:$chipos" "$short:$reader:$chipos:$other"; do
  start "$list" 1
  check disable 0 "$reader:$other" 1
done
start "$short:$reader:$chipos" 1
check enable 0 "$chipos:$reader" 1

# Without other services, turning ChipOS off turns accessibility off.
start "$short" 1
check disable 0 null 0

# If the list cannot be read, or is not a list, nothing changes.
for mode in enable disable; do
  start "java.lang.RuntimeException: Failed in IPC" 1
  check $mode 1 "java.lang.RuntimeException: Failed in IPC" 1
  start "$reader:$chipos" 1
  BROKEN=1 sh -s $mode < "$script" > /dev/null
  [ $? = 1 ] || { echo "FAILED: $mode did not report that the list could not be read"; failed=1; }
  [ "$(settings get secure enabled_accessibility_services)" = "$reader:$chipos" ] || { echo "FAILED: $mode wrote after a failed read"; failed=1; }
done

[ $failed = 0 ] && echo "home-button.sh: all tests passed"
exit $failed
