#!/usr/bin/env bash
# android-emulator-runner 会把 workflow 的 script 按行拆成独立 sh -c 执行，
# 因此所有多行结构必须写在这里，workflow 只调用一行。
set -u
KEEP="${1:-40}"; APKS="${2:-}"; VARIANT="${3:-unknown}"
GITHUB_TOKEN="${GITHUB_TOKEN:-}"   # set -u 下未定义会直接终止脚本（上次就是这么把任务弄崩的）
mkdir -p shots
adb start-server >/dev/null 2>&1 || true
adb wait-for-device >/dev/null 2>&1 || true
# 关键：不让屏幕睡过去（日志里曾出现 screen_off_timeout 设置失败 → 之后画面变黑像“坏了”）
adb shell svc power stayon true >/dev/null 2>&1 || true
adb shell settings put system screen_off_timeout 2147483647 >/dev/null 2>&1 || true
adb shell settings put global stay_on_while_plugged_in 7 >/dev/null 2>&1 || true
adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1 || true
adb shell wm dismiss-keyguard >/dev/null 2>&1 || true
adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1 || true
adb shell am start -a android.intent.action.MAIN -c android.intent.category.HOME >/dev/null 2>&1 || true
adb shell settings put global captive_portal_mode 1 >/dev/null 2>&1 || true
adb shell settings put global wifi_on 1 >/dev/null 2>&1 || true
# Play 镜像常见“故障”：网络状态未知 / 语言区域，先处理掉
if [ "$VARIANT" = "google" ]; then
  adb shell settings put secure user_installed_packages 1 >/dev/null 2>&1 || true
  adb shell cmd locale set-app-locales com.android.vending --locales zh-CN >/dev/null 2>&1 || true
  sleep 3
fi
# 开机完成后，把"启动提示终端"关掉并把模拟器窗口置顶（否则 noVNC 里一直看到 booting 滚动）
for pat in 'geometry 60x10' 'Android 正在启动'; do
  pkill -f "$pat" >/dev/null 2>&1 || true
done
# 把模拟器窗口强制铺满桌面（Xvfb 820x1400，设备帧 768x1280）
{
  echo "== ABI =="; adb shell getprop ro.product.cpu.abi; adb shell getprop ro.product.cpu.abilist
  echo "== 设备/构建 =="
  for pv in ro.product.model ro.product.manufacturer ro.product.name ro.build.fingerprint ro.build.id ro.kernel.qemu ro.debuggable ro.product.cpu.abi; do
    printf "%s = %s\n" "$pv" "$(adb shell getprop $pv 2>/dev/null | tr -d '\r')"
  done
  echo "== 硬件特性（Play 用这些过滤设备）=="
  adb shell pm list features 2>/dev/null | tr -d '\r' | egrep -i "camera|telephony|gps|sensor|gles|verified|device_admin|fingerprint|nfc|bluetooth|watch|tv|automotive" | head -20
  echo "== GMS / Play 版本 =="
  adb shell dumpsys package com.google.android.gms 2>/dev/null | grep -m1 versionName | tr -d '\r'
  adb shell dumpsys package com.android.vending 2>/dev/null | grep -m1 versionName | tr -d '\r'
  echo "== 已安装的微软系 =="
  adb shell pm list packages 2>/dev/null | grep -iE "microsoft|edge|onedrive|teams|office|launcher" | tr -d '\r'
  echo "== GLES/驱动 =="
  adb shell getprop ro.opengles.version 2>/dev/null | tr -d '\r'
} > /tmp/diag.txt 2>/dev/null || true
WINS=$(xdotool search --name "Android Emulator" 2>/dev/null; xdotool search --class "qemu" 2>/dev/null; xdotool search --class "emulator" 2>/dev/null)
for round in 1 2 3; do
  for w in $WINS; do
    xdotool windowmap "$w" 2>/dev/null || true
    xdotool windowsync "$w" 2>/dev/null || true
    xdotool windowmove "$w" 0 0 2>/dev/null || true
    xdotool windowsize "$w" 768 1320 2>/dev/null || true
    xdotool windowraise "$w" 2>/dev/null || true
  done
  wmctrl -r :ACTIVE: -e 0,0,0,768,1320 2>/dev/null || true
  sleep 2
done
{ echo "== 窗口列表 =="; wmctrl -lG 2>/dev/null || true
  echo "== xdotool 几何 =="; for w in $WINS; do xdotool getwindowgeometry "$w" 2>/dev/null; done
  echo "== 根窗口 =="; xwininfo -root -display "${DISPLAY:-:99}" 2>/dev/null | egrep -i "width|height|geometry" ; } > /tmp/geom.txt 2>/dev/null || true
