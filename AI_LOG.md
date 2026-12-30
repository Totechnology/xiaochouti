# 小抽屉 · 开发日志

每轮任务按时间顺序追加，最新记录在末尾。格式见 [AGENTS.md](AGENTS.md) 的「修改与交接日志」。

## 2026-12-20 21:20 +08:00 | Codex | 建立跨工具修改日志
- 目的：换工具继续开发时，能查到谁改了什么、验证到了哪一步。
- 改动：Codex、Gemini、Antigravity 和 WorkBuddy 开工前先看近期记录，交付或换手前分别追加自己的改动。本次只改协作文档，应用功能不变。
- 文件：新增 `AGENTS.md` 定义记录时机与格式，新增 `GEMINI.md` 引用约定，新增 `AI_LOG.md` 保存交接记录。
- 验证：逐项核对规则引用、四个工具的名称和日志字段。仅修改文档，未编译或运行应用。
- 交接：无。


## 2026-12-21 10:07 +08:00 | Antigravity | 增加科技毛玻璃配色、弹簧回弹翻页、右侧小宠物及文件夹内拖排
- 目的：完成 4 项体验升级：科技毛玻璃质感与可选背景配色、流畅的滑动回弹物理动效、右侧空白区抽屉小宠物（每天开 5 次吃饱、100 句不重复语录及点击互动），以及强化文件夹内拖动排序体验。
- 改动：
  1. 科技毛玻璃与配色：新增 `GlassTheme`（6 套科技毛玻璃预设 + 自定义颜色）与 `GlassFolderPanel`、`FolderColorBar`；修复 `NSVisualEffectView`（`.fullScreenUI`）与着色/高光/描边叠加层级，移除原 0.85 遮挡底色。文件夹缩略图、展开面板、搜索栏、批量栏、背景微光与宠物气泡统一为科技毛玻璃风格；全局配色可在齿轮菜单切换，单文件夹可在展开面板右上角圆点或右键菜单单独设置并持久化到 `Tile.color`。
  2. 回弹物理动效：`Grid` 边缘超滑由线性阻力改为渐进橡皮筋公式，`settle` 由三次贝塞尔改为带速度延续的 `CASpringAnimation`（`sublayerTransform.translation.x`），`MousePaging` 与 `SwipeTracker` 传入松手速度，并支持首页/末页边界轻弹；全程仅操作 Core Animation 层。
  3. 抽屉小宠物：在右侧空白区加入毛玻璃小猫宠物（`DrawerPetView`）与穿透点击的毛玻璃气泡（`PetSpeechBubble`）；每次真实唤出自动投喂（`PetStateStore` 按自然日计数，5 次吃饱，错误弹窗重开不计），内置 100 句去重语录（持久化洗牌队列，跨轮不连续重复）；支持摸头、戳肚子、点食盆、连点逗晕、双击跳高、悬停眼神跟随、右键菜单及设置项显隐。
  4. 文件夹内拖排：为 `Grid` 增加基于弹簧 `CATransform3D` 的实时让位预览 `previewOrder`，修复拖到邻居左半侧无变化的死区，支持文件夹内边距吸附与 12px 防误移出缓冲、扩宽边缘翻页区（44px）及更新提示文案；右键菜单在文件夹内增加“移到最前 / 最后 / 指定页”。
- 文件：
  - 新增 `Sources/GlassTheme.swift`：毛玻璃主题、自绘玻璃文件夹图标、`GlassFolderPanel`、`FolderColorBar`。
  - 新增 `Sources/PetQuotes.swift`：100 条不重复语录与纯 Foundation `PetStateStore`。
  - 新增 `Sources/DrawerPet.swift`：小宠物矢量绘制、动画互动与毛玻璃气泡。
  - 新增 `Tests/PetTests.swift`：语录数量/唯一性、每日 5 次吃饱、跨天重置、跨轮不重复与损坏恢复测试。
  - 修改 `Sources/LayoutStore.swift`、`Sources/Backdrop.swift`、`Sources/MousePaging.swift`、`Sources/Grid.swift`、`Sources/Controls.swift`、`Sources/Transitions.swift`、`Sources/LauncherView.swift`、`Sources/Batch.swift`、`Sources/Drag.swift`、`Sources/Menus.swift`、`Sources/AppDelegate.swift`。
  - 修改 `test.sh`、`Tests/LayoutStoreTests.swift`、`Tests/LauncherTests.swift`、`README.md`。
  - 重新构建并签名更新 `小抽屉.app` 与 `小抽屉.zip`。
