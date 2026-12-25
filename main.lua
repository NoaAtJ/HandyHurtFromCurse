-- 刺门卖血优化（Curse Door Pin — Self-Damage QoL）
-- 刺门卖血优化（CDP）

CDP = RegisterMod("CDP", 1)

-- ===== 总体变量 =====
CDP.game = Game()              -- 游戏对象
CDP.playernum = 1              -- 当前玩家数量
CDP.player = {Isaac.GetPlayer(0)} -- 当前玩家列表（[1] = 玩家 0，[2] = 玩家 1 ...）
CDP.doorTypes = {}             -- [DoorSlot] = RoomType：当前房间每扇门通向的房间类型
CDP.curseDoorSlot = {}         -- 有刺房门的槽位数组（DoorSlot）
CDP.curseDoorPos = {}          -- 有刺房门的坐标数组（Vector）
CDP.inCurseRoom = false        -- 当前是否在刺房内
CDP.room = nil                 -- 当前房间（进入新房间时更新）
CDP.pinPending = {}            -- [玩家指针哈希] = 是否已满足条件，等待固定
CDP.isPinned = {}              -- [玩家指针哈希] = 当前是否正在固定
CDP.pinPos = {}                -- [玩家指针哈希] = 固定位置（Vector）

-- ===== 函数 =====

-- 判断当前房间里的这扇门是否有刺
function CDP:isSpikedDoor(door, room)
    local roomType = room:GetType()

    -- 隐藏房与刺房相连的门没有刺
    if roomType == RoomType.ROOM_SECRET then
        return false
    end

    -- 刺房内：连向隐藏房的门没有刺，其余都有刺
    if roomType == RoomType.ROOM_CURSE then
        return door.TargetRoomType ~= RoomType.ROOM_SECRET
    end

    -- 其他房间：通向刺房的门有刺
    return door.TargetRoomType == RoomType.ROOM_CURSE
end

-- 扫描当前房间所有门，记录类型，并找出有刺的门
function CDP:scanDoors()
    local room = CDP.room

    CDP.doorTypes = {}
    CDP.curseDoorSlot = {}
    CDP.curseDoorPos = {}

    for slot = 0, DoorSlot.NUM_DOOR_SLOTS - 1 do
        local door = room:GetDoor(slot)
        if door then
            CDP.doorTypes[slot] = door.TargetRoomType
            if CDP:isSpikedDoor(door, room) then
                table.insert(CDP.curseDoorSlot, slot)
                table.insert(CDP.curseDoorPos, room:GetDoorSlotPosition(slot))
            end
        end
    end
end

-- 该玩家是否按住任一移动方向键
function CDP:isMovementKeyPressed(player)
    local controllerIndex = player.ControllerIndex

    return Input.IsActionPressed(ButtonAction.ACTION_LEFT, controllerIndex)
        or Input.IsActionPressed(ButtonAction.ACTION_RIGHT, controllerIndex)
        or Input.IsActionPressed(ButtonAction.ACTION_UP, controllerIndex)
        or Input.IsActionPressed(ButtonAction.ACTION_DOWN, controllerIndex)
end

-- 根据刺门槽位，计算人物要固定在刺门前 10 距离处的位置
function CDP:getPinPosition(slot, doorPos, playerPos)
    local side = slot % 4  -- 0 左 / 1 上 / 2 右 / 3 下（4–7 是同方向第二扇门）

    if side == DoorSlot.LEFT0 then
        -- 刺门在左侧：固定在门的右侧 10 x 距离处，y 不变
        return Vector(doorPos.X + 10, playerPos.Y)
    elseif side == DoorSlot.UP0 then
        -- 刺门在上侧：固定在门的下方 10 y 距离处，x 不变
        return Vector(playerPos.X, doorPos.Y + 10)
    elseif side == DoorSlot.RIGHT0 then
        -- 刺门在右侧：固定在门的左侧 10 x 距离处，y 不变
        return Vector(doorPos.X - 10, playerPos.Y)
    elseif side == DoorSlot.DOWN0 then
        -- 刺门在下侧：固定在门的上方 10 y 距离处，x 不变
        return Vector(playerPos.X, doorPos.Y - 10)
    end

    return nil
