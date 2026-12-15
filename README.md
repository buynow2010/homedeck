# HomeDeck 固件发布仓

本仓库仅用于发布 **HomeDeck（NX5 商业固件）** 签名升级包与版本清单（`version.json`），不包含源码。

## 当前正式版本

- **版本号**：`v1.4.2`
- **升级包**：[`homedeck-1.4.2.tar.gz`](https://github.com/buynow2010/homedeck/releases/download/v1.4.2/homedeck-1.4.2.tar.gz)（5.34 MB）
- **SHA-256**：`9da7971db9130ae3cc922438bcfe03beaf4176c50d8de29e78449c8ad0737fb2`
- **校验机制**：Ed25519 数字签名 + 全量文件 SHA-256 校验

## 在线升级（OTA）

1. 打开设备 Web 管理后台（浏览器访问屏幕局域网 IP）；
2. 进入左侧 **「系统更新」** → 点击 **「检查更新」**；
3. 检测到新版本后点击 **「立即升级」**，升级完成后重启即生效（WiFi、管理密码、激活状态与 Home Assistant 装修配置全部自动保留）。

## 常见问题

- **下载慢或超时**：可从本仓库 [Releases](https://github.com/buynow2010/homedeck/releases) 页面手动下载 `.tar.gz` 升级包，在后台「系统更新」页面选择文件本地上传升级。