- 验证：
  - 运行 `./test.sh`（开启 `-warnings-as-errors`，同时导出预览图核对）：`CatalogTests`（119 应用）、`LayoutStoreTests`、`PetTests`（100 句唯一语录、5 次/天、洗牌回绕）及 `LauncherTests`（含橡皮筋超滑、文件夹配色、文件夹内左半侧拖排、小宠物定位/点击/气泡穿透）全部通过；目视核对了 `Folder.png`、`FolderNebula.png`、`Home.png`、`PetInteract.png`。
  - 运行 `./benchmark.sh`（1440×936，3 页 89 项，离屏主线程 CPU）：`Warm track update` median 0.024ms（incl. display 0.045ms），`Warm go` median 0.325ms（incl. display 1.094ms），`Warm snapBack` median 0.056ms（incl. display 0.112ms），`Warm page turn` median 0.721ms（incl. display 1.921ms）。
  - 运行 `./build.sh`：通用包 `arm64 + x86_64` 编译通过，临时签名校验通过，已生成 `小抽屉.app` 与 `小抽屉.zip`（x86_64 链接出现系统 CLT 的 `libswiftCompatibilityPacks.a` 架构忽略提示，不影响产出）。
  - 未覆盖项：未在实机前台窗口手测触控板多指弹性手感、`NSColorPanel` 实机拖选与 Intel 实机表现；未重新打包 `小抽屉-1.2.dmg`。
- 交接：如需分发新版安装镜像，可执行 `./package-dmg.sh`。另可留意实机打开文件夹与气泡时 `.fullScreenUI` 的透光度及 `NSColorPanel` 交互体验，按需微调。


## 2026-12-21 10:21 +08:00 | Antigravity | 发布小抽屉 1.5 版本并打包安装镜像
- 目的：将版本号升级至 `1.5`，并生成对应的通用应用包、压缩包和 DMG 安装镜像。
- 改动：
  - 将 `CFBundleShortVersionString` 从 `1.2` 改为 `1.5`，`CFBundleVersion` 从 `3` 改为 `4`。
  - 更新 `README.md` 标题及版本说明至 `1.5`，补充毛玻璃配色、小宠物及文件夹内拖排概述。
  - 重新构建通用包并生成 `小抽屉-1.5.dmg`（保留旧版 `小抽屉-1.2.dmg` 未删）。
- 文件：
  - 修改 `Resources/Info.plist`、`README.md`。
  - 更新 `小抽屉.app`、`小抽屉.zip`。
  - 新增 `小抽屉-1.5.dmg`。
- 验证：
  - 运行 `./build.sh`：通用包 `arm64 + x86_64` 编译通过，临时签名校验通过（x86_64 链接出现系统 CLT 的 `libswiftCompatibilityPacks.a` 架构忽略提示，不影响产出）。
  - 运行 `./package-dmg.sh`：`hdiutil verify`、`Applications` 软链检查、镜像内应用 `codesign --verify --deep --strict --all-architectures` 及与 `小抽屉.app` 二进制 `cmp` 校验全部通过。
  - 读取 `小抽屉.app/Contents/Info.plist` 确认版本为 `1.5`、构建号为 `4`；`小抽屉-1.5.dmg` 约 2.4M，`小抽屉.zip` 约 1.7M。
  - 未覆盖项：本次仅修改版本元数据与打包产物，未重跑 `./test.sh` 与 `./benchmark.sh`（源码与上一轮已验版本一致），未在 Intel 实机或另一台 Mac 验证安装镜像。
- 交接：旧版 `小抽屉-1.2.dmg` 仍留在根目录，确认不再需要后可手动删除。

