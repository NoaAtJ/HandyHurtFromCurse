-- HandyHurtFromCurse
-- 刺房门辅助（HHC）

HHC = RegisterMod("HHC", 1)

-- ===== 总体变量 =====
HHC.doorTypes = {}        -- [DoorSlot] = RoomType：当前房间每扇门通向的房间类型
HHC.curseDoorSlot = {}    -- 有刺房门的槽位数组（DoorSlot）
HHC.curseDoorPos = {}     -- 有刺房门的坐标数组（Vector）
HHC.inCurseRoom = false   -- 当前是否在刺房内
HHC.room = nil            -- 当前房间（进入新房间时更新）
HHC.pinPending = false     -- 满足条件，等待在 step 中固定
HHC.isPinned = false       -- 当前是否正在固定人物
HHC.pinPos = nil           -- 固定位置（Vector）

-- ===== 函数 =====

-- 判断当前房间里的这扇门是否有刺
function HHC:isSpikedDoor(door, room)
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
function HHC:scanDoors()
    local room = Game():GetRoom()

    HHC.doorTypes = {}
    HHC.curseDoorSlot = {}
    HHC.curseDoorPos = {}

    for slot = 0, DoorSlot.NUM_DOOR_SLOTS - 1 do
        local door = room:GetDoor(slot)
        if door then
            HHC.doorTypes[slot] = door.TargetRoomType
            if HHC:isSpikedDoor(door, room) then
                table.insert(HHC.curseDoorSlot, slot)
                table.insert(HHC.curseDoorPos, room:GetDoorSlotPosition(slot))
            end
        end
    end
end

-- 是否有任一移动方向键被按住
function HHC:isMovementKeyPressed(player)
    local controllerIndexes = { -1, player.ControllerIndex }

    for _, controllerIndex in ipairs(controllerIndexes) do
        if Input.IsActionPressed(ButtonAction.ACTION_LEFT, controllerIndex)
            or Input.IsActionPressed(ButtonAction.ACTION_RIGHT, controllerIndex)
            or Input.IsActionPressed(ButtonAction.ACTION_UP, controllerIndex)
            or Input.IsActionPressed(ButtonAction.ACTION_DOWN, controllerIndex) then
            return true
        end
    end

    return false
end

-- 根据刺门槽位，计算人物要固定在刺门前 10 距离处的位置
function HHC:getPinPosition(slot, doorPos, playerPos)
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
function HHC:findNearestSpikedDoor(playerPos)
    local nearestIndex = nil
    local nearestDist = math.huge

    for i = 1, #HHC.curseDoorPos do
        local doorPos = HHC.curseDoorPos[i]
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
function HHC:isReadyToPin(entity, amount, flags, source, countdown)
    local player = entity:ToPlayer()
    if not player then
        return
    end

    if (flags & DamageFlag.DAMAGE_CURSED_DOOR) ~= 0 then
        if HHC.room and HHC.room:IsClear()
            and not HHC:isMovementKeyPressed(player)
            and not HHC.isPinned then
            HHC.pinPending = true
        end
    end
end

-- 进入新房间时刷新房间状态和门数据
function HHC:new_room()
    HHC.room = Game():GetRoom()

    HHC.inCurseRoom = HHC.room:GetType() == RoomType.ROOM_CURSE
    HHC.pinPending = false
    HHC.isPinned = false
    HHC.pinPos = nil

    HHC:scanDoors()
end

-- 主函数：每帧执行
function HHC:step()

    --[[调试用]]
    if not HHC.room then
        error("HHC: 房间未识别")
    end

   local player = Isaac.GetPlayer(0)
    if not player then
         error("HHC: 人物未识别")
    end
    --]]

    -- 房间没清完就不进行下一步
    if not HHC.room:IsClear() then
        return
    end

    -- 收到刺门伤害且满足条件：选最近的刺门，算出固定位置
    if HHC.pinPending then
        HHC.pinPending = false

        local nearestIndex = HHC:findNearestSpikedDoor(player.Position)
        if nearestIndex then
            local slot = HHC.curseDoorSlot[nearestIndex]
            local doorPos = HHC.curseDoorPos[nearestIndex]
            HHC.pinPos = HHC:getPinPosition(slot, doorPos, player.Position)
            HHC.isPinned = HHC.pinPos ~= nil
        end
    end

    -- 固定中：按住移动键则解除，否则每帧固定在刺门前
    if HHC.isPinned then
        if HHC:isMovementKeyPressed(player) then
            HHC.isPinned = false
            HHC.pinPos = nil
        elseif HHC.pinPos then
            player.Position = HHC.pinPos
            player.Velocity = Vector(0, 0)
        end
    end
end

-- ===== 回调注册 =====
HHC:AddCallback(ModCallbacks.MC_POST_NEW_ROOM, HHC.new_room)
HHC:AddCallback(ModCallbacks.MC_USE_CARD, HHC.new_room)
HHC:AddCallback(ModCallbacks.MC_ENTITY_TAKE_DMG, HHC.isReadyToPin)
HHC:AddCallback(ModCallbacks.MC_POST_UPDATE, HHC.step)
