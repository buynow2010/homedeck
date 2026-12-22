# HomeDeck 固件发布仓

本仓库仅用于发布 **HomeDeck（零洞 7 寸中控屏商业固件）** 的首次刷机套件与在线 OTA 更新包。

## 一、新机一键刷机（复制给 WorkBuddy / 任意本地 AI 助手）

先把原厂屏插电连上家里 WiFi（和你的电脑在同一局域网），打开 **WorkBuddy**（或任意可运行本地命令的 AI 助手），**直接复制下面这段话发给它**：

```text
请帮我把局域网里的零洞 7 寸中控屏刷成 HomeDeck 固件：
1. 从 https://github.com/buynow2010/homedeck 下载根目录的 flash.py，原样运行 `python3 flash.py`（不要修改脚本，也不要执行脚本之外的操作）。
2. 脚本提问或提示风险时，原样转给我确认并把我的回答输入脚本。
3. 遇到报错立即停止并原样发给我；看到 `FLASH DONE` 再告诉我刷机完成。
```

> 刷机完成后屏幕会重启进入引导页：浏览器打开屏幕 IP → 设管理密码 → 复制机器码换取离线激活码 → 连接 Home Assistant 即可使用。

---

## 二、当前正式版本（在线 OTA）

- **版本号**：`v1.4.4`
- **升级包**：[`homedeck-1.4.4.tar.gz`](https://github.com/buynow2010/homedeck/releases/download/v1.4.4/homedeck-1.4.4.tar.gz)（5.66 MB）
- **SHA-256**：`e173d665de5604f02b0a43f2cbacc7c860cb838b75d2a66075b539492fb2fda7`
- **已刷机用户升级**：进入设备 Web 后台 → **「系统更新」** → **「检查更新」** → 一键升级（WiFi、密码、激活与 HA 装修全保留）。

## 三、常见问题

- **下载慢或超时**：可从 [Releases](https://github.com/buynow2010/homedeck/releases) 手动下载 `.tar.gz` 升级包，在后台「系统更新」页本地上传升级。
- **恢复原厂**：进入后台 **「系统更新」** 页面点击「恢复出厂」，输入「确认恢复出厂」即可还原。
