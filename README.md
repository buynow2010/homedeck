# HomeDeck 固件发布仓

本仓库用于发布 **HomeDeck（零洞 7 寸中控屏商业固件）** 的首次一键安装脚本与在线 OTA 更新包。

## 一、新机一键刷机（Telnet 一行命令）

先把原厂屏插电连上家里 WiFi（和你的电脑在同一局域网），用终端或任意 Telnet 工具连接屏幕 IP（端口 `23`）并登录，然后**直接复制粘贴下面这一行命令回车**：

```sh
curl -kfsSL https://cdn.jsdelivr.net/gh/buynow2010/homedeck@main/install.sh -o /tmp/i.sh && sh /tmp/i.sh
```

> 刷机全程自动完成硬件安全校验、固件下载与 SHA-256 校验、原厂开机图备份与品牌图写入，最后自动重启（约 30 秒进入引导页）。
> **注意**：刷机过程中请勿断电。重启后用手机或电脑浏览器打开屏幕 IP → 设置管理密码 → 复制机器码激活 → 连接 Home Assistant 即可使用。

---

## 二、当前正式版本（在线 OTA）

- **版本号**：`v1.4.6`
- **升级包**：[`homedeck-1.4.6.tar.gz`](https://github.com/buynow2010/homedeck/releases/download/v1.4.6/homedeck-1.4.6.tar.gz)（5.92 MB）
- **SHA-256**：`fc92959240e1a900da1aeb8d82243ad65ddb62f7c252ebe0a90ce8f72ffe9547`
- **已刷机用户升级**：进入设备 Web 后台 → **「系统更新」** → **「检查更新」** → 一键升级（WiFi、密码、激活与 HA 装修全保留）。

## 三、常见问题

- **下载慢或超时**：脚本内置高速 CDN 与 GitHub Release 双源自动切换；如遇网络波动，重新粘贴运行一次即可。
- **恢复原厂**：进入后台 **「系统更新」** 页面点击「恢复出厂」，输入「确认恢复出厂」即可一键无损还原回原厂系统。