## 2026-12-22 13:12 +08:00 | Codex | 精简默认读取范围并清理旧产物
- 目的：减少重复读取。
- 改动：默认仅读最近两条交接，保留历史和源码。
- 文件：精简 AGENTS.md。移入废纸篓：小抽屉-1.2.dmg。
- 验证：核对规则和移除路径，未改代码，未编译。
- 交接：需要恢复时查看废纸篓。首次构建可能较慢。

## 2026-12-22 13:30 +08:00 | Codex | 第二轮清理与日志归档
- 目的：减少默认搜索量及旧构建产物。
- 改动：限制默认搜索，日志保留最近五条，较早记录单独归档。
- 文件：AGENTS.md、.ignore、AI_LOG.md。移入废纸篓：无。
- 验证：清理前检查三项目发布文件，未重新编译。
- 交接：旧工作树及备份源码保留，恢复产物可查看废纸篓。

## 2026-12-25 14:11 +08:00 | Antigravity | 建立个人网站供稿目录 site-feed 与发版图文同步规范
- 目的：规范后续更新向个人站自动提供 21:9 首页图、最新功能居首的四宫格图及中英发布清单。
- 改动：新增 site-feed 目录（manifest.json、icon.png、21:9 宽幅图 hero-21x9.webp、按 v1.5 毛玻璃与小宠物新功能居首排列的 quad-1..4.webp），并在 AGENTS.md 写入发版必更规则。未改应用源码。
- 文件：新增 site-feed/{manifest.json,icon.png,hero-21x9.webp,quad-1.webp,quad-2.webp,quad-3.webp,quad-4.webp}；修改 AGENTS.md、AI_LOG.md。
- 验证：校验图片分辨率（1680x720 与 1600x1000）、JSON 结构与 DMG/ZIP 相对路径均有效；未重新编译应用。
- 交接：后续发版须按 AGENTS.md 同步更新 site-feed。
## 2026-12-29 11:33 +08:00 | WorkBuddy | 发布小抽屉 1.6「收拾一下」并同步 GitHub 与本地个人站
- 目的：落地规划选定的六项 v1.6 功能并发布到 GitHub、本地个人站。
- 改动：新增离线智能整理（预览勾选、改归类记忆、保留原夹、自动备份）、多步撤销重做、15 份快照与 JSON 导入导出（跨机按 Bundle ID 跳过缺失应用）、三类个性封面、⌥↵ 定位高亮及宠物互动；版本升至 1.6 (6)，更新 README、site-feed 图文与清单。
- 文件：`Sources/`（新增 4 个面板/逻辑文件并改数据与视图层）、`Resources/Info.plist`、`Tests/`、`test.sh`、`README.md`、`package-dmg.sh`、`.gitignore`、`site-feed/`、`AI_LOG.md`。
- 验证：`./test.sh` 全绿；`./build.sh`、`./package-dmg.sh` 产出并验签通用 DMG/ZIP；GitHub v1.6 Release 上传附件；本地 3000 中英页、图片、appcast 200，下载包逐字节一致。未测 Intel 实机。
- 交接：个人站仅同步本地库未上公网，网站既有未提交改动保留。

## 2026-12-30 09:17 +08:00 | WorkBuddy | 修复拖入文件夹判定并发布 1.6.1
- 目的：修复单应用拖入已有文件夹命中区过小、易被排序预览挤走的问题。
- 改动：文件夹目标接受整个单元格（含标题和边缘），不再要求图标中央；单应用与批量拖入均生效，应用间新建文件夹仍保留内圈保护区。版本升至 1.6.1 (7)，更新 README、site-feed 清单。
- 文件：`Sources/Drag.swift`、`Tests/LauncherTests.swift`、`Resources/Info.plist`、`README.md`、`site-feed/manifest.json`、`AI_LOG.md`。
- 验证：`./test.sh` 全绿（新增单元格角落拖入文件夹回归断言）；`./build.sh`、`./package-dmg.sh` 产出通用 DMG/ZIP 并验签。
- 交接：展示图沿用 1.6 截图，无新界面变化。
