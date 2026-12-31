# 会员卡包 CarteFedelta

意大利超市会员卡本地卡包 iOS App。数据只存手机本地（Documents/loyalty-cards.json），
不联网、无账号、无统计。支持扫码添加（EAN-13/8、Code128/39、QR、PDF417、Aztec、
Data Matrix、ITF-14、UPC-E），结账时显示条码并自动调亮屏幕。
内置意大利常见商店模板（Esselunga、Coop、Conad、Carrefour、Lidl、Eurospin 等），
也可自定义商店名。支持搜索、收藏、编辑、删除、JSON 备份导出/导入。

## 编译 IPA（免费，用 GitHub Actions 云端 Mac）

1. 在 github.com 注册免费账号（已有则跳过）。
2. 新建一个仓库（建议 Private），把本文件夹所有文件上传上去
   （包括 `.github/workflows/build-ipa.yml`）。
3. 打开仓库的 Actions 页，运行 “Build unsigned IPA”
   （push 到 main 也会自动运行）。
4. 运行完成后，在该次运行页面底部 Artifacts 下载 `CarteFedelta-ipa`，
   解压得到 `CarteFedelta.ipa`。

## 用 SideStore 安装

1. 把 `CarteFedelta.ipa` 传到 iPhone（AirDrop / 文件 App / iCloud Drive）。
2. 打开 SideStore → My Apps → 左上角 + → 选择这个 IPA。
3. 用你的 Apple ID 签名安装。免费 Apple ID 签名 7 天过期，
   SideStore 开启自动刷新（保持 VPN/后台刷新）即可续签；
   免费账号同时最多装 3 个自签 App。

## 隐私说明

- App 没有任何网络请求代码，卡号不会离开手机。
- 备份导出是普通 JSON 文件，里面有完整卡号，自己保管好，不要发给别人。
- 网页版也能做成本地存储（数据存浏览器），但网页代码每次打开都从服务器下载，
  服务器或代码被篡改就可能偷数据；原生 App 代码固定、离线运行，更安全。

<!-- rebuild 1798701981 -->

<!-- rebuild 1798703723 -->

<!-- rebuild 1798704921 -->

<!-- rebuild 1798705917 -->
