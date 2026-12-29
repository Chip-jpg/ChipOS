# Runs on the Fire TV, not on the computer. Adds ChipOS to the list of accessibility services that
# are turned on, or removes it, and leaves every other service (such as a screen reader) alone.
# Used by enable-home-button.bat and disable-home-button.bat:
#   adb shell sh -s enable < home-button.sh
#   adb shell sh -s disable < home-button.sh

# Everything is inside a function so that a script cut off on the way to the Fire TV does nothing.
main() {
  service=app.chipos.launcher/app.chipos.launcher.HomeKeyService
  key=enabled_accessibility_services

  case "$1" in
    enable) add=":$service" ;;
    disable) add= ;;
    *) echo "Use enable or disable."; exit 1 ;;
  esac

  # The list looks like "package/class:package/class", or "null" when it was never set.
  if ! old=$(settings get secure $key 2>&1 </dev/null); then
    echo "Could not read the accessibility services, so nothing was changed: $old"
    exit 1
  fi
  [ "$old" = null ] && old=

  # Copies the list without the ChipOS entry (for enable: with exactly one). -f: no wildcards.
  new=
  bad=
  set -f
  IFS=:
  for entry in $old; do
    case "$entry" in
      "") ;;
      "$service" | app.chipos.launcher/.HomeKeyService) new="$new$add"; add= ;;
      *" "* | */*/*) bad=1 ;;
      */*) new="$new:$entry" ;;
      *) bad=1 ;;
    esac
  done
  unset IFS
  if [ -n "$bad" ]; then
    echo "The list of accessibility services looks wrong, so nothing was changed: $old"
    exit 1
  fi
  new="$new$add"
  new="${new#:}"

  if [ "$new" != "$old" ]; then
    if [ -n "$new" ]; then
      settings put secure $key "$new" </dev/null
    else
      settings delete secure $key >/dev/null </dev/null
    fi
    now=$(settings get secure $key 2>&1 </dev/null)
    if [ "$now" != "${new:-null}" ]; then
      echo "The Fire TV did not save the accessibility services. They were: $old"
      echo "They are now: $now"
      exit 2
    fi
  fi

  # Accessibility as a whole goes off only when no service is left.
  if [ "$1" = enable ]; then
    settings put secure accessibility_enabled 1 </dev/null || exit 2
  elif [ -z "$new" ]; then
    settings put secure accessibility_enabled 0 </dev/null || exit 2
  fi
  echo "Accessibility services now on: ${new:-none}"
}

main "$1"
