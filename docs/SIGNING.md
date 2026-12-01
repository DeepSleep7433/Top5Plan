# 签名状态与限制

更新时间：2026-12-01

## Android

- 1.8.0 开始使用独立自签名 release keystore。
- 证书：`CN=T5Plan Release, O=T5Plan, C=CN`
- SHA-256：`44837f792ab7f7ce3d48cfd394d596a9599fa55fd19eef09652547feada11118`
- Keystore 路径：`C:\Users\Lenovo\.t5plan\t5plan-release.jks`
- 密码文件：`C:\Users\Lenovo\.t5plan\android-keystore-password.txt`
- `client/android/key.properties` 只在本机存在，已被 Git 忽略。

注意：1.7.0 及之前使用 test/debug 签名。1.8.0 更换签名后，旧 APK 不能直接覆盖升级，需要卸载旧版；卸载会删除本地数据。

## Windows

- 1.8.0 使用自签名代码签名证书。
- Subject：`CN=T5Plan Development, O=T5Plan, C=CN`
- Thumbprint：`D5F87BDB8BEC9BC04370DB0B363B2F1CA42C0FFD`
- PFX：`C:\Users\Lenovo\.t5plan\t5plan-code-signing.pfx`
- 密码文件：`C:\Users\Lenovo\.t5plan\windows-signing-password.txt`
- 公共证书：`signing/T5Plan-Development.cer`
- `t5_plan.exe` 和 `t5-setup-1.8.0-x64.exe` 已使用 signtool 签名并通过 `signtool verify /pa`。

限制：自签名证书不是受信任 CA。SmartScreen 仍可能提示未知发布者；用户手动信任证书也不保证消除 SmartScreen 声誉提示。免费且受信任的 Windows 代码签名证书目前不可得。

## 禁止事项

- 不把 `.pfx`、`.jks`、`key.properties` 或密码提交到 Git。
- 不把自签名证书描述为“受信任的生产签名”。
- 不绕过 Android SHA-256 校验或静默安装。

## Windows 受信任 CA 申请

受信任 Windows 代码签名证书没有面向闭源个人项目的免费方案。常见路径：

1. 选择 CA：DigiCert、Sectigo、SSL.com、Certum、GlobalSign 等。
2. 提交个人/组织身份材料，完成组织或扩展验证。
3. 购买代码签名证书，通常要求私钥存放在硬件令牌或 HSM。
4. 使用 `signtool sign /fd SHA256 /tr <timestamp-url> /td SHA256` 签名并时间戳。
5. 持续构建需要把证书接入 CI 或安全签名服务。

免费选项通常只面向开源项目（例如 SignPath Foundation 等），T5 当前是私有项目，不满足条件。Azure Trusted Signing 等云签名服务通常按月收费。

Android 自签名 release keystore 完全免费；Google Play 上架需要一次性开发者注册费，不是签名证书费用。

## Android 应用内更新

- `AndroidApkInstaller` 已实现：HTTPS 下载、SHA-256 校验、FileProvider、系统安装器。
- 1.8.0 起使用统一 release 签名，因此 1.8.0 → 1.9.0 及以后可以直接覆盖更新。
- 1.7.0 及更早的 test 签名包无法覆盖升级到新签名，需要卸载旧版。
- 当前环境没有 Android 真机/模拟器，应用内更新的真实覆盖安装尚未执行。
