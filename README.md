# <img src="JokerIndex/assets/2x/icon.png" width="96" height="96" align="middle" alt=""> 牌搭子 · JokerIndex

给《小丑牌》简体中文玩家的图鉴和随手查词工具。**找一张牌，看它和谁搭；读到陌生词，留在卡面上就能查。**

[**下载 v2.1.2 安装包**](https://github.com/keemonzhou/Balatro-JokerIndex/releases/download/v2.1.2/JokerIndex-2.1.2.zip)　·　[版本记录](https://github.com/keemonzhou/Balatro-JokerIndex/releases)　·　[反馈问题](https://github.com/keemonzhou/Balatro-JokerIndex/issues)

## 安装

需要 [Lovely](https://github.com/ethangreen-dev/lovely-injector) 和 [Steamodded](https://github.com/Steamodded/smods)（≥ 26.829.0）。**不装 Cryptid 也能用。**

1. 退出游戏，解压 `JokerIndex-2.1.2.zip`。把里面的 `JokerIndex` 文件夹放进 `%APPDATA%\Balatro\Mods`。
2. 重启游戏，在模组列表里找到「牌搭子」，打开 **图鉴 → 小丑牌**。

> 从「小丑助手」升级？先把旧版 `JokerIndex` 和独立的 `SelectedTooltipFix` 移到 Mods 目录外，不要同时装两份。

## 找牌，也找搭配

想看自己已经发现了哪些 Cryptid 稀有小丑？**来源、稀有度、发现状态**可以叠加筛选。只有原版小丑时，来源栏会自动收起。

<img src="docs/collection.gif" width="660" alt="选择 Cryptid、稀有、已发现，点开天体仪查看推荐搭配和同类牌。">

**为什么「天体仪」会推荐「四指」？** 天体仪需要你打出指定牌型才能成长。目标是顺子或同花时，四指让你只用四张牌就能凑成。看完搭配返回，筛选条件和页码都还在。

## 看说明，不用先点牌

快速扫过卡牌时，提示照常收起。想多看一眼，就停稳 **0.75 秒**，等绿勾出现再移进说明框。

<img src="docs/guide.gif" width="660" alt="鼠标停在开心小丑上，等圆环变成绿勾，再移到「对子」上展开解释。">

比如「包含对子」也能在两对、葫芦时触发。想知道这两种牌型是什么，还可以顺着解释里的相关词继续查。

## F6 随手查百科

有卡牌提示时，`F6` 优先列出当前说明里的词；平时按它打开目录，再按一次关闭。扩展里的同名词也能分开看，比如「固定」对补充包、消耗牌和优惠券就有不同含义。

<img src="docs/extra.png" width="660" alt="百科中的 Cryptid 扩展页，将三种固定效果分别列出。">

<details>
<summary><strong>调整停留时间，或只开图鉴 / 百科</strong></summary>

在「模组 → 牌搭子 → 设置」里，可选 0.45、0.75 或 1.10 秒。关闭「停留后固定说明」仍能用 `F6`；只想用图鉴，就把百科设为「关闭」。

<img src="docs/options.png" width="600" alt="牌搭子的图鉴、悬停、计时和百科选项。">

</details>

<details>
<summary><strong>未发现和未解锁有什么区别？会改进度吗？</strong></summary>

「未发现」是已解锁但还没遇到的牌；「未解锁」是尚未达到解锁条件的牌。筛选和排序只改变图鉴显示，不改解锁进度或全局牌池。

</details>

<details>
<summary><strong>新装的 MOD 也能识别吗？</strong></summary>

进入主图鉴且有来源信息的小丑会自动参与筛选。搭配推荐主要为原版和 Cryptid 手工整理，并非每张新牌都有推荐。

百科会隐藏未加载模组的专属词条，并读取新模组提供的完整静态短说明。只有名字、缺少数值或来源不明确时，不会猜效果。[查看词条接入示例](JokerIndex/README.md)

</details>
