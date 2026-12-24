-- HandyHurtFromCurse
-- 刺房门辅助（HHC）

HHC = RegisterMod("HHC", 1)

-- ===== 总体变量 =====
HHC.doorTypes = {}        -- [DoorSlot] = RoomType：当前房间每扇门通向的房间类型
HHC.curseDoorSlot = nil   -- 通向刺房的门槽位（DoorSlot）
HHC.curseDoorPos = nil    -- 刺房门坐标（Vector）
HHC.inCurseRoom = false   -- 当前是否在刺房内

-- ===== 函数 =====

-- 扫描当前房间所有门，记录类型，并找出通向刺房的那一扇
function HHC:scanDoors()
    local room = Game():GetRoom()

    HHC.doorTypes = {}
    HHC.curseDoorSlot = nil
    HHC.curseDoorPos = nil

    for slot = 0, DoorSlot.NUM_DOOR_SLOTS - 1 do
        local door = room:GetDoor(slot)
        if door then
            HHC.doorTypes[slot] = door.TargetRoomType
            if door.TargetRoomType == RoomType.ROOM_CURSE then
                HHC.curseDoorSlot = slot
                HHC.curseDoorPos = room:GetDoorSlotPosition(slot)
            end
        end
    end
end

-- 主函数：每帧执行
function HHC:step()
    local room = Game():GetRoom()

    -- 房间没清完就不加载
    if not room:IsClear() then
        return
    end

    if room:GetType() == RoomType.ROOM_CURSE then
        -- 情况一：人在刺房内
        HHC.inCurseRoom = true
        HHC.curseDoorSlot = nil
        HHC.curseDoorPos = nil
    else
        -- 情况二：人在其他房间 → 找通向刺房的门
        HHC.inCurseRoom = false
        HHC:scanDoors()
    end
end

-- ===== 回调注册 =====
HHC:AddCallback(ModCallbacks.MC_POST_UPDATE, HHC.step)
