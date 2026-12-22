# MyGo Music 全局快捷键 · macOS

在其他应用中控制 MyGo Music。支持自定义键位、快捷键冲突提示和可选的随播放器启动。

| 操作 | 默认快捷键 |
| --- | --- |
| 播放或暂停 | ⌃ Control + ⌥ Option + ⌘ Command + 空格 |
| 上一首 | ⌃ ⌥ ⌘ + ← |
| 下一首 | ⌃ ⌥ ⌘ + → |

## 安装

需要 macOS 13 或更新版本、MyGo Music 0.1.27 或更新版本。提供 Apple Silicon 和 Intel 两种构建，Intel 尚未在实机验证。

1. 在 MyGo 的「插件」中搜索 global-hotkeys，或用「+」从 GitHub 安装 James-KF/mygo-music-global-hotkeys。
2. 在「已安装」中允许这个插件启动内置程序 bin/hotkeys。保持 MyGo 的编程助手（Coding Agents）接口开启，无需安装或连接外部 AI 客户端。
3. 在侧边栏打开「全局快捷键」，看到菜单栏键盘图标后即可使用。请先在 MyGo 中选择一首可播放的歌曲。
4. 点键盘图标，点要修改的动作并按新组合键。Esc 取消，Delete 清除。组合键须含 Control、Option 或 Command。字母按美式键盘物理位置识别。

从本地 0.3.0 切换到市场版时，先移除同名本地插件，避免 MyGo 的来源冲突。请先备份自定义配置。若使用离线安装，请选择 [Releases](https://github.com/James-KF/mygo-music-global-hotkeys/releases) 中对应芯片的 ZIP，源码压缩包不含编译好的程序。

## 启动与卸载

默认每次重启播放器后需打开一次插件页。选择「随 MyGo 自动启动」后，插件会为当前用户注册 LaunchAgent，监听 MyGo 的本地接口和本插件的配置目录。退出 MyGo 后释放快捷键，辅助进程结束。macOS 的后台项目管理可能提示新项目。若页面显示旧状态，重新打开或刷新插件页。

卸载前先点「关闭自动启动」，再在 MyGo 已安装插件列表移除。若已提前删除，下面的命令仅清理本插件启动项，保留快捷键配置。

```sh
launchctl bootout "gui/$(id -u)/dev.mygo.global-hotkeys"
rm -f "$HOME/Library/LaunchAgents/dev.mygo.global-hotkeys.plist"
```

## 权限与排错

- Swift 辅助程序使用 Carbon 注册指定组合键。录制仅在设置窗口内进行，无需辅助功能和输入监控权限。
- 通过 MyGo 的本地 Unix socket 调用 control_playback。不会把按键、歌曲或账号上传到外部服务。操作会进入 MyGo 的本机助手活动记录。
- 若听到提示音，请确认编程助手功能已开启、播放队列有内容。若键位被占用，从菜单栏键盘图标改键。部分系统快捷键可能被 macOS 优先处理。
- 配置保存在 ~/Library/Application Support/MyGo Music/plugin-data/global-hotkeys/bindings.json。
- 辅助程序采用本地签名，未经过 Apple 公证。仅从可信来源安装。可用 Xcode Command Line Tools 和 Node.js 执行 sh build.sh 自行构建，压缩包及 SHA-256 校验清单位于 dist/。

## English

Global play/pause, previous and next for MyGo Music on macOS 13+. Install from the MyGo plugin browser, allow bin/hotkeys and open the plugin page. Keep Coding Agents enabled for local playback control. Click the menu bar keyboard icon to rebind. Auto-start is optional. Disable it before uninstalling. The interface is in Chinese.
