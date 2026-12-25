-- HandyHurtFromCurse
-- 刺房门辅助（HHC）

HHC = RegisterMod("HHC", 1)

-- ===== 总体变量 =====
HHC.doorTypes = {}        -- [DoorSlot] = RoomType：当前房间每扇门通向的房间类型
HHC.curseDoorSlot = nil   -- 有刺房门的槽位（DoorSlot）
HHC.curseDoorPos = nil    -- 有刺房门的坐标（Vector）
HHC.inCurseRoom = false   -- 当前是否在刺房内
HHC.room = nil            -- 当前房间（进入新房间时更新）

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
    HHC.curseDoorSlot = nil
    HHC.curseDoorPos = nil

    for slot = 0, DoorSlot.NUM_DOOR_SLOTS - 1 do
        local door = room:GetDoor(slot)
        if door then
            HHC.doorTypes[slot] = door.TargetRoomType
            if HHC:isSpikedDoor(door, room) then
                HHC.curseDoorSlot = slot
                HHC.curseDoorPos = room:GetDoorSlotPosition(slot)
            end
        end
    end
end

-- 进入新房间时刷新房间状态和门数据
function HHC:new_room()
    HHC.room = Game():GetRoom()

    HHC.inCurseRoom = HHC.room:GetType() == RoomType.ROOM_CURSE
    HHC:scanDoors()
end

-- 主函数：每帧执行
function HHC:step()

    --[[调试用]]
    if not HHC.room then
        error("HHC: 房间未识别")
    end
    --]]

    -- 房间没清完就不进行下一步
    if not HHC.room:IsClear() then
        return
    end

    -- 每帧逻辑直接使用 new_room 扫描好的全局变量：
    -- HHC.room / HHC.doorTypes / HHC.curseDoorSlot / HHC.curseDoorPos / HHC.inCurseRoom
end

-- ===== 回调注册 =====
HHC:AddCallback(ModCallbacks.MC_POST_NEW_ROOM, HHC.new_room)
HHC:AddCallback(ModCallbacks.MC_USE_CARD, HHC.new_room)
HHC:AddCallback(ModCallbacks.MC_POST_UPDATE, HHC.step)
