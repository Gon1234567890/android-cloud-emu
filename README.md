# 云端安卓模拟器（GitHub Actions + noVNC）

浏览器里直接看和点一台云端安卓，三种镜像随选。跑完自动回收，不留东西。

## 第一步（只做一次，30 秒）：把工作流放进 .github/workflows

GitHub 明确禁止没有 `workflow` 权限的 OAuth 令牌写 `.github/workflows/`（git 与 REST API 都被拒），
所以这一步必须由你在网页上完成：

1. 打开本仓库 → **Add file → Upload files**
2. 把 `workflows/android.yml` 拖进上传区
3. 顶部提示 "Use this existing branch: **main**"，并**把文件路径改成 `.github/workflows/`**
   （Upload files 会保留相对路径，所以更稳的做法：先在仓库里点 **Add file → Create new file**，
   文件名输入框里打 `.github/workflows/android.yml`，再把 `workflows/android.yml` 的内容整段粘贴进去）
4. **Commit changes**
5. 之后这个 yml 就能删掉/留着都行（留着 `workflows/` 目录方便下次复制）

提交后：**Actions** 标签里就会出现「云端安卓模拟器（noVNC 可视可玩）」。

## 怎么跑

Actions → 选它 → **Run workflow**，填：

| 参数 | 说明 |
| --- | --- |
| variant | `google`＝谷歌框架+Play商店；`gms-nostore`＝只有谷歌服务无商店（不用登录，推荐用来装 APK）；`nogoogle`＝纯净 AOSP |
| api-level | 34（Android 14）/ 33 / 30 |
| minutes | 保持在线分钟数，默认 40 |
| apks | 可选：APK 直链（空格或换行分隔），开机后自动 `adb install -r -g` |

点 Run workflow → 等 5～12 分钟（首次要下 SDK+镜像，`google` 更慢）→ 进那次运行 →
展开「**起 Xvfb + VNC + 公网隧道**」步骤，最下面框里就是：

```
  地址： https://xxxx.trycloudflare.com/vnc.html
  密码： XXXXXXXX
```

打开地址 → 点 Connect → 输密码 → 等模拟器窗口出现，就能用鼠标键盘玩了。
（和之前那台云 Windows 的取地址方式完全一样：运行中的日志 API 读不到，只能你在网页看。）

## 三种镜像怎么选（重要）

- **想装 Play 商店里的东西** → `google`。但 **Play 商店下载任何应用都必须登录 Google 账号**，
  你说不用账号，那这条路基本用不上商店，只是"商店能打开"而已。
- **不用登录、就要 GMS 依赖**（应用检测 `GoogleServiceAvailable`、Maps/GMS SDK 等）
  → 选 **`gms-nostore`**，再把它需要的 APK 直链填进 `apks`，开机自动装好。这是你不登录也能玩的最大组合。
- **只要一个干净安卓** → `nogoogle`，启动最快。

## 三条诚实的限制

1. **公开仓库 = 日志里的地址和密码任何人可读。** 随机 8 位密码在公开日志面前等于没设。
   要么接受（跑完我建议你删掉那次运行记录：Run 页面右上 `...` → **Delete workflow run**），
   要么把仓库转私有（`Settings → Danger Zone → Change visibility`），私有仓库 2000 分钟/月的 Linux 额度也够用。
2. **模拟器指纹很明显**：Play Integrity / 设备认证类检查基本过不了，银行、支付、部分厂商 App 会直接拒绝；
   部分应用能装但功能受限。这是模拟器本身的性质，和这个工作流无关。
3. **x86_64 镜像**：ARM-only 的应用在这台机器上可能装不上或跑不好（Google 的 ARM 转译在模拟器上不稳定）。

## 想停掉

Run 页面右上 `...` → **Cancel workflow**，几秒内释放；再把运行记录删掉，隧道地址随日志一起消失。
