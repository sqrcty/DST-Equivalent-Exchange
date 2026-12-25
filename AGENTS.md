# 万物等价项目约定

本仓库仅管理 dst_survival_exchange。每次完成对本 Mod 的修改，都要提交到本地 Git，包括代码、配置、文档与测试。独立的功能和修复分开提交，提交说明使用中文。

- 开始前查看 git status，保留用户已有改动。仅暂存本次改动，必要时按块暂存。
- 在仓库根目录使用 Lua 5.1 执行 lua tests/test_dst_exchange.lua。按改动范围补充验证，区分离线测试和游戏内实测。若存在阻塞或测试失败，明确说明。
- 提交后核对 git status 和 git log -1。报告提交短哈希，说明未提交的改动。未经用户要求不推送、不改写历史。
- 正式发布时同步 modinfo.lua 和 README.md 的版本号，给发布提交添加 v版本号 标签。使用 git archive --format=zip --prefix=dst_survival_exchange/ -o ../dst_survival_exchange-版本号.zip v版本号 打包，保留旧包。

v0.1.0 到 v0.3.2 的九个历史快照从本地 ZIP 导入。原文件时间与校验值见各提交或标签说明。测试从仓库建立后开始跟踪。
