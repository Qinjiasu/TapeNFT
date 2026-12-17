# Tape NFT 上架指南

## 1. App Store Connect 标识

| 项目 | 值 |
|---|---|
| App 名称 | Tape NFT |
| 副标题（30 字内） | TapeCode-Test1 只读图鉴 · 双维度稀有度 |
| Bundle ID | `com.qgg.tapenft` |
| SKU | `com-qgg-tapenft` |
| 主要语言 | 简体中文（zh-Hans） |
| 类别 | 参考（主要）/ 财务（次要） |
| 价格 | 免费（无内购） |
| 版权 | © 2026 xiangqin cao |
| 支持网址 | https://qinjiasu.github.io/TapeNFT/support.html |
| 隐私政策 | https://qinjiasu.github.io/TapeNFT/privacy-policy.html |
| 支持邮箱 | gegesuiyuan@gmail.com |

## 2. 商店文案（可直接粘贴）

**描述（中文）**

> 把 7,000 枚 TapeCode-Test1 摊成一本图鉴。
>
> **两条稀有度轴，一起看**
> · 头像五档：独立设计 / 传奇 / 史诗 / 稀有 / 普通
> · 网表五档：神话 / 传说 / 史诗 / 稀有 / 普通
> · 每枚都标出网表份数、NAND 门数、编号与 OpenRarity 排名
>
> **行情一眼扫过**
> · 地板价、在售数、上架率、最高出价，以及两套五档各自的实时地板
> · 编号搜索、六种排序、稀有度与「仅看在售」筛选
>
> **错价捡漏**
> · 普通头像配高档网表、双重稀有、贴地价高 NAND——自动挑出来，还写明理由
>
> **任意钱包，只读持仓**
> · 输入地址即可看它持有哪几枚、按稀有度分层、按同档地板估算总值
> · 只读：不连钱包、不签名、不需要授权，App 里没有任何私钥
>
> **分享**
> · 1080 × 1350 的「属性地板图」与单枚「稀有度纪念卡」，带 @Qgg1688 水印
>
> **它不做什么**
> · 不能买、不能卖、不能连钱包，也没有任何指向市场的外链
> · 没有账号、没有内购、没有统计追踪，持有 NFT 也不解锁任何功能

**关键词（100 字符内）**

```
NFT,图鉴,稀有度,地板价,链上,钱包查询,收藏,X Layer,TapeCode,read-only,atlas,rarity
```

**宣传文本（170 字内）**

```
7,000 枚 TapeCode-Test1 的只读图鉴：两条稀有度轴、实时地板、错价捡漏，还能只读查询任意钱包的持仓。
```

**英文（美国区参考）**

- Name: Tape NFT — Read-only Atlas（30 字符内请用 Tape NFT）
- Subtitle: TapeCode-Test1 rarity atlas
- Description: Seven thousand TapeCode-Test1 avatars as one atlas: both rarity axes, live floors, mispriced picks and a read-only holdings lookup for any wallet. No wallet connection, no orders, no in-app purchase.
- Keywords: nft,atlas,rarity,floor,collection,wallet,lookup

## 3. 审核备注（App Review Information → Notes）

```
Tape NFT is a read-only viewer for a public NFT collection on X Layer.

What it does
- Shows all 7,000 tokens of TapeCode-Test1 with their two rarity axes (avatar art + circuit netlist), current public asks, floors and recent sales.
- Lets the user type any EVM address to read which tokens that address holds, straight from the chain (ownerOf via Multicall3).

What it deliberately does NOT do (compliance with 3.1.1 / 3.1.5)
- No in-app purchase, no subscription, no paid content of any kind. The app is free.
- No "Buy", "Mint" or "Trade" button, and no link to any marketplace, token sale or wallet app.
- No wallet connection: no WalletConnect, no private key, no seed phrase, no signing capability. There is no code path that can send a transaction.
- No tipping, no donations, no unlocks tied to holding a token.
- No third-party dashboard endpoints: market data comes from the public OKX Web3 market API, ownership from the public X Layer RPC.

Demo steps
1. Launch: the Gallery tab loads floors and asks.
2. Tap "Value picks" to filter mispriced listings.
3. Open Portfolio, tap "Example address" and press "Look up" to see a wallet's holdings (read-only).
4. Settings → Share the floor board renders a 1080×1350 image.

Notes on data
- The rarity table and artwork hashes for all 7,000 tokens are bundled at build time from the collection's official tokenURI metadata.
- TapeCode-Test1 is a third-party collection; the app is an unofficial, non-commercial viewer and states that in Settings.
```

## 4. 提审前自检

- [ ] `xcodegen generate` 后 `xcodebuild ... CODE_SIGNING_ALLOWED=NO` 通过（CI 的 `iOS Build` 为绿）。
- [ ] 全仓库搜索 `bidnft` 为空；搜索 `buy` / `mint` / `trade` 只出现在「不做」的说明文字里。
- [ ] 无 `WalletConnect`、`CryptoKit` 签名、`privateKey`、`mnemonic` 等字样。
- [ ] 三页官网 HTTP 200，隐私政策里的数据来源与实际请求一致。
- [ ] App 内不出现「前往购买」类按钮；`@Qgg1688` 入口只指向 X 主页。
- [ ] 截图 6.7" / 6.1"：图鉴首页、错价捡漏、单枚详情、持仓查询、分享图、设置。
- [ ] 年龄分级 4+；无广告标识（IDFA 不打勾）。
