# 更新日志 · Changelog

本文件记录码头哥 2026 MS 战场版（Az335）的版本变更。
官网：https://www.ttread.cn/

---

## v2026.12.1 — 2026-12-17

上游基线跟进（滚动更新）。

### 上游基线
- AzerothCore (Playerbot): `45aabaa6` (2026-11-30) → `020e207d7` (2026-12-15)
- mod-playerbots: `405f8119` (2026-11-05) → `43b4ac64` (2026-12-15)
- 已按新上游重新移植核心补丁（10 文件 / +44 −14）与 mod-playerbots 补丁（23 文件 / +614 −46），并完成编译、数据库更新与启动验证。

### 数据库
- 本次更新：world 64 条、auth 2 条、characters 2 条、playerbots 40 条 SQL 更新，更新前已做四库全量备份。

### 说明
- mod-playerbots 变基至 `43b4ac64`：WSG 战场与上游大改冲突处采用上游新实现，Matou 的战场僵持、职业撤退、计时日志等独有功能保留。

## v2026.12 — 2026-12-02

上游基线更新 + 模块精简。

### 上游基线
- AzerothCore (Playerbot): `2a2211cd` (2026-10-09) → `45aabaa6` (2026-11-30)
- mod-playerbots: `037c0141` (2026-10-02) → `405f8119` (2026-11-05)
- 已按新上游重新移植核心补丁（10 文件 / +44 −14）与 mod-playerbots 补丁（23 文件 / +633 −47），并完成编译、数据库更新与启动验证。

### 模块调整
- 启用 6 个模块：mod-playerbots、mod-ale、mod-ah-bot、mod-autobalance、mod-transmog、mod-individual-progression
- 停用并从源码树移除 7 个旧模块：mod-challenge-modes、mod-dungeon-clear、mod-improved-bank、mod-item-upgrade、mod-npc-beastmaster、mod-player-bot-level-brackets、mod-random-enchants

### 修复
- `Player::ResummonPetTemporaryUnSummonedIfAny`：允许非召唤法术获得的宠物（`GetLastPetSpell() == 0`）在跨地图后重新召唤，避免战士、圣骑士等职业的驯服宠物在切换地图后丢失。
- `RandomPlayerbotMgr::UpdateAIInternal`：战场队列检查间隔由 35 秒缩短至 5 秒，玩家排队后机器人更快响应。
- mod-ah_bot：`auctionhousebot_professionItems.sql` 改为幂等空操作，避免 CREATE TABLE 导致数据库更新中断。

---

## v2026.10.1 — 2026-10-18

战场战术升级 + 上游精选回搬 + 机器人上下线规则。

### 战场策略

**奥山（AV）五套战术，每队每局随机**

| 战术 | 权重 | 打法 |
|---|---|---|
| `BALANCED` 均衡 | 40% | 分兵推进、偷无防备的塔、最后打将军 |
| `SIEGE` 攻城 | 25% | 墓地 → 开门塔 → 杀敌方指挥官 → 老家 → 将军 |
| `TOWERS` 抢塔 | 15% | 七塔优先，塔 ≥4 才推将军 |
| `OFFENSIVE` 进攻 | 12% | 直冲将军 |
| `DEFENSIVE` 防守 | 8% | 守阵地，被迫才推 |

权重写在 `Playerbots.cpp` 的 `RollAVStrategy()` 里，改那五行即可调整。

同批落地的奥山战术修正：

- 墓地丢失时固定派 `role<3` 回去救（旧条件要求"至少 2 个敌人在场"，而刚被打下的墓地永远不满足，导致墓地无人管）
- 雪落墓地判断从 `OwnerId == TEAM_NEUTRAL` 改为 `OwnerId != team`（旧判断永不成立，两边都没人去抢）
- 偷塔分路：`role<3` 去敌人最多的点拉对线，其余去敌人最少的点绕后偷塔
- 丢墓地回救只对墓地生效，不再把守塔的人抽走

**战歌峡谷 / 阿拉希 / 风暴之眼恢复每局随机策略**

此前这三张图被固定成单一打法（WS 恒进攻、AB 恒均衡、EY 恒打旗），每局都一样。现改为每队每局独立掷骰。

**补搬 4 个上游战场策略修复**

| 战场 | 修复内容 |
|---|---|
| 阿拉希 | 节点过滤把"己方正在攻打的点"当成目标，导致进攻方跳过敌人正在打的点；改为只认敌方进攻 |
| 风暴之眼 | 夺旗手的塔判断用 `bestNodeId != 0`，而恐惧收割者恰好是 0 号点，被判成"没有塔"跑回家；改用 trigger 判断。上游实测胜率 56.4%、每局 +123 分 |
| 风暴之眼 | 路线在基地/桥头/中心交汇，25 码内会随机换路线导致走到路口掉头；改为直冲目标 |
| 战歌峡谷 | 随机点高度无效时回退到原点（位置判断写反）；己方旗手只有 70% 概率被护送，改为全程护送 |
| 冰冬峡谷 | 攻城位 z=24.3 在墙里，改为运行时查地面高度；载具边开边打；载具能真正轰城门；一处联盟守卫判断用错阵营状态 |

