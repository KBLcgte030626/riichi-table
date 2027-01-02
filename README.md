# 雀友日麻 · Riichi Table

> 在《魔兽世界》里和同一小队 / 团队的队友围一桌，打完整的四人对局日本立直麻将（日麻）。支持 **WoW Forever 1.60.1**，也附带正式服 12.x 的 Interface 声明。

[![License: MIT (code)](https://img.shields.io/badge/license-MIT%20(code)-blue.svg)](LICENSE)
[![Version](https://img.shields.io/badge/version-1.1.16-gold.svg)](https://github.com/KBLcgte030626/riichi-table/releases/latest)

**下载：** [CurseForge](https://www.curseforge.com/wow/addons/riichi-table) · [GitHub Releases](https://github.com/KBLcgte030626/riichi-table/releases/latest) · [问题反馈](https://github.com/KBLcgte030626/riichi-table/issues)

![牌桌预览](docs/preview-table.png)

> 说明：本页预览图由插件的真实界面代码在模拟 WoW 环境里离线渲染，**不是游戏内截图**。

## 简介

- **四人对局**：完整日麻规则；136 张牌含 3 张赤五；东风战 / 半庄战；途中流局、流局满贯、多倍役满、连庄、本场、立直供托、头跳与顺位结算。
- **联机**：用 WoW 原生插件消息在大厅组队、邀请、入座、观战；房主权威同步、断线重连、房主掉线自动接管、掉线 / 离开座位电脑托管。无需外部服务器。
- **机器人补位**：人少也能开局。房主在大厅开启「机器人补位」，开局时空位由电脑牌友补齐；其余队友仍可照常加入。
- **单机练习**：无需组队，随时和 3 名电脑牌友打东风战。
- **清楚好读的界面**：大牌面、宝牌角标、大号浮动操作台、5 秒短考 + 本局共享 20 秒长考、仅自己回合显示且最后 3 秒带提示音的左下大号计时与横放侧向牌河、大号鸣牌牌型组合卡；右上角可调界面缩放，玩法页附 **役种一览** 完整牌型图鉴。

## 下载与安装

### 方式一：CurseForge（推荐）

1. 打开 [CurseForge 项目页](https://www.curseforge.com/wow/addons/riichi-table)，下载最新 zip；或在 CurseForge app 中搜索 **Riichi Table**。
2. **WoW Forever 1.60.1** 用户请选择标记为 **WoW Forever 1.60.1** 的文件。
3. 在游戏内输入 `/reload`（或重启客户端），确保角色选择界面「插件」里 **雀友日麻 | Riichi Table** 已启用。
4. 输入 `/mj` 或点击小地图按钮打开界面。

### 方式二：GitHub Releases

1. 到 [Releases](https://github.com/KBLcgte030626/riichi-table/releases/latest) 下载 `RiichiTable-v1.1.16.zip`。
2. 解压到客户端的 `Interface/AddOns/` 目录，使最终路径为：
   `.../Interface/AddOns/RiichiTable/RiichiTable.toc`
   （Forever 客户端一般是 `World of Warcraft/_forever_/Interface/AddOns/`）
3. 重启游戏或在角色选择界面确认插件已启用；进入游戏后 `/mj` 打开。

> 升级时直接覆盖旧版 `RiichiTable/` 文件夹（保留 SavedVariables 即可，窗口位置会被记住）。联机时请所有入座者使用同一版本。

## 功能一览

- **完整役种与计分**：立直、两立直、一发、门前清自摸和、平和、断幺九、一杯口、二杯口、三色同顺、一气通贯、混全带幺九、纯全带幺九、混一色、清一色、混老头、对对和、三暗刻、三杠子、小三元、役牌、七对子，以及国士无双、四暗刻、大三元、字一色、小四喜、大四喜、绿一色、清老头、九莲宝灯、四杠子、天和、地和等役满；宝牌 / 赤宝牌 / 里宝牌 / 岭上 / 海底 / 河底 / 抢杠。符数、满贯至三倍满、累计役满、本场与供托均按规则计算。
- **多倍役满**：大四喜、四暗刻单骑、纯正九莲宝灯、国士无双十三面各计 **双倍役满**；可与其他役满叠加（如大四喜 + 字一色 + 四暗刻单骑 = 5 倍）；累计 13 番以上仍按单倍累计役满。
- **流局满贯（流し満貫）**：荒牌流局时，若某家的弃牌**全部是幺九牌**（数牌 1 / 9 与字牌）且**没有任何一张被他家鸣走**，该家即成立流局满贯（自己的鸣牌、手牌形状与是否听牌都不影响；被吃/碰/明杠过的弃牌会取消资格；途中流局不成立）。采用天凤 / 雀魂式流局清偿：每名成立者按**满贯自摸**收点（子家共 8,000：庄家付 4,000、另两家各付 2,000；庄家共 12,000：三家各付 4,000），多人同时成立时分别计算并相互抵扣；**替代听牌料**，不再结算不听罚符；不计本场棒，也不直接获得立直供托（立直棒保留至下一局）；是否连庄仍按荒牌时庄家是否听牌决定，本场与荒牌规则相同。结算画面会显示「流局满贯」、成立者及各家的「流满」收支。
- **鸣牌与杠**：吃（仅上家）、碰、明杠、暗杠、加杠（可被抢杠）、岭上开花与新宝牌、立直后条件性暗杠。
- **途中流局**：九种九牌（首巡 9 种以上幺九，操作台出现「九种九牌」按钮）、四风连打、四家立直、四杠散了。途中流局不付听牌料、点数不变，庄家连庄且本场 +1，立直供托保留。四杠全由同一人开出时可继续至四杠子；第四杠的岭上自摸 / 荣和优先，第四杠舍牌只可被荣和；若无人荣和则四杠散了。
- **役种一览**：玩法面板底部「役种一览」（或 `/mj yaku`）打开 11 页图鉴，共 41 项，含文字说明、番数 / 副露降番与实际牌张拼出的完整牌型示例（含 15～18 张的杠牌型），支持上一页 / 下一页循环翻页。
- **大号浮动操作台**：自摸、立直 / 取消立直、暗杠、加杠、荣和、碰、明杠、吃、跳过都在手牌上方空白处的操作台里，按钮高 56–64px；1–2 个选择时停在右下空白区不挡牌河，3 个以上自动展开宽台。鸣牌选项直接画出实际牌张组合。
- **牌河顺序（每家视角从左往右）与贴桌心**：每家自己的牌河都从该座位看去的**左→右**依次摆牌，同时保持先贴桌心、再逐行/逐列向自己方向延伸。上家与下家（左、右两侧）仍为**横向 90° 旋转**的侧向牌（每张 37×28；左家顺时针、牌顶朝右，右家逆时针、牌顶朝左，左右镜像），分内外两列、每列最多 6 张，先填靠桌心的内侧列再填外侧列：**上家（左）每列在屏幕上从上往下摆**，第二列顶部对齐（11 张 = 内侧 6 张 + 外侧顶部 5 张）；**下家（右）每列在屏幕上从下往上摆**，第二列底部对齐（11 张 = 内侧 6 张 + 外侧底部 5 张）。自己与对家保持竖向牌面 28×37、每行 7 张：自己每行屏幕左→右；对家面向自己，每行在屏幕上右→左（首张在该行最右），所以两端玩家看自己的牌河也都是左→右。行顺序仍先靠桌心（对家 y230 起逐行向上，自己 y440 起逐行向下）；左右牌河即使只有一列 1～6 张，牌面也仍是横放侧向牌。
- **手牌悬停辅助**：鼠标悬停在自己任意一张手牌上时，**所有牌河与鸣牌（含自己/对手的副露）**中同牌种的其他牌立即加**灰色滤镜**（去色变灰），同花色相邻数牌加**淡黄色滤镜**；离开手牌即恢复。相邻按同花色循环：例如悬停一万 → 所有牌河/鸣牌里的一万变灰，九万与二万变淡黄；悬停九万 → 八万与一万变淡黄。红五与普通五按同牌种处理（4/6 为旁张）；字牌没有数牌旁张，只高亮同字牌。手牌本身、宝牌指示牌与牌河小标记不受滤镜影响。
- **立直后自动摸切（1.1.8 更新）**：立直后每次轮到自己摸牌，先检查是否有**自摸**或**合法暗杠**可选。若两者都没有，立即自动摸切刚摸到的牌，**不再等待短考 / 长考倒计时，也不消耗思考钟**，提示为「立直 · 自动摸切」。若有自摸或合法暗杠可选，则仍需等待并显示短考 / 长考倒计时，提示为「立直 · 超时自动摸切」；自摸与暗杠须自己点按钮，**倒计时到期只会自动摸切刚摸到的牌**，绝不会自动和牌或自动开杠；玩家仍可手点刚摸到的牌立即摸切。
- **清晰牌面**：加粗放大的牌面与宝牌金色「宝」角标；红五同时保留「赤」印。
- **5 秒短考 + 本局共享 20 秒长考**：每次出牌或鸣牌决策先有全新的 5 秒短考；长考 20 秒是**本局总计**，只在超过短考后按实际用时扣减。没用完的额度会带到下一回合 / 下一次鸣牌，前面用掉的时间不会每轮恢复；20 秒用完后，本局后续决策只剩 5 秒短考，直到下一局重新发牌恢复 20 秒。普通出牌超时自动摸切（优先打摸到的牌）；立直后无可选暗杠 / 自摸时立即摸切不等待，有选择时照常走同一短 / 长考时钟，超时仍只摸切刚摸到的牌；鸣牌超时自动跳过。剩余时间**只在对自己有效的决策中显示**（自己的出牌回合或自己的未处理鸣牌响应），位于牌桌左下方的大号计时卡（宽操作台展开时显示在操作台左侧）；电脑或其他玩家的回合、以及没有自己参与响应时完全不显示倒计时，也不播放倒计时提示音。
- **联机防局外信息**：其他玩家遇到吃 / 碰 / 杠 / 荣和选择时，不显示「等待其他玩家 / 等待电脑 / 鸣牌中 / 响应中」，其他人也看不到鸣牌倒计时。联机对局中每次打出牌后先随机等待 1–3 秒再揭晓结果，单看弃牌后的停顿无法判断是否有人可鸣牌；思考钟从揭晓时才开始。（单机练习不加这 1–3 秒等待。）
- **随机种子与发牌**：每场开局用客户端多源熵（高精度时间、系统 / 本地 / 服务器时间、角色 GUID、服务器名、随机数及滚动计数）混合生成 1～2147483646 的新种子；首任庄家与 Fisher–Yates 洗牌均为无偏拒绝采样，不再只用时间或简单取模。种子仍随开局广播，同局客户端可从种子完整复现以校验；受插件环境所限不是 OS 级密码学随机，也不能防止恶意房主。/mj seed 可查看当前牌谱种子。
- **轻木出牌音效**：每次有人打出牌（包括电脑牌友）会播放一声轻木点击声，走客户端音效音量；可在「玩法」底部按钮或 `/mj sound` 开关。 1.1.4 起全部音效基础 +3 dB；1.1.5 又单独把出牌木击声再提高 **+3 dB**（相对源录音共 **+6 dB**，实测平均约 −22.3 dB、峰值约 −1.1 dB；仍受客户端音效滑杆控制）。
- **倒计时最后 3 秒提示音（1.1.8；1.1.9 +6 dB）**：只在**自己的出牌 / 鸣牌决策倒计时**实际截止前最后 3 秒播放：在剩余 3.0 秒、2.0 秒、1.0 秒各响一次（共 3 声），随后的自动摸切 / 跳过或玩家提前操作后停止。以实际截止时间为准（短考 5 秒 + 本次可用长考剩余；长考池用尽则只剩短考 5 秒），所以长考中是在长考剩余最后 3 秒响，不会在短考 5 秒将尽时提前响。1.1.9 把 `countdown_tick.mp3` 提高 **+6 dB**（2.0 倍增益），并以 −0.45 dBFS 为峰值上限限幅防削波（解码实测 RMS 约 −37.1 → −31.4 dBFS，约 +5.7 dB；峰值约 −0.1 dBFS）。走客户端 `SFX` 通道并受总音效开关控制，不受 `/mj voice off` 影响；其他玩家与电脑回合不响。
- **VOICEVOX 日语鸣牌语音**：吃 / 碰 / 杠 / 立直 / 荣和 / 自摸分别播放 **チー / ポン / カン / リーチ / ロン / ツモ** 的日语喊声；内置 8 种声线（爽朗青年、沉稳青年、少年、凛然女声、优雅女声、幽玄少女、温柔女声、元气童声）。**默认「自动」**：读取每个入座角色的 WoW 种族与性别（`UnitRace` / `UnitSex`，只读队伍 / 团队公开信息）来匹配声线，26 个种族的男 / 女映射见 [docs/VOICES.md](docs/VOICES.md)。读不到时（电脑牌友、观察者不在队伍、离线、未知新种族或受限秘密值）回退到按座位轮换：东家玄野、南家めたん、西家朱司、北家そら；也可 `/mj voice ensemble`、`/mj voice 1～8` 或 `/mj voice off` 覆盖。语音是 VOICEVOX 原创合成，**不是暴雪官方配音，也不含任何 WoW 原版语音**。 1.1.4 起全部 48 条语音在生成时统一增加 **+3 dB** 基础增益并做软峰值限制，整体基础音量略提高；`/mj voice test` 可试听。
- **联机全局暂停（1.1.16）**：多人对局中只有房主能看到牌桌右上角的「暂停」按钮；点击后所有客户端立即全局暂停：AI、超时自动出牌、自动摸切、自动切局、倒计时、思考时钟、操作台与手牌点击全部冻结，按钮自动变为金色「恢复」，提示变为「已暂停 · 点击「恢复」继续对局」；其他玩家没有按钮，只显示「已暂停 · 等待房主恢复」。再次点击后恢复，所有截止时间和显示计时按暂停时长顺延（不消耗短考 / 长考，恢复后从原剩余秒数继续）。房主掉线时新宿主会继承暂停并在恢复时通知各家重置显示计时；本地练习没有该按钮（仍用最小化自动暂停）。
- **中央分数统一字号与六位分数（1.1.15）**：四家中央分数统一为 **18px 粗体**：上下横排 FontString 字号 18；左右旋转字形显示为 22×11、从上到下步距 11px（与 18px 横排字高匹配，原来的 26×13 约 21px 偏大已修正），左家 x434、右家 x568。**六位分数完全支持**：正六位（如 123456 / 654321 / 987654 / 250000）在四个座位都完整显示；负六位（-123456，负号+6位共 7 个字形，77px）也放得下，负号在最上方并染红。左右各保留 8 个字形槽。
- **中央上/下家分数旋转竖读（1.1.14）**：中央控制台左侧（上家）与右侧（下家）的整串分数顺时针旋转 90°，按横置字体从上往下读；改用预渲染的 `score_digits.tga` 白色数字图集逐位着色 / 定位，不再依赖 FontString 换行堆叠和自定义字段（真机曾只显示首位“2”）。支持负数（旋转的“-”在最上）、红色负分、当前行动者金色、普通米白；上下家横排分数保持不变。
- **立直宣言牌横摆（1.1.13）**：立直打出的宣言牌在牌河里横放——自己/对家的上下牌河由 22×30 竖牌转成 28×21 横牌（下家顺时针、对家逆时针使用 `tiles_river.tga` 牌库），上家/下家的左右牌河由 37×28 横牌转成 28×37 竖牌，均居中于原牌河槽位并避开立直棒槽；tooltip 标「立直宣言牌」。如果这张宣言牌被其他玩家吃 / 碰 / 杠（`called`），立直者**下一张舍牌也横摆**（`riichiCarry`，tooltip「立直宣言牌（被鸣后的下一张，横摆）」）；再下一张恢复正常，宣言牌未被鸣则下一张也不横摆。横摆只改朝向，不改变牌河读取顺序、悬停高亮、赤 / 宝牌角标或点数。
- **牌桌素材与雀魂式布局（1.1.12）**：使用你提供的绿色牌桌素材（`table_soul.tga` 由 `riichi_table_clean.png` 缩放居中铺陈），旧版纯色底、覆盖式中央面板与大块选手信息框已替换。左上角为宝牌指示牌面板：5 个 3:4 槽位，真实翻开的指示牌自动填入（最多 5 张），未翻开的杠宝牌槽显示橙色牌背；下方是 100 点本场棒与 1000 点供托棒图标及 ×数量。中央控制台显示四家座风（庄家红、当前行动者金色高亮）、四家分数（上下横排、左右竖排数字）、当前局数、余牌、本场与供托。立直时在对应座位的牌河侧槽位摆出 1000 点立直棒并加金色底光（上/下家竖放、对家/自己横放），流局留下的供托棒叠放在下方槽位，数量与 `riichiSticks` 一致。牌河围绕新控制台收拢：上下 22×30 每行 8 张、最多 3 行 24 张；左右仍为 37×28 横放、每列 6 张、最多 4 列 24 张，全部避开立直棒槽位。上/下家横放手牌、对家与两侧副露不换行、听牌面板与悬停提示保持原有功能。
- **听牌番数悬停提示（1.1.10 图形化）**：轮到自己出牌时，把鼠标悬停在自己手牌上，如果打出这张牌就会听牌，会显示「听牌预览」图形卡而不是纯文字提示：每种所听牌都用真实牌面大图列出，并在每张牌下方直接标注该牌的**荣和番数**与**自摸番数**（例如「荣和 4番」「自摸 5番」；役满 / 双倍役满直接标出，无役标「无役」）。1–7 种听牌单行显示，8–13 种自动排成两行（如十三面听牌 7+6），全部完整显示；悬停仍然保留手牌同牌种 / 相邻牌的灰黄高亮。番数按当前手牌、宝牌 / 赤宝牌、已有立直或一发状态计算；若这张牌还能立直，底部注明立直后各 +1 番（首巡未鸣牌为两立直 +2 番，另计一发与里宝牌）；已立直时不会把未翻开的里宝牌提前算进番数并注明「（以上未计里宝牌）」。无役不能和牌的形式听牌不计入「可胡」，也不会显示等待牌、听牌面板或悬停卡；若打出的牌只会留下这种无役听牌，普通提示改为「打出后无役，不能和牌」。
- **对手手牌与副露布局（1.1.10）**：对家（上）的手牌仍是一行竖放的绿色牌背；副露不再接在手牌尾端换行，而是统一放到手牌下方（牌河侧）的一行里，三张五饼等整组与多组副露都在同一行、居中于手牌下方；最多 4 杠 16 张副露会自动紧凑缩放，仍不换行。上家（左）与下家（右）的手牌改为与各自牌河相同的横放牌背（左家顺时针、右家逆时针，使用 `tiles_river.tga`），由原来的 5 列竖牌两行改为单列一行；各家的副露也改用同方向横放牌面，放在手牌靠牌河 / 桌心一侧的单列中（左家在手牌右侧、下家在手牌左侧），与手牌列垂直居中对齐；多处副露同样自动收紧间距 / 尺寸，不换行。14 张庄家手牌也能在单行 / 单列内放下。点击 / 悬停提示与原有牌河高亮保持不变。
- **右下听牌面板**：自己达到听牌后，右下原本放操作台的空白区（没有行动 / 鸣牌按钮占用时）会显示「听牌」面板：用真实牌面列出**所听的全部牌**，右上标注「可胡 N 种」；悬停面板中的牌还能看当前荣和 / 自摸番数。1～8 种排一行；9～13 种自动缩小分两行，连国士十三面也完整显示。右下有操作台时面板暂时让位，操作台关闭后恢复显示。
- **练习模式最小化自动暂停**：单机练习模式**不新增单独暂停按钮**；点击右上角「—」最小化窗口或用 `/mj` 收起后，练习自动暂停：短 / 长考计时、电脑行动、鸣牌倒计时、结算自动推进全部冻结。再次打开窗口（`/mj` 或重新展开）即从**原剩余时间**继续，暂停期间不消耗任何长考池。在线联机房间不受此影响，仍按原规则运行。
- **界面缩放**：右上角 `−` / `UI 100%` / `+` 可 10% 一档调整并保存；点击 `UI%` 恢复 100%；范围 60%～150%，受当前分辨率可容纳上限限制。默认按分辨率自动适配窗口。
- **随时退出**：右上角红钮或结算页「离开牌桌」都会先弹出确认框；联机房主退出会解散，普通玩家退出后座位由电脑托管。

## 快捷操作

| 操作 | 方式 |
| --- | --- |
| 打开 / 收起牌桌 | `/mj` 或 `/riichi`（收起不会暂停牌局） |
| 规则帮助 | `/mj help` 或界面上的「玩法」 |
| 役种一览 | 玩法面板底部「役种一览」或 `/mj yaku` |
| 界面缩放 | 右上角 `−` / `UI%` / `+`；或 `/mj scale 80`～`150`（任意整数百分比）、`/mj scale up` / `down` / `reset` |
| 重置窗口位置 | `/mj reset` |
| 离开房间 | `/mj leave` |
| 打牌音效 | `/mj sound` 开关；`/mj sound on` / `/mj sound off`；`/mj sound test` 试听；也可点「玩法」底部的「音效」按钮 |
| 鸣牌语音 | 默认「自动」按角色种族与性别匹配；点「玩法」底部「语音」按钮循环（自动 → 轮换 → 8 声线 → 关），或 `/mj voice` 查看、`/mj voice auto` 自动、`/mj voice ensemble` 按座位轮换、`/mj voice 1～8` 固定声线、`/mj voice off` 关闭、`/mj voice test` 试听 |
| 出牌 | 轮到你时点击手牌。立直时点击发光的牌；右键任意手牌可取消立直模式 |
| 鸣牌 / 自摸 / 杠 | 点击手牌上方操作台里的大按钮或整张牌型组合卡 |
| 离开当前牌局 | 右上角红钮或结算页「离开牌桌」，再确认 |

## 更多预览

| | |
| --- | --- |
| ![紧凑操作台](docs/preview-action-dock.png) 自摸 / 立直操作台 | ![吃 + 跳过](docs/preview-claim-compact.png) 吃 + 跳过 |
| ![宽操作台](docs/preview-claim.png) 多样鸣牌选项 | ![非鸣牌者视角](docs/preview-privacy-claim.png) 别人的鸣牌窗口（无等待提示 / 倒计时） |
| ![玩法说明](docs/preview-help.png) 玩法说明（含役种一览 / 缩放） | ![立直模式](docs/preview-table-riichi.png) 立直宣言模式 |
| ![役种一览](docs/preview-yaku.png) 役种一览（11 页完整牌型） | ![役种一览役满杠子](docs/preview-yaku-fourkans.png) 役种一览 · 四暗刻 / 四杠子 |
| ![听牌右下等待面板](docs/preview-tenpai.png) 听牌后右下等待牌面与可胡种数 | ![立直自动摸切提示](docs/preview-tenpai-turn.png) 立直回合：自动摸切提示 + 听牌面板 |
| ![十三面听牌双行面板](docs/preview-tenpai-many.png) 最多 13 种听牌：双行紧凑排列 | |
| ![听牌悬停预览卡](docs/preview-tenpai-hover.png) 手牌悬停听牌：真实牌面 + 每张的荣和 / 自摸番数 | ![十三面听牌悬停预览卡](docs/preview-tenpai-hover-many.png) 13 种听牌两行完整显示 |
| ![雀魂式牌桌与立直棒](docs/preview-soul-table.png) 绿色牌桌素材、左上宝牌指示、中央座风点数，立直棒摆在桌面 | ![对手手牌与副露新布局](docs/preview-opponent-hands.png) 上家 / 下家横放单列手牌，对家副露统一在牌河侧单行 |
| ![混合听牌悬停预览](docs/preview-tenpai-hover-mixed.png) 无役 1m 过滤，只留断幺九 4m |
| ![立直宣言牌横摆](docs/preview-riichi-sideways.png) 立直宣言牌横摆；被鸣后下一张舍牌也横摆 | |
| ![六位分数](docs/preview-score-six.png) 六位分数四家完整显示：123456 / 987654 / 250000 / 654321 | |
| ![联机暂停](docs/preview-online-paused.png) 房主暂停后：按钮自动变为「恢复」、操作台隐藏、提示冻结 | |
| ![流局满贯结算](docs/preview-nagashi.png) 流局满贯单人成立：满贯清偿替代听牌料 | ![多家流局满贯](docs/preview-nagashi-multi.png) 庄家与闲家同时流满：分别清算相抵 |

## 当前状态与已知限制

- **验证状态**：规则引擎、联机协议与界面通过离线测试与模拟环境（Lua 5.4 + 模拟 WoW API / 模拟网络），并已在 WoW Forever 1.60.1 客户端中用 DD 安装实际试玩牌桌显示与交互；预览图仍为离线渲染而非实拍，不同分辨率 / UI 缩放 / 字体环境下的细节欢迎在 [Issues](https://github.com/KBLcgte030626/riichi-table/issues) 反馈。
- **联机范围**：插件消息在副本、团队副本、大秘境、PvP 战场等受限场景可能被客户端屏蔽；请在安全的开放世界 / 主城组队。
- **信任联机**：本插件无服务器、房主权威，适合与信任的队友一起玩；完整局面会同步给已入座客户端以支持显示和重连。
- **防局外信息的边界**：1–3 秒随机等待掩盖的是弃牌当下是否有可鸣牌的候选；如果鸣牌窗口开启后有真人思考超过这段时间，牌局仍会等其决定。界面层之外作弊防护不在本插件范围内。
- **规则范围**：已设九种九牌、四风连打、四家立直、四杠散了与天凤式流局满贯（满贯清偿替代听牌料，不计本场 / 不直接发供托，亲家听牌连庄）；双倍役满为大四喜、四暗刻单骑、纯正九莲宝灯、国士无双十三面，多役满按倍率叠加；保留头跳（多家荣和由离放铳者最近者）；开放食断；不设切上满贯（与天凤 / 雀魂常见的无切上规则一致）。完整说明见 `/mj help` 与 [docs/RULES.md](docs/RULES.md)。
- **随机性的边界**：种子来自客户端多源熵并广播给同局客户端，能避免固定时间 / 可预测初始庄家与发牌偏置，但插件环境没有 OS 密码学随机源，也不能防止恶意房主或合谋；种子公开可复现是刻意设计，便于同步与规则校验。
- **缩放验证**：界面缩放已通过模拟 API 测试（按钮 / 命令 / 持久化 / 分辨率上限）；尚未在真实客户端分辨率下实测视觉截断，若遇到可用 `/mj scale 80` 或右上角 `−` 调整并反馈。

## 开发与测试

项目为纯 Lua 插件代码（无外部运行库）。Linux / WSL 下需要 Lua 5.4；生成素材还需要 Python 3 + Pillow / fontTools（详见根目录开发文档 `docs/PUBLISHING.md`）。

```bash
lua tests/core_tests.lua && lua tests/game_tests.lua && lua tests/network_tests.lua && \
lua tests/sound_tests.lua && lua tests/yaku_tests.lua && lua tests/tenpai_tests.lua && lua tests/practice_pause_tests.lua && lua tests/nagashi_tests.lua && \
lua tests/countdown_tick_tests.lua && \
lua tests/boot_mock.lua && lua tests/botfill_tests.lua && lua tests/ui_exit_test.lua && lua tests/ui_botfill_test.lua && \
lua tests/ui_claim_clock_test.lua && lua tests/ui_river_test.lua && lua tests/ui_hover_test.lua && lua tests/ui_tenpai_test.lua && \
lua tests/ui_practice_pause_test.lua && lua tests/ui_nagashi_test.lua && lua tests/ui_flow.lua && lua tests/ui_online_pause_test.lua
```

GitHub Actions 会在 push / PR 时运行完整测试，并在推送 `v*` 标签时自动构建 zip、创建 GitHub Release（配置好 CurseForge 后同时上传）。发布步骤见 `docs/PUBLISHING.md`。

## 许可与致谢

- **代码**：MIT 许可，详见 [LICENSE](LICENSE) 与 [NOTICE.md](NOTICE.md)。
- **牌面 / 牌桌 / 立直棒素材**：由项目作者提供并随插件附带；**不在 MIT 许可范围内**。使用与再分发前请确认素材权利，详见 [NOTICE.md](NOTICE.md)。
- **字体**：RiichiSans 来自 Noto Sans SC（Google / Adobe），按 SIL Open Font License 1.1 修改并改名；许可全文随附 `OFL-NotoSansSC.txt`。
- **其他界面美术**：代码绘制，原创。
- **音效**：`UI Click Soft Wood V04` by [zenosounds](https://freesound.org/people/zenosounds/sounds/885316/)，按 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) 使用；已改名并做响度调整（1.1.4 全部音效 +3 dB；1.1.5 木击声再单独 +3 dB，相对源录音共 +6 dB，重新编码为 MP3），署名、修改说明与许可链接随附于 `Media/Sounds/CREDITS.txt`，不在 MIT 许可内。
- **倒计时提示音**：由项目所有者提供的 `countdown_tick_1s.wav` 转码为 `countdown_tick.mp3`，1.1.9 将 1.1.8 成品提高 **+6 dB** 并限幅到 −0.45 dBFS 防削波后重新编码为 192 kbps MP3（解码实测 RMS 约 +5.7 dB、峰值约 −0.1 dBFS）；不在 MIT 许可内，来源、转码与修改说明见 `Media/Sounds/CREDITS.txt` 与 `NOTICE.md`。
- **鸣牌语音**：用 [VOICEVOX](https://voicevox.hiroshiba.jp/) CORE 0.17.1 与官方语音模型合成（软件/模型本身不随包分发）。声线：玄野武宏、雀松朱司、白上虎太郎、四国めたん、九州そら、中国うさぎ、東北ずん子、ずんだもん。按要求署名 **`VOICEVOX:角色名`**；完整署名、许可链接与条件见 `Media/Sounds/VOICE_CREDITS.txt` 和 `Media/Sounds/VOICEVOX_MODEL_TERMS.txt`，不在 MIT 许可内。按种族 / 性别自动选声线见 [docs/VOICES.md](docs/VOICES.md)，只是原创风格匹配，不是暴雪官方配音。
- 本插件为粉丝作品，与 Blizzard Entertainment 无隶属或背书关系；World of Warcraft 为 Blizzard Entertainment 的商标。

---

## English quick start

**Riichi Table** is a full four-player Japanese riichi mahjong addon for World of Warcraft (WoW Forever 1.60.1; TOC also lists Retail 12.x interfaces). Download the zip from [CurseForge](https://www.curseforge.com/wow/addons/riichi-table) or [GitHub Releases](https://github.com/KBLcgte030626/riichi-table/releases/latest), extract it so that `Interface/AddOns/RiichiTable/RiichiTable.toc` exists, enable the addon, and type `/mj`. Code is MIT; tile/table art is provided by the project owner and is not MIT (see [NOTICE.md](NOTICE.md)); fonts are OFL 1.1. The discard click sound is "UI Click Soft Wood V04" by zenosounds under CC BY 4.0 (attribution in `Media/Sounds/CREDITS.txt`). Japanese call voices (chi/pon/kan/riichi/ron/tsumo) are synthesized with VOICEVOX; required credits for 玄野武宏, 雀松朱司, 白上虎太郎, 四国めたん, 九州そら, 中国うさぎ, 東北ずん子 and ずんだもん, plus terms links, are in `Media/Sounds/VOICE_CREDITS.txt` and `Media/Sounds/VOICEVOX_MODEL_TERMS.txt`. Use `/mj sound` and `/mj voice` (or the help-panel footer buttons) to toggle sounds/voices; `/mj voice test` previews a call. In the default `/mj voice auto` mode the addon reads each seated character's public race and sex (UnitRace/UnitSex for party or raid members) to select a fitting voice from the 26-race style table in `docs/VOICES.md`; it falls back to seat rotation when that info is unavailable. Manual `/mj voice ensemble`, `/mj voice 1`–`8` and `/mj voice off` override it. This is original VOICEVOX style matching, not an official Blizzard race voice. 1.1.0 added multi-source entropy seeding with unbiased shuffle/dealer selection, top-right UI zoom (60–150%, resolution-capped), nine-terminals / four-winds / four-riichi / four-kan abortive draws, double and stacked yakuman, and an 11-page 41-entry illustrated yaku encyclopedia (`/mj yaku` or the 役种一览 help button). 1.1.1 fixes the consideration clock so the 20-second long allowance is a per-hand total shared across a player's turn and call decisions (time used beyond each fresh 5-second short window is deducted; once spent, later decisions have only the 5-second short clock until the next deal). It also moves the enlarged remaining-time display to a prominent lower-left card (and to the left end of the wide dock). 1.1.2 rotates the left/right neighbours' river tiles 90 degrees into landscape orientation (left neighbour clockwise, right neighbour counter-clockwise, inner column first, outer second column bottom-aligned) so side rivers are visibly sideways even with only one column, instead of upright vertical tiles. 1.1.3 makes all four rivers start against the table centre and grow outward (top/bottom first rows now hug the centre console), and adds own-hand hover assistance: hovering a hand tile applies a grey filter to every matching tile in all rivers and exposed melds and a pale-yellow filter to adjacent ranks in the same suit (with 1 and 9 considered adjacent, e.g. hovering 1m greys 1m and highlights 9m + 2m). 1.1.4 raises the base loudness of every bundled sound effect by +3 dB (the wood click is re-mastered with +3 dB gain, and all 48 VOICEVOX call clips are regenerated with a +3 dB master gain stage plus a soft peak limiter); playback still uses the client SFX channel and the existing toggles. 1.1.5 adds another +3 dB to the discard wood click alone (total +6 dB vs the source preview; mean about -22.3 dB, peak -1.1 dB), leaving the voice calls at their +3 dB setting. 1.1.6 adds automatic riichi tsumogiri when the normal short/long consideration deadline expires (tsumo and legal ankan remain manual clicks), per-winning-tile ron/tsumo han previews when hovering a discard that leaves tenpai (without revealing face-down ura dora), a lower-right tenpai wait panel showing the actual wait tile faces in one or two rows, and automatic pause of local practice when the addon window is minimized or hidden (resuming with the remaining time preserved; no separate pause button). 1.1.7 adds nagashi mangan (流局满贯): at an exhaustive draw, a seat whose own discards are all terminals or honours and none were called by another player is paid as a mangan tsumo (dealer 12,000 / non-dealer 8,000; multiple qualifiers settle simultaneously and net against each other). It uses Tenhou/Mahjong Soul draw-style treatment: the payment replaces noten penalties, no honba is added and riichi sticks stay on the table; dealer continuation still follows whether the dealer is actually tenpai. 1.1.8 fixes riichi auto-tsumogiri so that a drawn tile with no legal tsumo or ankan choice is discarded immediately without waiting for or consuming consideration time (turns with tsumo/ankan choices still wait, and timeouts still only discard the drawn tile); adds a one-per-second countdown tick during the final three seconds before the local player's own discard/claim deadline using the supplied countdown_tick_1s.wav transcoded to countdown_tick.mp3 without gain changes; and hides the lower-left short/long countdown entirely during computer or other players' turns and decisions. 1.1.9 raises the countdown_tick.mp3 warning sound by +6 dB versus the 1.1.8 clip (2.0x gain, peak-limited at -0.45 dBFS to avoid clipping; measured decoded RMS about +5.7 dB, peak about -0.1 dBFS) and fixes river reading order so every player reads their own river left-to-right: the left/upstream neighbour (上家) now fills each sideways column top-to-bottom on screen with a top-aligned partial outer column, and the top/opposite player now fills each horizontal row right-to-left on screen, while the right neighbour remains bottom-up and the bottom player remains left-to-right. 1.1.10 turns the tenpai hand-hover tooltip into a rich mouse-transparent card with real wait tile faces (48×64) and each wait's ron/tsumo han labels underneath: one row for 1–7 waits, two rows for 8–13 (7+6 for kokushi 13-sided), with the same action hints, riichi bonus and hidden-ura notes. Preview images are offline simulated UI renders, not in-game screenshots. Full English description and changelog are in [docs/CURSEFORGE.md](docs/CURSEFORGE.md).
