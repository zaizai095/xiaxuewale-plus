# 下雪蛙了 Plus ❄

Windows 桌面小玩具：一群围着红围巾的奶蛙从天上掉下来，堆在任务栏和窗口顶上，还能一键排成一整排站在那儿陪你干活。

**Plus 是独立维护的增强版仓库**，和原版 [`zaizai095/xiaxuewale`](https://github.com/zaizai095/xiaxuewale) 分开走：原版保持轻量稳定，Plus 用来放新玩法和新交互。

![奶蛙站在窗口顶边](docs/screenshot-desktop.png)

## Plus 比原版多了什么

- **「下雪」和「铺满」两套控制彻底分开**：暂停下雪只停飘落的雪花和雪球，站在任务栏、窗口顶边的奶蛙一只都不会消失；反过来收起站台奶蛙也不影响下雪，两边互不干扰。
- **一键铺满**：一次把任务栏和**所有窗口的顶边**都排满奶蛙，窗口移动时顶边那排会跟着窗口一起走；新开的窗口也会自动补一排。
- **重新排一次 / 收起站台奶蛙**：布局乱了点一下重排，不想看了一键收起，不用重启程序。
- **三球叠成的雪人奶蛙不会化**：堆到三个就定格成一只戴红围巾的站姿奶蛙，永久保留，不会被滚走、不会被别的球撞散。
- **贴图换成新的站姿奶蛙**：圆润大肚子造型，五档分辨率内嵌，缩放不发虚。
- **性能优化**：铺满 150+ 只时单核约 20%，内存约 110MB；贴图走整数像素对齐 + 行跨度裁剪，不再逐点双线性。

## 怎么玩

- 奶蛙自己从屏幕上方落下，砸在任务栏或窗口顶上会堆成一坨雪。
- 用鼠标按住一只雪球能拖着走，松手它会滚下去。
- 三个雪球叠在一起 → 变成雪人奶蛙，然后站起来不动了。
- 右键托盘的小雪花蛙图标，是全部开关。

### 托盘菜单

```
☑ 下雪 / 暂停下雪
  奶蛙量 ▸ 少 / 中 / 多
  彩灯 ✨
  清空雪堆
──────────────
☑ 一键铺满（任务栏 + 窗口顶边）
  重新排一次
  收起站台奶蛙
──────────────
  怎么玩
  退出
```

上半部分只管「下雪」，下半部分只管「站台上的奶蛙」，两边各记各的状态，重开程序会沿用上次的铺满设置。

![窗口顶边铺满](docs/screenshot-window-top.jpg)

## 运行

到 [Releases](https://github.com/zaizai095/xiaxuewale-plus/releases) 下载 `XiaXueWaLe-Plus-v1.0.0-win64.exe`，双击就能跑，绿色免安装（单文件，自带 .NET 运行时，67MB 是正常的）。

配置写在 `%APPDATA%\XiaXueWaLePlus\settings.txt`，删掉就恢复默认。

## 自己编译

需要 .NET 8 SDK：

```powershell
cd windows
dotnet publish -c Release -r win-x64 --self-contained true `
  /p:PublishSingleFile=true /p:IncludeNativeLibrariesForSelfExtract=true -o ..\out
```

## 目录

```
windows/    主程序（Program.cs 里是全部逻辑，Sprites.cs 内嵌贴图）
assets/     图标源文件
tools/      贴图生成、抠图、截图脚本
docs/       效果图
```

## 说明

- 只有 Windows 版，纯 Win32 + 分层窗口，不抢焦点、不进 Alt+Tab、不挡点击。
- 奶蛙贴图由 `tools/gen3.ps1` 从原图抠出来生成，想要别的形象可以自己换。
- 程序会做一次匿名的版本上报用于更新提示，不需要可以自行删掉 `Net.cs` 的调用。

## License

MIT