echo "Android release: $(adb shell getprop ro.build.version.release 2>/dev/null || echo '?')"
adb shell pm list packages > /tmp/pkgs.txt 2>/dev/null || true
grep -q com.android.vending /tmp/pkgs.txt && echo "有 Play 商店" || echo "无 Play 商店"
grep -q com.google.android.gms /tmp/pkgs.txt && echo "有 GMS" || echo "无 GMS"
if [ -n "$APKS" ]; then
  : > /tmp/install.txt
  i=0
  for u in $APKS; do
    i=$((i+1))
    before=$(adb shell pm list packages 2>/dev/null | sort)
    src=""
    case "$u" in
      http://*|https://*) curl -fsSL -o "/tmp/app$i.apk" "$u" && src="/tmp/app$i.apk" ;;
      *) [ -f "$u" ] && src="$u" ;;
    esac
    if [ -z "$src" ]; then echo "取包失败 $u（既不是可访问的 URL，也不是存在的路径）" | tee -a /tmp/install.txt; continue; fi
    echo "来源 $u -> $src ($(wc -c <"$src") 字节)" | tee -a /tmp/install.txt
    if adb install -r -g "$src" >/tmp/inst$i.log 2>&1; then
      after=$(adb shell pm list packages 2>/dev/null | sort)
      pkg=$(comm -13 <(printf '%s\n' "$before") <(printf '%s\n' "$after") | sed -n 's/^package://p' | head -1)
      echo "安装成功 $u -> ${pkg:-（未识别到新包）}" | tee -a /tmp/install.txt
      if [ -n "$pkg" ]; then
        adb shell monkey -p "$pkg" 1 >/dev/null 2>&1 || true
        sleep 6
        echo "已启动 $pkg（若画面停在启动页，请在 noVNC 里手动点图标）" | tee -a /tmp/install.txt
      fi
    else
      echo "安装失败 $u :: $(tail -3 /tmp/inst$i.log | tr '\n' ' ')" | tee -a /tmp/install.txt
    fi
    rm -f "/tmp/app$i.apk"
  done
fi
# 把当前画面推回仓库 shots 分支，外部就能直接看到模拟器屏幕（不需要公网隧道）
push_shot() {
  [ -n "$GITHUB_TOKEN" ] || return 0
  [ -n "${GITHUB_REPOSITORY:-}" ] || return 0
  adb exec-out screencap -p > /tmp/live.png 2>/dev/null || return 0
  # 同时回推一份"桌面本身"（即 noVNC 里看到的画面），用于确认手机窗口是否铺满
  if command -v import >/dev/null 2>&1; then
    import -window root /tmp/desktop.png 2>/dev/null || true
  elif command -v xwd >/dev/null 2>&1; then
    xwd -root -display "${DISPLAY:-:99}" 2>/dev/null | convert xwd:- /tmp/desktop.png 2>/dev/null || true
  fi
  [ -s /tmp/live.png ] || return 0
  git init -q /tmp/shotrepo >/dev/null 2>&1
  git -C /tmp/shotrepo remote remove origin >/dev/null 2>&1 || true
  git -C /tmp/shotrepo remote add origin "https://x-access-token:${GITHUB_TOKEN}@github.com/${GITHUB_REPOSITORY}.git" >/dev/null 2>&1 || true
  git -C /tmp/shotrepo fetch -q origin shots 2>/dev/null || true
  git -C /tmp/shotrepo checkout -q -B shots FETCH_HEAD 2>/dev/null || git -C /tmp/shotrepo checkout -q --orphan shots 2>/dev/null
  git -C /tmp/shotrepo config user.email "ci@local" ; git -C /tmp/shotrepo config user.name "ci"
  git -C /tmp/shotrepo rm -q -r --cached . >/dev/null 2>&1 || true
  mkdir -p /tmp/shotrepo/"$VARIANT" && cp /tmp/live.png /tmp/shotrepo/"$VARIANT"/live.png
  if [ -s /tmp/desktop.png ]; then cp /tmp/desktop.png /tmp/shotrepo/"$VARIANT"/desktop.png; fi
  [ -s /tmp/geom.txt ] && cp /tmp/geom.txt /tmp/shotrepo/"$VARIANT"/geom.txt
  [ -s /tmp/install.txt ] && cp /tmp/install.txt /tmp/shotrepo/"$VARIANT"/install.txt
  [ -s /tmp/diag.txt ] && cp /tmp/diag.txt /tmp/shotrepo/"$VARIANT"/diag.txt
  date -u > /tmp/shotrepo/"$VARIANT"/updated.txt
  git -C /tmp/shotrepo add -A >/dev/null 2>&1
  git -C /tmp/shotrepo commit -qm "shot $VARIANT" >/dev/null 2>&1 || return 0
  git -C /tmp/shotrepo push -q -f origin shots >/dev/null 2>&1 || true
}
echo "保活 ${KEEP} 分钟，画面会持续推回 shots 分支"
end=$(( $(date +%s) + KEEP*60 )); n=0
while [ "$(date +%s)" -lt "$end" ]; do
  sleep 45; n=$((n+1))
  adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1 || true
  [ $((n % 2)) -eq 0 ] && push_shot || true
done
exit 0

# 触发工作流重新解析
