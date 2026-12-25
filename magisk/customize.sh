# The module replaces the system climate app, which shares the "system" uid with many other apps.
# Android compares their signatures at boot and does not start when they differ. Mods turn this
# check off. Not tied to one mod: look at the signatures of the running system apps instead.
# Different ones: the check is off. Only the public AOSP platform key (b4addb29): ours is the same.
keys=$(dumpsys package packages 2>/dev/null | awk '
  /^  Package \[/ { shared = 0 }
  /sharedUser=.*android\.uid\.system\/1000/ { shared = 1 }
  shared && match($0, /signatures:\[[^]]*\]/) { print substr($0, RSTART + 12, RLENGTH - 13) }
' | sort -u)
case "$keys" in
  "") abort "! Не удалось проверить подписи прошивки" ;;
  b4addb29 | *[[:space:]]*) ;;
  *) abort "! Прошивка сверяет подписи: с этим модулем ГУ может не загрузиться" ;;
esac

# Hide the whole stock app directory (including oat/), not just the APK file.
REPLACE="
/system/app/oneOS_Hvac
"