> 冰冬峡谷的载具改动涉及 `PlayerbotAI.cpp` 的全局施法逻辑，已加三重护栏（必须在载具里 + 有 siege 坐标 + 技能带 GAMEOBJECT_DAMAGE），场外行为不变。**如遇异常，这是第一优先回滚项。**

### 竞技场

- 开局 8 秒内不允许主动开打（`ARENA_GATHER_DELAY_MS`，在 `BattleGroundTactics.h`）
  改这条是因为原先 10 个机器人会在开局瞬间互殴，真实玩家来不及参与
- 停止"原地抖动"：站位目标原本每次调用都带 `frand()` 抖动，导致移动去重永远判定为"新目标"，机器人每个 tick 被重新指挥；现已加 `moveToArenaSpot()`，已在位置 8 码内就不再指挥
- 竞技队等级统一为 80（见下方"竞技场等级锁"）

> **竞技场这批改动尚未经过实战验证**，等实测反馈再调数值。

### 上游精选回搬（13 条）

从 mod-playerbots 精选回搬，不含破坏性改名、ReactionEngine 与逃跑重写：

| 编号 | 内容 |
|---|---|
| #2891 | 弹药判断 `||` → `&&`（猎人/盗贼/战士此前永远无法使用弹药） |
| #2855 | 战场 PvP 检查 + 释放最近的治疗者 + 不对玩家浪费脱战 CD（其中 51 行故意未搬，上游是删代码，本地已单独修好高度判断） |
| #2850 | 战场队列按队列档位计数 |
| #2896 | spawn id 走内存，不再查 world DB |
| #2811 | 物品 use-after-free 崩溃修复 |
| #2845 | 德鲁伊树形态刷屏修复 |
| #2884 | 坐骑按骑术门控 |
| #2880 | 聊天发信人登出/权限复查 |
| #2859 | 随机战场取实际掷出的地图 |
| #2856 | 冰冬峡谷攻城 |
| #2857 | 战歌峡谷防守策略与旗手护送 |
| #2858 | 阿拉希进攻节点 |
| #2860 | 风暴之眼夺旗手与路口 |

### 机器人上下线规则

- 只有真人排队战场/副本或身处其中时，机器人才拉起舰队；打完全部下线
- 竞技场同理：你排队后机器人按队伍池来填（库中已有 127 支竞技队）
- `RandomBotAutoJoinBG = 0`：机器人不会自己开战场或副本
- `RandomBotJoinBG = 1`：你开了它们才进
- `MinRandomBots = MaxRandomBots = 80`：满员奥山正好 80 人

### 竞技场等级锁（80）

竞技场队列按等级档（BracketID）硬分组，`80-84` 是 74 档、`85-89` 是 75 档，**两档不互通**。原先你 85 级、机器人队长分散在 70-80（跨 4 个档），机器人一个都进不了你的队列。

已统一到 80：

| 位置 | 数量 |
|---|---|
| 竞技队队长 | 127 |
| 竞技队成员 | 382 |

配置锁死（改等级必须两边同时改）：

```ini
# worldserver.conf
MaxPlayerLevel = 80

# playerbots.conf
AiPlayerbot.RandomBotMaxLevel = 80
AiPlayerbot.DisableRandomLevels = 1      # 关闭随机等级，避免生成跨档队长
AiPlayerbot.RandombotStartingLevel = 80  # 新机器人一律 80 级出生
AiPlayerbot.RandomBotFixedLevel = 80     # 冻结等级，不再升级
AiPlayerbot.SyncLevelWithPlayers = 0     # 保持 0，防止真人升 81+ 把机器人拽出档
```

### 核心侧修复

- `Pet::InitTalentForLevel`：只夹取剩余天赋点，不再整只清空并写回 DB
  （此前"已用点数 > 本级允许"会触发 `resetTalents` 全清，宠物天赋永久丢失）
- `Battleground::GetBGCreature`：GUID 为空时不再记 ERROR（元帅查已删 GUID 的红字）
- 7 处 VMAP 高度判断写反（`groundZ == VMAP_INVALID_HEIGHT_VALUE` 改为 `!=`）

### 清理

- 移除 224 个误提交进仓库的 git 元数据备份（13 个模块目录下的 `.git_nested_bak/`）
- 修正官网地址：全站统一为 `https://www.ttread.cn/`，并清掉 `m.` / `bd.` 子站链接

### 已知问题

- **内存基线偏高**：0 机器人时 worldserver 占用约 3.0 GB（此前记录为 1.5~1.9 GB），本机总内存仅 8 GB。怀疑与 #2896（spawn 走内存）相关，尚未归因。奥山满员 80 人时可能重现卡顿
- **竞技场改动未实测**，见上文
- 6 个竞技场大师刷点位置错乱（1 个刷在 map 530 的地下、5 个浮在 map 1 的 Z≈1310），不影响排队机制，仅这 6 个 NPC 看不见

---

## 更早版本

见 Git 历史：`git log --oneline 13a8a8b..main`