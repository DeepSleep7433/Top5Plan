# T5 1.12.0 交付产物

构建时间：2026-12-01（UTC）

## 本次变化

### 1. 搜索框紧凑化

- 待办搜索框从 250px 收紧到 210×34。
- 字号、图标、清除按钮、内边距与工具栏其他控件统一。
- 不再比相邻筛选/视图控件明显偏大。

### 2. 外观设置跨设备同步

- 昼夜模式、颜色方案、每页昼夜覆盖现在绑定账号。
- 同步按平台隔离：
  - Windows 只同步到 Windows
  - Android 只同步到 Android
- 服务端新增 `appearances` 字段：
  - `windows`
  - `android`
- 每个平台保存：
  - `theme_mode`
  - `color_preset`
  - `page_theme_modes`
  - `updated_at`
- 启动、恢复前台、每 5 分钟拉取；本地修改 600ms 防抖推送。
- 冲突策略 last-write-wins。
- 壁纸仍是本机文件，不跨设备同步。

### 3. Windows 标题栏

- 原生标题栏继续跟随全局主题。
- 深色标题栏使用主题 `surface`，不再固定蓝色。

## 资源

```text
Windows Release 目录：约 37 MiB
Android APK：约 74.5 MiB
```

## 验证

- `flutter test --no-pub`：40 项通过
- `go test ./...`：通过
- `go vet ./...`：通过
- Windows `1.12.0+14` 覆盖安装并启动
- Windows 标题栏/深色主题保持
- Android `1.12.0` versionCode 14，v2 签名通过

## 已知边界

- 壁纸路径是本机文件，不参与跨设备同步。
- 外观同步是 last-write-wins。
- Android 真机 ML Kit / 应用内覆盖安装仍未验证。
