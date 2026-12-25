# HandyHurtFromCurse

**HandyHurtFromCurse（HHC）** 是《以撒的结合：忏悔+》（Repentance+）的 Lua 模组。

用途让角色能稳定地停在**刺房门**（诅咒房的门）前，方便地持续承受刺门伤害，用于“卖血”或触发受伤类效果。

## 玩家须知

> 你是否还在为一手抖就会因为惯性冲进/出刺房而不能方便的卖血而苦恼呢？现在你只需要在刺房门前/后快速的点一下移动键就可以稳稳的挂在刺房门上！（而不会滑过头）

## 使用方式

1. 进入有刺门的房间，先把房间清空。
2. 朝刺门轻点一下移动键后松开，让角色靠惯性碰到刺门。
3. 刺门伤害发生的瞬间，**不要按住任何移动方向键**。满足条件时，角色会被固定在门前 10 距离处。
4. 不按方向键就会保持固定；按任意移动方向键解除固定。

> 如果受伤瞬间还按着方向键，模组不会触发固定，这是设计好的触发条件。

## 触发条件

固定需要同时满足：

- 当前房间已经清空；
- 本次伤害来自刺门；
- 受伤瞬间没有按住任何移动方向键；
- 角色当前没有被固定。

隐藏房与刺房之间的无刺门不会触发固定。

## 安装

- **Steam 创意工坊**：订阅后在 Mods 菜单启用。
- **手动安装**：将 `HandyHurtFromCurse` 文件夹放到
  `Steam/steamapps/common/The Binding of Isaac Rebirth/mods/` 下，保留 [main.lua](main.lua) 和 [metadata.xml](metadata.xml)，在 Mods 菜单启用。
- 需要 **The Binding of Isaac: Repentance+**。

## 兼容性与限制

- 当前按**单人游戏（玩家 0）**设计；多人模式未验证。
- 只有清空房间后才触发；清房前的刺门伤害不会触发固定。
- 需要刺门伤害真的发生；其他 mod 取消或改写刺门伤害、输入时，行为可能变化。
- 固定期间角色速度会被清零，直到按下移动键或换房。
- 不依赖 REPENTOGON。

## 文件结构

- [main.lua](main.lua)：模组逻辑。
- [metadata.xml](metadata.xml)：模组元数据（名称、版本、可见性、标签；首次上传后由上传器写入创意工坊 ID）。
- [README.md](README.md)：本说明。

## 实现概要

- 进入新房间时扫描所有门，记录 `HHC.curseDoorSlot` / `HHC.curseDoorPos` 数组；隐藏房连接的门不记录。
- `MC_ENTITY_TAKE_DMG` 检测到玩家受到 `DAMAGE_CURSED_DOOR` 伤害，且房间已清、未按移动键、当前未被固定时，设置 `pinPending`。
- `step()` 每帧检查房间是否清空；需要固定时选择最近的刺门，计算门前 10 距离的位置，持续设置角色位置并清零速度。
- 按下移动键或进入新房间时解除固定。

## 链接

- GitHub：<https://github.com/NoaAtJ/HandyHurtFromCurse>
- 作者：NoaAtJ
