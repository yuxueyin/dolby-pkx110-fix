# PKX110 更新和适配

## 已验证的系统

| 项目 | 已验证值 |
| --- | --- |
| 机型 | `PKX110`（`OP60F5L1`） |
| ROM | `PKX110_17.0.1.201(CN01)` |
| Android | 17（SDK 37） |
| Root | KernelSU，支持 `ksud initrc` |
| 元模块 | Hybrid Mount 6.2.6，默认 OverlayFS |
| 模块 | `dolby_pkx110_fix`，v1.3.3（versionCode 127） |

## 同一 ROM 更新模块

1. 下载该 ROM 对应的 ZIP 和 SHA-256 文件。Windows 可用 `Get-FileHash -Algorithm SHA256 -LiteralPath <ZIP路径>` 核对。
2. 在 KernelSU 选择 ZIP 覆盖安装，然后重启。安装脚本会保留同一模块 ID 的现有设置。自行重新构建时，需要复用已有杜比 App 签名密钥以保留覆盖更新兼容性。
3. 等待约两分钟，在模块的「操作」页检查文件加载和稳定状态。通常会显示 53 个文件已加载，稳定检查为 `STABLE`。
4. 用实际 AC-3 和 E-AC-3 文件确认播放。验证 AC-4 A-JOC 的 7.1.4 和头部追踪时，使用带对象的样本和会向 Android 注册头追传感器的耳机。杜比解码器已注册或耳机蓝牙已连接，只能分别证明对应服务和连接可用。

## OTA 后适配新版 ROM

开机时模块会核对安装时保存的 ROM 指纹。OTA 改变指纹后，模块暂时停止挂载。新版 ROM 需经过以下比对和验证才能发布对应包。

1. 记录新 ROM 的显示版本、设备代号、SDK、指纹和活动元模块。确认 KernelSU 仍支持 `initrc`，Hybrid Mount 仍具备普通模块挂载能力。
2. 从目标 ROM 取得两份原始 VINTF 清单、ODM 音效配置和两份播放器库，计算 SHA-256，再与 `build.py` 对照。完整输入路径见 [构建说明](../README.md#2-生成完整可刷入的-kernelsu-模块包)。
3. VINTF 内容变化时，按新版原始清单重新合并 DMS 和 C2 `default9` 相关声明，保留原有 ClearKey、Dolby Vision 与其他 HAL。ODM 音效配置变化时，从新版原厂 XML 重新合入 `dolby_dap_lab` 和 `dap`，保留新版原厂 Spatializer 库和音效条目。
4. 播放器库哈希一致时可复用现有偏移。哈希不同时，重新核验实际指令、ELF 映射与代码段空间，再更新对应补丁和回归。验证完成前由现有哈希守卫跳过该播放器补丁。
5. 检查模块目标路径和 SELinux 标签，覆盖 Hybrid Mount 文件缺失、VINTF 父目录覆盖、ROM 指纹变化和开机保护的回归场景。保留 AC-4 闭源核心代码和 `.rodata`。

## 发布验收

```bash
bash patch/build_hook.sh
python3 build_app.py
python3 build.py
python3 patch/run_hook_ac4.py
python3 patch/patch_libs.py
python3 patch/run_hook_dms.py
python3 tests/test_audioinfo.py app/helper/audioinfo.c
python3 tests/run_java.py
bash tests/simulate.sh
```

在目标 ROM 真机验证模块状态、重启保护、杜比服务和解码输出后，再更新 README 的适用版本、变更日志和 GitHub Release。发布附件包含模块 ZIP 与 SHA-256 文件。原厂输入、签名密钥和原始设备日志保存在本地。