end

-- 找离人物最近的刺门（返回数组下标）
function CDP:findNearestSpikedDoor(playerPos)
    local nearestIndex = nil
    local nearestDist = math.huge

    for i = 1, #CDP.curseDoorPos do
        local doorPos = CDP.curseDoorPos[i]
        local dx = doorPos.X - playerPos.X
        local dy = doorPos.Y - playerPos.Y
        local dist = dx * dx + dy * dy

        if dist < nearestDist then
            nearestDist = dist
            nearestIndex = i
        end
    end

    return nearestIndex
end

-- 受伤时判断角色是否已经满足被固定（pin）的条件
function CDP:isReadyToPin(entity, amount, flags, source, countdown)
    local player = entity:ToPlayer()
    if not player then
        return
    end

    if (flags & DamageFlag.DAMAGE_CURSED_DOOR) ~= 0 then
        local playerKey = GetPtrHash(player)

        if CDP.room and CDP.room:IsClear()
            and not CDP:isMovementKeyPressed(player)
            and not CDP.isPinned[playerKey] then
            CDP.pinPending[playerKey] = true
        end
    end
end

-- 进入新房间时刷新房间状态、玩家列表和门数据
function CDP:new_room()
    CDP.playernum = CDP.game:GetNumPlayers()
    CDP.room = CDP.game:GetRoom()

    CDP.inCurseRoom = CDP.room:GetType() == RoomType.ROOM_CURSE
    CDP.pinPending = {}
    CDP.isPinned = {}
    CDP.pinPos = {}

    for i = 1, CDP.playernum do
        CDP.player[i] = Isaac.GetPlayer(i - 1)
    end

    CDP:scanDoors()
end

-- 主函数：每帧执行
function CDP:step()

    --[[调试用]]
    if not CDP.room then
        error("CDP: 房间未识别")
    end
    --]]

    -- 房间没清完就不进行下一步
    if not CDP.room:IsClear() then
        return
    end

    for i = 1, CDP.playernum do
        local pl = CDP.player[i]
        if pl then
            local playerKey = GetPtrHash(pl)

            -- 收到刺门伤害且满足条件：选最近的刺门，算出固定位置
            if CDP.pinPending[playerKey] then
                CDP.pinPending[playerKey] = false

                local nearestIndex = CDP:findNearestSpikedDoor(pl.Position)
                if nearestIndex then
                    local slot = CDP.curseDoorSlot[nearestIndex]
                    local doorPos = CDP.curseDoorPos[nearestIndex]
                    CDP.pinPos[playerKey] = CDP:getPinPosition(slot, doorPos, pl.Position)
                    CDP.isPinned[playerKey] = CDP.pinPos[playerKey] ~= nil
                else
                    CDP.pinPos[playerKey] = nil
                    CDP.isPinned[playerKey] = false
                end
            end

            -- 固定中：按住移动键则解除，否则每帧固定在刺门前
            if CDP.isPinned[playerKey] then
                if CDP:isMovementKeyPressed(pl) then
                    CDP.isPinned[playerKey] = false
                    CDP.pinPos[playerKey] = nil
                elseif CDP.pinPos[playerKey] then
                    pl.Position = CDP.pinPos[playerKey]
                    pl.Velocity = Vector(0, 0)
                end
            end
        end
    end
end

-- ===== 回调注册 =====
CDP:AddCallback(ModCallbacks.MC_POST_NEW_ROOM, CDP.new_room)
CDP:AddCallback(ModCallbacks.MC_USE_CARD, CDP.new_room)
CDP:AddCallback(ModCallbacks.MC_ENTITY_TAKE_DMG, CDP.isReadyToPin)
CDP:AddCallback(ModCallbacks.MC_POST_UPDATE, CDP.step)
