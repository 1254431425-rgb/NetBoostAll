# 双WIFI·全应用白名单

一个 KernelSU / Magisk 模块：把所有应用自动加入 MIUI/HyperOS 的网络加速白名单，新装应用也会被自动加入，无需手动逐个勾选。

## 功能

- **开机全量同步**：启动后自动把全部用户应用写入白名单
- **新装应用自动加入**：`inotifyd` 监听 `/data/app` 安装事件，事件驱动，**无轮询、零耗电**
- **低频兜底**：每 1800 秒做一次增量同步，防止 inotify 丢事件
- **WebUI 配置页**：模块管理器里直接打开，可查看条目数、开关监听、立即同步、恢复原始值
- **可回滚**：安装时自动备份原始白名单，卸载自动恢复

## 安装

1. 用 KernelSU / Magisk 刷入 `NetBoostAll-v1.1.0.zip`
2. 重启手机
3. 在模块管理器里点开「双WIFI·全应用白名单」进入 WebUI

## 使用

WebUI 里可以直接操作，也可以用命令行：

```bash
sh /data/adb/modules/netboost_all/scripts/netboost_all.sh apply        # 立即全量同步
sh /data/adb/modules/netboost_all/scripts/netboost_all.sh sync_new     # 立即增量同步
sh /data/adb/modules/netboost_all/scripts/netboost_all.sh watch_start  # 启动自动监听
sh /data/adb/modules/netboost_all/scripts/netboost_all.sh watch_stop   # 停止自动监听
sh /data/adb/modules/netboost_all/scripts/netboost_all.sh status_json  # 状态（JSON）
sh /data/adb/modules/netboost_all/scripts/netboost_all.sh list         # 列出白名单包名
sh /data/adb/modules/netboost_all/scripts/netboost_all.sh restore      # 恢复原始值
```

运行日志：`/data/adb/netboost_all.log`

## 技术原理

MIUI/HyperOS 的网络加速白名单存在 `Settings.System` 的 `cloud_networkboost_whitelist`，逗号分隔的包名列表。

框架侧 `com.xiaomi.NetworkBoost.NetworkSDK.NetworkSDKService` 注册了 `ContentObserver` 监听该 key（`initNetworkSDKCloudObserver`），变更后调用 `setNetworkSDKUid`：读 key → `split(",")` 拆包名 → 遍历已安装包匹配 → 转成 uid 集合下发给网络加速 SDK。

**改 key 立即生效，不需要重启。** 实测日志：

```
D NetworkSDKService: Cloud whiteString_netSDK networkSDKApp:com.miui.notes,...
D NetworkSDKService: white list pn&uid : ... com.miui.notes ... 10283 ...
D NetworkSDKService: cloud white list changed
```

`com.miui.notes` → uid `10283`，与包管理器一致。

### 监听实现

`service.sh` 开机启动 `watch`，用 busybox `inotifyd` 监听 `/data/app` 的 `n`（创建）事件：

- 无事件时进程阻塞休眠，不占 CPU
- 新应用安装触发事件 → `on_app_event.sh`（防抖 3 秒）→ `sync_new` 增量添加
- 进程 `oom_score_adj=-1000`，降低被回收概率

## 与「设置 → 网络加速」页面的关系

**注意**：设置里那个「网络加速」页面（`com.android.settings/.wifi.linkturbo.WifiLinkTurboSettings`）读的是另一套数据：`/data/system/SlaBase.db` 的 `SlaUid` 表（LinkTurbo / 双 WLAN 加速）。

该页面的应用列表是云控下发的固定名单（实测 10 个），**本模块不影响该页面的显示**，只影响 `NetworkSDKService` 的实际加速白名单。

实测该页面开关写入 `SlaUid.state`（1=开 0=关），`getLinkTurboWhiteList`（`xiaomi.SLAService` AIDL code=4）返回的 uid 列表与该表一致。

## 系统界面开关的影响（实测）

- **各应用的开关**：写 `SlaUid.state`，与本模块的白名单无关，互不影响。
- **「数据加速」总开关**：实测切换它之后，`NetworkSDKService` 对白名单的 ContentObserver 会停止响应（改白名单不再触发 `cloud white list changed`），需要重启 system_server 才恢复。因此**不要频繁切换该总开关**；如遇失效，重启手机或执行 `ksud soft-reboot` 后重新 `apply` 即可。

## 兼容性

- 实测：小米 15 Pro（2410DPN6CC）、HyperOS V816（Android 15）、SukiSU-Nova 3.0.0
- 依赖：`settings`、`pm`、busybox `inotifyd`（KernelSU/Magisk 自带）

## 文件结构

```
module.prop            模块信息
customize.sh           安装脚本（备份原值）
service.sh             开机同步 + 启动监听
uninstall.sh           卸载恢复
webui.sh               WebUI 后端转发
scripts/
  netboost_all.sh      主逻辑（apply / sync_new / watch / restore / status）
  on_app_event.sh      inotify 事件触发器
webroot/
  index.html           WebUI 页面（window.ksu.exec）
docs/
  运行日志示例.txt
```

## 开源许可

MIT
