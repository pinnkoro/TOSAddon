-- オートズーム
function Mini_addons_autozoom_edit(frame, ctrl)
    local value = tonumber(ctrl:GetText())
    if value < 1 or value > 700 then
        local errorMsg =
            g.lang == "Japanese" and "無効な値です。1から700の間で設定してください。" or
                "Invalid value please set between 1 and 700"
        ui.SysMsg(errorMsg)
        ctrl:SetText("336")
        g.settings.auto_zoom.zoom = 336
    else
        if value ~= g.settings.auto_zoom.zoom then
            ui.SysMsg("Auto Zoom setting set to " .. value)
            g.settings.auto_zoom.zoom = value
        end
    end
    Mini_addons_save_settings()
    ctrl:RunUpdateScript("Mini_addons_autozoom", 1.0)
end

function Mini_addons_autozoom(ctrl)
    if g.settings.auto_zoom.use == 1 then
        camera.CustomZoom(tonumber(g.settings.auto_zoom.zoom))
    end
end
-- セパレートバフフレームの周りを綺麗に
-- Keep the previous skin on the box itself. A replacement box has nothing to restore.
local function hide_separated_buff_background(hidden)
    local buff_separatedlist = ui.GetFrame("buff_separatedlist")
    local gbox = buff_separatedlist and GET_CHILD_RECURSIVELY(buff_separatedlist, "gbox")
    if not gbox then
        return
    end
    AUTO_CAST(gbox)
    local key = "MINI_ADDONS_P_PREVIOUS_SKIN"
    if hidden then
        local skin = gbox:GetSkinName()
        if skin and skin ~= "" and string.lower(skin) ~= "none" then
            gbox:SetUserValue(key, skin)
            gbox:SetSkinName("None")
        end
    else
        local previous = gbox:GetUserValue(key)
        if previous and previous ~= "None" and previous ~= "" then
            gbox:SetUserValue(key, "None")
            if string.lower(gbox:GetSkinName() or "") == "none" then
                gbox:SetSkinName(previous)
            end
        end
    end
end

function Mini_addons_buff_separatedlist()
    hide_separated_buff_background(g.settings.separated_buff == 1)
end

-- クポルポーションフレームの移動と非表示
function Mini_addons_cupole_portion_frame_save(cupole_external_addon)
    g.settings.cupole_portion.x = cupole_external_addon:GetX()
    g.settings.cupole_portion.y = cupole_external_addon:GetY()
    Mini_addons_save_settings()
end

-- Equipment may change while the frame is hidden. The client returns zero
-- both for an empty potion slot and when the account is not ready.
local function cupole_can_show_potions()
    local pc = GetMyPCObject()
    if not pc or not GetMyAccountObj(pc) then
        return false
    end
    local equipped = GET_CUPOLE_EQUIP_INFO(pc)
    local index = type(equipped) == "table" and tonumber(equipped[1])
    if not index or index < 0 or index % 1 ~= 0 or not GET_CUPOLE_CLASS_BY_INDEX(index) then
        return false
    end
    local item = GET_CUPOLE_SPECIAL_ITEMS(nil, index)
    return type(item) == "number" and item >= 0
end

local function restore_cupole_visibility(frame)
    if frame and frame:GetUserValue("MINI_ADDONS_P_HIDDEN") == "1" then
        frame:SetUserValue("MINI_ADDONS_P_HIDDEN", "0")
        if frame:IsVisible() == 0 then
            local ok, show = pcall(cupole_can_show_potions)
            if ok and show then
                frame:ShowWindow(1)
            end
        end
    end
end

function Mini_addons_cupole_portion_frame()
    local cupole_external_addon = ui.GetFrame("cupole_external_addon")
    if not cupole_external_addon then
        return
    end
    if g.settings.cupole_portion.x == 0 and g.settings.cupole_portion.y == 0 then
        local cur_x = cupole_external_addon:GetX()
        local cur_y = cupole_external_addon:GetY()
        if g.settings.cupole_portion.def_x ~= cur_x or g.settings.cupole_portion.def_y ~= cur_y then
            g.settings.cupole_portion.def_x = cur_x
            g.settings.cupole_portion.def_y = cur_y
            Mini_addons_save_settings()
        end
    end
    if g.settings.cupole_portion.use == 1 then
        if cupole_external_addon:IsVisible() == 1 then
            cupole_external_addon:SetUserValue("MINI_ADDONS_P_HIDDEN", "1")
            cupole_external_addon:ShowWindow(0)
        end
    else
        if g.settings.cupole_portion.x == 0 and g.settings.cupole_portion.y == 0 then
            cupole_external_addon:SetPos(g.settings.cupole_portion.def_x, g.settings.cupole_portion.def_y)
        else
            cupole_external_addon:SetPos(g.settings.cupole_portion.x, g.settings.cupole_portion.y)
        end
        restore_cupole_visibility(cupole_external_addon)
    end
end
