# 云端安卓模拟器（GitHub Actions）

两种镜像：带谷歌框架（含 Play 商店）/ 纯净 AOSP。
界面通过 noVNC 在浏览器里看和操作，跑完自动回收。

## 首次使用（30 秒，只需做一次）

Actions 需要 .github/workflows 目录里的文件，GitHub 不允许没有 `workflow`
权限的程序化推送，因此由你在网页上传（你自己的登录态没这个限制）：

1. 仓库页 → **Add file → Upload files**
2. 把 `workflows/android.yml` 拖进去
3. 页面顶部提示路径改为 **`.github/workflows/`**
4. Commit changes
5. **Actions → 云端安卓模拟器（noVNC 可视可玩）→ Run workflow**，选 google 或 nogoogle

要同时有两台：跑一次 google，再跑一次 nogoogle（并发运行）。
