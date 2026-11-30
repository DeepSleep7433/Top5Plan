# t5plan.com 官网与下载页

这是 `https://t5plan.com/` 的 React + Vite 源码副本，用于与 T5 主工程一起纳管和同步。

## 构建

```bash
npm ci
npm run build
```

产物在 `dist/`。部署到 Cloudflare Pages：

```bash
$env:CLOUDFLARE_API_TOKEN = Get-Content E:\Maintainness\cf_pages_token.txt -Raw
$env:CLOUDFLARE_ACCOUNT_ID = '114f9602cd5db1fa2616f7fa95c769f9'
npx wrangler pages deploy dist --project-name t5plan --branch main
```

## 下载架构

下载按钮使用 `t5plan.com/downloads/*` 同域地址，Cloudflare Pages 的 `public/_redirects`
把请求 302 到 HK 服务器 `/t5/dl/1.1.0/*`。页面本身不展示 HK 域名。

## 不纳入仓库的内容

- `node_modules/`、`dist/`、`.wrangler/` 构建和缓存目录。
- `functions/login.js`：包含生产 SSO 密钥/密码哈希，属于部署环境配置，不进入公开仓库。
- `cf_pages_token.txt`：Cloudflare API Token，只保存在本机 `E:\Maintainness`。
