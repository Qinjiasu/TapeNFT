# Tape NFT

TapeCode-Test1（X Layer，有效流通 7,000 枚）的**纯只读图鉴与行情看板**：头像与网表双维度五档稀有度、实时地板与在售、错价捡漏、成交动态、任意钱包的只读持仓查询，以及 1080×1350 的分享图。

没有内购、没有钱包连接、没有外链购买、没有链上打赏——这是刻意的产品边界，也是它能过 App Store 3.1.1 / 3.1.5 的原因。

| | |
|---|---|
| Bundle ID | `com.qgg.tapenft` |
| SKU | `com-qgg-tapenft` |
| 显示名称 | Tape NFT |
| 最低系统 | iOS 17.0 |
| Swift | 5.0（Xcode 26 / macos-15 runner，`SWIFT_STRICT_CONCURRENCY: minimal`） |
| 工程生成 | XcodeGen（`project.yml`） |
| Team ID | `A24PNS4YTS` |
| 价格 | 免费，无内购 |
| 支持邮箱 | gegesuiyuan@gmail.com |
| 常驻入口 | `https://x.com/Qgg1688` |
| 官网 | <https://qinjiasu.github.io/TapeNFT/> |

## 合规红线（改代码前先读）

1. **不做**任何「购买 / Mint / Trade / 去市场买」按钮或外链，3.1.1 禁止引导外部购买 NFT。
2. **不接**钱包：没有 WalletConnect、没有私钥/助记词、没有任何签名能力，3.1.5(i) 个人号不能带钱包交互。
3. **不做**链上打赏收款；打赏只留在网页版。
4. **不做**「持有 NFT 解锁功能」的逻辑：所有功能对所有人免费。
5. **不请求**任何第三方看盘站的接口或外链资源（含 `bidnft.top`）：行情只直连 OKX Web3 公开接口，归属只走 X Layer RPC。

## 构建

```bash
brew install xcodegen
cd TapeNFT
xcodegen generate
open TapeNFT.xcodeproj        # Signing & Capabilities 里选 Team A24PNS4YTS
```

静态自检（不需要 Xcode，先跑这两条）：

```bash
python3 ../_checks/swiftcheck.py $(find Sources -name "*.swift")   # tree-sitter 语法：0 错误
python3 scripts/symbol_check.py                                    # 符号 / 本地化键交叉检查
```

纯编译校验（需要 Mac 或 CI，不需要证书）：

```bash
xcodebuild build -project TapeNFT.xcodeproj -scheme TapeNFT \
  -destination generic/platform=iOS -configuration Release \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO
```

## 数据与资源

| 资源 | 内容 | 来源 |
|---|---|---|
| `Resources/rarity.json` | 7,000 枚的 `[id, 头像档, 网表组, 网表编号]` + 网表组 `[份数, NAND, LATCH]` + 持仓快照 | 构建时由官方 `tokenURI` 元数据 + X Layer `ownerOf` 生成 |
| `Resources/artwork.txt` | `id sha256` 每行一条，App 用它拼官方原图地址 | 同上（`tap.image.sha256`） |
| 运行时行情 | 地板、在售、上架率、最高出价、最近成交 | OKX Web3 公开二级市场接口（只读） |
| 运行时归属 | 谁持有哪一枚 | X Layer RPC + Multicall3 `ownerOf` |

重新生成静态表的脚本在 `scripts/`（参考 `scratch-tapenft/` 里的抓取与压缩流程）。

## 目录

```
TapeNFT/
├── project.yml                     XcodeGen 工程定义
├── Sources/
│   ├── TapeNFTApp.swift
│   ├── Models/                     Tier / RarityTable / Market
│   ├── Services/                   OKXClient（行情）、ChainClient（链上）、
│   │                               MarketStore、PortfolioStore、ArtworkLoader
│   ├── Support/                    Theme、ColorHex、Appearance、Formatters
│   └── Views/
│       ├── Gallery/                图鉴首页、筛选项、卡片
│       ├── Detail/                 单枚详情、两张分享海报
│       ├── Activity/               成交 / 最新上架
│       ├── Portfolio/              只读持仓查询
│       ├── Settings/               外观、作者、评分、只读声明
│       └── Common/                 复用组件
├── Resources/                      Info.plist、Assets.xcassets、静态表、双语
└── docs/                           官网 / 隐私政策 / 技术支持（gh-pages 内容）
```

## 发布

- `main` 只放工程源码；`gh-pages` 放 `docs/` 的内容（另带 `.nojekyll`）。
- 官网三页：<https://qinjiasu.github.io/TapeNFT/>、`/privacy-policy.html`、`/support.html`。
- 本仓库不放自己的 CI：签名与上传沿用 `Qinjiasu/ValuesCalc` 的统一打包流水线（目前列表里还没有 TapeNFT，加进去之前请在 Mac 上手动 `xcodebuild` 验证一次）。
