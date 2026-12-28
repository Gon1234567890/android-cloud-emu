#!/usr/bin/env bash
# android-emulator-runner 会把 workflow 里的 script 按行拆成独立 sh -c 执行，
# 因此 if / while / 续行 这类多行结构必须写在这个文件里，workflow 只调用一行。
set -u
KEEP="${1:-40}"; APKS="${2:-}"; mkdir -p shots
adb start-server >/dev/null 2>&1 || true
adb wait-for-device >/dev/null 2>&1 || true
adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1 || true
adb shell wm dismiss-keyguard >/dev/null 2>&1 || true
adb shell input swipe 384 1050 384 320 >/dev/null 2>&1 || true
adb shell am start -a android.intent.action.MAIN -c android.intent.category.HOME >/dev/null 2>&1 || true
echo "Android release: $(adb shell getprop ro.build.version.release 2>/dev/null || echo '?')"
adb shell pm list packages > /tmp/pkgs.txt 2>/dev/null || true
grep -q com.android.vending /tmp/pkgs.txt && echo "有 Play 商店" || echo "无 Play 商店"
grep -q com.google.android.gms /tmp/pkgs.txt && echo "有 GMS" || echo "无 GMS（纯净 AOSP）"
if [ -n "$APKS" ]; then
  i=0
  for u in $APKS; do
    i=$((i+1))
    if curl -fsSL -o "/tmp/app$i.apk" "$u"; then
      adb install -r -g "/tmp/app$i.apk" >/dev/null 2>&1 && echo "OK $u" || echo "INSTALL FAIL $u"
    else
      echo "DOWNLOAD FAIL $u"
    fi
    rm -f "/tmp/app$i.apk"
  done
fi
echo "保活 ${KEEP} 分钟（adb 抖动不会中断；每 60 秒存一张截图）"
end=$(( $(date +%s) + KEEP*60 ))
while [ "$(date +%s)" -lt "$end" ]; do
  sleep 20
  adb exec-out screencap -p > "shots/$(date +%H%M%S).png" 2>/dev/null || true
done
exit 0
