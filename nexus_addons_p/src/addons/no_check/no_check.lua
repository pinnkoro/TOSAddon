-- no_check ここから
-- 設定画面の項目ごとの ON / OFF。既定値は core/10_registry.lua の data が持つ
-- (キーはそちらと No_check_settings_options の両方に足すこと)。
function No_check_enabled(key)
    return g.settings.no_check.use == 1 and g.settings.no_check[key] == 1
end

function no_check_on_init()
    No_check_inventory_frame_init()
    No_check_shop_hooks()
    g.setup_hook_and_event(g.addon, "BEFORE_APPLIED_YESSCP_OPEN_BASIC_MSG",
        "No_check_BEFORE_APPLIED_YESSCP_OPEN_BASIC_MSG", false)
    g.setup_hook_and_event(g.addon, "CARD_SLOT_EQUIP", "No_check_CARD_SLOT_EQUIP", false)
    g.setup_hook_and_event(g.addon, "EQUIP_CARDSLOT_INFO_OPEN", "No_check_EQUIP_CARDSLOT_INFO_OPEN", false)
    g.setup_hook_and_event(g.addon, "EQUIP_GODDESSCARDSLOT_INFO_OPEN", "No_check_EQUIP_GODDESSCARDSLOT_INFO_OPEN", false)
    g.setup_hook_and_event(g.addon, "GODDESS_MGR_SOCKET_REQ_GEM_REMOVE", "No_check_GODDESS_MGR_SOCKET_REQ_GEM_REMOVE",
        false)
    g.setup_hook_and_event(g.addon, "UNLOCK_TRANSMUTATIONSPREADER_BELONGING_SCROLL_EXEC_ASK_AGAIN",
        "No_check_UNLOCK_TRANSMUTATIONSPREADER_BELONGING_SCROLL_EXEC_ASK_AGAIN", false)
    g.setup_hook_and_event(g.addon, "UNLOCK_ACC_BELONGING_SCROLL_EXEC_ASK_AGAIN",
        "No_check_UNLOCK_ACC_BELONGING_SCROLL_EXEC_ASK_AGAIN", false)
    g.setup_hook_and_event(g.addon, "SELECT_ZONE_MOVE_CHANNEL", "No_check_SELECT_ZONE_MOVE_CHANNEL", false)
    g.setup_hook_and_event(g.addon, "BEFORE_APPLIED_NON_EQUIP_ITEM_OPEN", "No_check_BEFORE_APPLIED_NON_EQUIP_ITEM_OPEN",
        false)
    g.setup_hook_and_event(g.addon, "INVENTORY_CLOSE", "No_check_frame_close", true)
    g.setup_hook_and_event(g.addon, "MORU_LBTN_CLICK", "No_check_MORU_LBTN_CLICK", true)
    if g.get_map_type() == "City" then
        local _nexus_addons_p = ui.GetFrame("_nexus_addons_p")
        _nexus_addons_p:RunUpdateScript("No_check_timer_update", 0.3)
    end
end

function No_check_inventory_frame_init()
    local inventory = ui.GetFrame("inventory")
    local inventory_btns = {"moncard_btn", "helper_btn", "cabinet_btn", "goddess_mgr_btn"}
    if inventory then
        for _, btn_name in ipairs(inventory_btns) do
            local btn = GET_CHILD_RECURSIVELY(inventory, btn_name)
            if btn and btn:IsVisible() == 0 then
                btn:ShowWindow(1)
            end
        end
    end
    if not inventory then
        return
    end
    -- 置き場所はタイトル帯(g.inventory_toolbar_layout が並べる)。
    -- 以前は検索欄の隣(searchGbox の "btn")に置き、検索欄を縮めていた。2026-12-25 の作り直しで
    -- 検索欄が右寄せになり、縮めても左端が動かずボタンが被ったので、検索欄には触らないことにした。
    -- 前の版で縮めた検索欄と、検索欄の隣のボタンは元へ戻す。
    local searchGbox = GET_CHILD_RECURSIVELY(inventory, "searchGbox")
    local searchSkin = GET_CHILD_RECURSIVELY(inventory, "searchSkin")
    if searchGbox and GET_CHILD(searchGbox, "btn") then
        DESTROY_CHILD_BYNAME(searchGbox, "btn")
        if searchSkin then
            searchSkin:Resize(searchSkin:GetOriginalWidth(), searchSkin:GetHeight())
            local m = searchSkin:GetMargin()
            searchSkin:SetMargin(m.left, m.top, m.right, m.bottom)
        end
    end
    if No_check_enabled("inventory_button") then
        local btn = inventory:CreateOrGetControl("button", "no_check_btn", 0, 0, 30, 30)
        AUTO_CAST(btn)
        btn:SetSkinName("test_pvp_btn")
        btn:SetTextTooltip(g.lang == "Japanese" and
                               "{ol}[No Check]{nl}左クリック: アイテム連続フレーム表示{nl}右クリック: ゴミ箱フレーム表示" or
                               "{ol}[No Check]{nl}Left Click: Item continuous frame display{nl}Right Click: Trash frame display")
        btn:SetText("{img equipment_info_btn_mark2 26 26}")
        btn:SetEventScript(ui.LBUTTONUP, "No_check_continuous_use_frame")
        btn:SetEventScript(ui.RBUTTONUP, "No_check_delete_item_frame")
    else
        DESTROY_CHILD_BYNAME(inventory, "no_check_btn")
    end
    g.inventory_toolbar_layout()
end

-- インベントリの右クリック横取り(No_check_inv_rbtn)の掛け外し。
--
-- 2026-12-25 のパッチで素の横取りは「掛けた窓(owner)」付きの PUSH / POP になった
-- (ui.ipf/uiscp/lib_inventory.lua の INVENTORY_PUSH_CUSTOM_RBTNDOWN / INVENTORY_POP_CUSTOM_RBTNDOWN /
--  INVENTORY_GET_ACTIVE_CUSTOM_RBTNDOWN)。owner の窓が見えていなければ死んだ横取りとして無視され、
-- 前に掛かっていた横取りも POP で戻る。旧来の SET は owner を持たないので、こちらの窓
-- (notice_on_pc 由来で、ゲーム側の都合で消されることがある)が消えても掛かったまま残り、
-- **インベントリの右クリックによる品物の使用が丸ごと止まる**。素の lib_inventory.lua の
-- コメントもこの壊れ方を名指ししている。IMC が本家 Nexus Addons 向けに入れた互換処理
-- (ui.ipf/uiscp/addon_compatibility.lua の UI_APPLY_NEXUS_116_COMPATIBILITY)も同じ所を補正している。
-- 旧来のクライアント(PUSH / POP が無い)では従来どおり SET を使う。
function No_check_set_inv_rbtn(owner)
    if owner and type(INVENTORY_PUSH_CUSTOM_RBTNDOWN) == "function" then
        INVENTORY_PUSH_CUSTOM_RBTNDOWN(owner, "No_check_inv_rbtn")
        g.vlog("no_check: 右クリックの横取りを掛けた(PUSH owner=%s)", owner:GetName())
    else
        INVENTORY_SET_CUSTOM_RBTNDOWN("No_check_inv_rbtn")
        g.vlog("no_check: 右クリックの横取りを掛けた(SET)")
    end
end

-- 外すのは**自分の横取りだけ**。素の INVENTORY_SET_CUSTOM_RBTNDOWN('None') で外すと、
-- 倉庫など他の窓が掛けた横取りまで消してしまう。owner が渡せるとき(自分の窓を閉じるとき)は
-- POP で前の横取りへ戻す。**窓を壊す前に呼ぶこと**(前の横取りは owner の窓に控えてある)。
function No_check_clear_inv_rbtn(owner)
    if owner and type(INVENTORY_POP_CUSTOM_RBTNDOWN) == "function" then
        INVENTORY_POP_CUSTOM_RBTNDOWN(owner, "No_check_inv_rbtn")
    elseif type(INVENTORY_CLEAR_CUSTOM_RBTNDOWN) == "function" then
        INVENTORY_CLEAR_CUSTOM_RBTNDOWN("No_check_inv_rbtn")
    else
        INVENTORY_SET_CUSTOM_RBTNDOWN('None')
    end
end

-- 連続使用・ゴミ箱の窓をインベントリの左隣に置く。
-- 以前は画面の右端から 510 の位置に固定していたが、2026-12-25 の作り直しでインベントリの幅が
-- 広がり(Another Inventory でも同じ幅)、窓がインベントリに重なるようになった。幅は実物から取る。
-- インベントリは開くときに右から滑り込むので、途中の GetX ではなく右端に寄った後の位置も見る
-- (cc_helper_status.lua の Cc_helper_status_place と同じ考え方)。
function No_check_place_beside_inventory(frame, y)
    local screen_w = ui.GetClientInitialWidth()
    local right = screen_w - 510
    local inventory = ui.GetFrame("inventory")
    if inventory and inventory:IsVisible() == 1 then
        right = math.min(inventory:GetX(), screen_w - inventory:GetWidth())
    end
    local x = math.max(right - frame:GetWidth() - 10, 0)
    frame:SetGravity(ui.LEFT, ui.TOP)
    frame:SetMargin(0, 0, 0, 0)
    frame:SetPos(x, y)
    g.vlog("no_check: %s をインベントリの左隣へ: x=%d y=%d (inventory 左端=%d 画面幅=%d)", frame:GetName(), x, y,
        right, screen_w)
end

-- アイテム連続使用
function No_check_continuous_use_frame(frame, ctrl, str, num)
    local inventory = ui.GetFrame("inventory")
    local no_check_use = ui.CreateNewFrame("notice_on_pc", addon_name_lower .. "no_check_use", 0, 0, 0, 0)
    AUTO_CAST(no_check_use)
    g.block_click_through(no_check_use)
    no_check_use:SetSkinName("test_win_lastpopup")
    no_check_use:Resize(300, 300)
    No_check_place_beside_inventory(no_check_use, 300)
    no_check_use:RemoveAllChild()
    no_check_use:ShowWindow(1)
    -- ESC は × ボタンと同じ閉じ方にする(インベントリの右クリック割り当ても戻す)。
    local use_name = addon_name_lower .. "no_check_use"
    g.esc_register(use_name, function()
        local frame = ui.GetFrame(use_name)
        if frame then
            No_check_frame_close(frame, nil)
        end
    end)
    local item_slot = no_check_use:CreateOrGetControl('slot', 'item_slot', 115, 100, 70, 70)
    AUTO_CAST(item_slot)
    item_slot:SetSkinName("slot")
    No_check_set_inv_rbtn(no_check_use)
    item_slot:SetEventScript(ui.RBUTTONUP, "No_check_use_icon_clear")
    local notice = no_check_use:CreateOrGetControl('richtext', 'notice', 30, 180, 0, 0)
    AUTO_CAST(notice)
    notice:SetText(g.lang == "Japanese" and "{ol}{s20}アイテムを連続使用します" or
                       "{ol}{s18}Use the item continuously")
    local continuous_use = no_check_use:CreateOrGetControl('button', 'continuous_use', 40, 220, 100, 50)
    AUTO_CAST(continuous_use)
    continuous_use:SetSkinName("test_red_button")
    continuous_use:SetText(g.lang == "Japanese" and "{ol}{s16}連続使用" or "{ol}{s16}Continu")
    continuous_use:SetEventScript(ui.LBUTTONUP, "No_check_continuous_use")
    local cancel = no_check_use:CreateOrGetControl('button', 'cancel', 155, 220, 100, 50)
    AUTO_CAST(cancel)
    cancel:SetSkinName("test_gray_button")
    cancel:SetText(g.lang == "Japanese" and "{ol}{s16}キャンセル" or "{ol}{s16}Cancel")
    cancel:SetEventScript(ui.LBUTTONUP, "No_check_frame_close")
end

function No_check_use_icon_clear(no_check_use, item_slot)
    CLEAR_SLOT_ITEM_INFO(item_slot)
end

function No_check_continuous_use(no_check_use, ctrl, str, num)
    local item_slot = GET_CHILD(no_check_use, "item_slot")
    AUTO_CAST(item_slot)
    local clsid = item_slot:GetUserIValue("CLASS_ID")
    if clsid == 0 then
        return
    end
    local inv_item = session.GetInvItemByType(clsid)
    if inv_item then
        no_check_use:SetUserValue("PREV_COUNT", -1)
        no_check_use:RunUpdateScript("No_check_icontinuous_use_result", 0.5)
    end
end

function No_check_icontinuous_use_result(no_check_use)
    local item_slot = GET_CHILD(no_check_use, "item_slot")
    AUTO_CAST(item_slot)
    local clsid = item_slot:GetUserIValue("CLASS_ID")
    local inv_item = session.GetInvItemByType(clsid)
    if inv_item then
        local current_count = inv_item.count
        local prev_count = no_check_use:GetUserIValue("PREV_COUNT")
        if prev_count ~= -1 and current_count == prev_count then
            No_check_use_icon_clear(no_check_use, item_slot)
            return 0 -- スクリプト停止
        end
        no_check_use:SetUserValue("PREV_COUNT", current_count)
        INV_ICON_USE(inv_item)
        local item_cls = GetClassByType("Item", clsid)
        SET_SLOT_ITEM_CLS(item_slot, item_cls)
        SET_SLOT_ITEM_TEXT(item_slot, inv_item, item_cls)
        return 1
    else
        No_check_use_icon_clear(no_check_use, item_slot)
    end
end
-- ゴミ箱フレーム
function No_check_delete_item_frame()
    local no_check_delete = ui.CreateNewFrame("notice_on_pc", addon_name_lower .. "no_check_delete", 0, 0, 10, 10)
    AUTO_CAST(no_check_delete)
    g.block_click_through(no_check_delete)
    no_check_delete:SetSkinName("test_frame_low")
    no_check_delete:SetLayerLevel(100)
    no_check_delete:Resize(300, 698)
    No_check_place_beside_inventory(no_check_delete, 100)
    no_check_delete:RemoveAllChild()
    local title = no_check_delete:CreateOrGetControl('richtext', 'title', 10, 15, 0, 0)
    AUTO_CAST(title)
    title:SetText(g.lang == "Japanese" and "{ol}{s18}ゴミ箱スロット" or "{ol}{s18}Discard item Slots")
    local close = no_check_delete:CreateOrGetControl("button", "close", 0, 0, 25, 25)
    AUTO_CAST(close)
    close:SetImage("testclose_button")
    close:SetGravity(ui.RIGHT, ui.TOP)
    close:SetEventScript(ui.LBUTTONUP, "No_check_frame_close")
    close:SetEventScriptArgString(ui.LBUTTONUP, "true")
    local delete_gb = no_check_delete:CreateOrGetControl("groupbox", "delete_gb", 10, 40, 380, 380)
    AUTO_CAST(delete_gb)
    delete_gb:SetSkinName("test_frame_midle_light")
    delete_gb:Resize(280, 600)
    no_check_delete:ShowWindow(1)
    local delete_name = addon_name_lower .. "no_check_delete"
    g.esc_register(delete_name, function()
        local frame = ui.GetFrame(delete_name)
        if frame then
            No_check_frame_close(frame, nil)
        end
    end)
    local delete_slotset = delete_gb:CreateOrGetControl('slotset', 'delete_slotset', 0, 0, 0, 0)
    AUTO_CAST(delete_slotset)
    delete_slotset:SetSlotSize(40, 40)
    delete_slotset:EnablePop(0)
    delete_slotset:EnableDrag(1)
    delete_slotset:EnableDrop(1)
    delete_slotset:SetColRow(7, 15)
    delete_slotset:SetSpc(0, 0)
    delete_slotset:SetSkinName('slot')
    delete_slotset:CreateSlots()
    local slot_count = delete_slotset:GetSlotCount()
    local go_func = no_check_delete:CreateOrGetControl("button", "go_func", 0, 0, 100, 43)
    AUTO_CAST(go_func)
    go_func:SetText(g.lang == "Japanese" and "{ol}{s16}スタート" or "{ol}{s16}START")
    go_func:SetMargin(190, 645, 100, 0)
    go_func:SetSkinName("test_red_button")
    go_func:SetEventScript(ui.LBUTTONUP, "No_check_delete_item_msgbox")
    local stop_func = no_check_delete:CreateOrGetControl("button", "stop_func", 0, 0, 100, 43)
    AUTO_CAST(stop_func)
    stop_func:SetText(g.lang == "Japanese" and "{ol}{s16}ストップ" or "{ol}{s16}STOP")
    stop_func:SetMargin(10, 645, 100, 0)
    stop_func:SetSkinName("test_gray_button")
    stop_func:SetEventScript(ui.LBUTTONUP, "No_check_frame_close")
    No_check_set_inv_rbtn(no_check_delete)
    g.no_check_iesids = {}
end

function No_check_delete_item_clear(parent, slot, iesid, num)
    CLEAR_SLOT_ITEM_INFO(slot)
    slot:SetSkinName('slot')
    slot:SetUserValue("DELETE_IDSID", "None")
    slot:SetUserValue("DELETE_NAME", "None")
    slot:SetUserValue("DELETE_COUNT", 0)
    g.no_check_iesids[iesid] = nil
    local inventory = ui.GetFrame("inventory")
    local inv_slot = INV_GET_SLOT_BY_ITEMGUID(iesid)
    if inv_slot then
        AUTO_CAST(inv_slot)
        inv_slot:Select(0)
        inv_slot:RunUpdateScript("No_check_inv_invalidate", 0.1)
        inv_slot:Invalidate()
    end
end

function No_check_delete_check(iesid, cls_id)
    if GetCraftState() == 1 then
        return false
    end
    if true == BEING_TRADING_STATE() then
        return false
    end
    local inventory = ui.GetFrame("inventory")
    local inv_item = session.GetInvItemByGuid(iesid)
    if not inv_item then
        return false
    end
    if true == inv_item.isLockState or true == IS_TEMP_LOCK(inventory, inv_item) then
        ui.SysMsg(ClMsg("MaterialItemIsLock"))
        return false
    end
    local item_cls = GetClassByType("Item", cls_id)
    if not item_cls then
        return false
    end
    local item_prop = geItemTable.IsDestroyable(cls_id)
    if item_cls.Destroyable == 'NO' or item_prop == false then
        local item_obj = GetIES(inv_item:GetObject())
        if item_obj.ItemLifeTimeOver == 0 then
            ui.AlarmMsg("ItemIsNotDestroy")
            return false
        end
    end
    return true
end

function No_check_delete_item_msgbox()
    local yes_scp = string.format("No_check_delete_item_reserve()")
    local msg = g.lang == "Japanese" and
                    "{ol}{#FF0000}本当にゴミ捨てを開始しますか？{nl}(リカバリーサービス対象外かも)" or
                    "{ol}{#FF0000}Are you sure you want to start trashing?{nl}(might not be covered by the{nl} recovery service)"
    ui.MsgBox(msg, yes_scp, "None")
end

function No_check_delete_item_reserve()
    local no_check_delete = ui.GetFrame(addon_name_lower .. "no_check_delete")
    No_check_delete_item(no_check_delete)
    no_check_delete:RunUpdateScript("No_check_delete_item", 0.5)
end

function No_check_delete_item(no_check_delete)
    if no_check_delete and no_check_delete:IsVisible() == 0 then
        return 0
    end
    local delete_slotset = GET_CHILD_RECURSIVELY(no_check_delete, "delete_slotset")
    AUTO_CAST(delete_slotset)
    local slot_count = delete_slotset:GetSlotCount()
    for i = 1, slot_count do
        local slot = GET_CHILD(delete_slotset, "slot" .. i)
        AUTO_CAST(slot)
        local icon = slot:GetIcon()
        if icon then
            local iesid = slot:GetUserValue("DELETE_IDSID")
            local name = slot:GetUserValue("DELETE_NAME")
            local count = slot:GetUserIValue("DELETE_COUNT")
            local trans_name = dic.getTranslatedStr(name)
            No_check_delete_item_execute(slot, iesid, trans_name, count)
            return 1
        end
    end
    No_check_frame_close(no_check_delete, delete_slotset)
    return 0
end

function No_check_delete_item_execute(slot, iesid, trans_name, count)
    IMC_LOG("INFO_NORMAL", "EXEC_DELETE_ITEMDROP")
    local pc = GetMyPCObject()
    local msg = g.lang == "Japanese" and "{ol}{#FFFF00}[" .. trans_name .. "]{/}{ol}{#FFFFFF}を" .. "{ol}{#FFFF00}[" ..
                    count .. "個]{/}" .. "{ol}{#FFFFFF}捨てました" or "{ol}{#FFFFFF}Discarded {/}" ..
                    "{ol}{#FFFF00}[" .. count .. "]{ol}{#FFFFFF} piece " .. "{ol}{#FFFF00}[" .. trans_name .. "]{/}"
    imcAddOn.BroadMsg("NOTICE_Dm_!", msg, 0.4)
    item.DropDelete(iesid, count)
    No_check_delete_item_clear(nil, slot, iesid, nil)
end
-- 連続使用とゴミ捨ての共通。インベントリマウス制御
function No_check_inv_rbtn(item_obj, slot)
    -- こちらの窓がどちらも出ていなければ、掛け残った横取り。外したうえで false を返し、
    -- 素の通常の右クリック使用へ流す(新しい素は false を「自分の扱う品物ではない」と読む。
    -- inventory.lua の INVENTORY_RBDC_ITEMUSE)。旧来の素は戻り値を見ないので害は無い。
    local use_frame = ui.GetFrame(addon_name_lower .. "no_check_use")
    local delete_frame = ui.GetFrame(addon_name_lower .. "no_check_delete")
    if not (use_frame and use_frame:IsVisible() == 1) and not (delete_frame and delete_frame:IsVisible() == 1) then
        g.vlog("{#FF6347}no_check: 窓が無いのに右クリックの横取りが残っていたので外した{/}")
        No_check_clear_inv_rbtn(nil)
        return false
    end
    local icon = slot:GetIcon()
    local icon_info = icon:GetInfo()
    local no_check_use = ui.GetFrame(addon_name_lower .. "no_check_use")
    if no_check_use and no_check_use:IsVisible() == 1 then
        local clsid = icon_info.type
        local inv_item = session.GetInvItemByType(clsid)
        local item_slot = GET_CHILD(no_check_use, "item_slot")
        local item_cls = GetClassByType("Item", clsid)
        item_slot:SetUserValue("CLASS_ID", clsid)
        SET_SLOT_ITEM_CLS(item_slot, item_cls)
        SET_SLOT_ITEM_TEXT(item_slot, inv_item, item_cls)
        return
    end
    local no_check_delete = ui.GetFrame(addon_name_lower .. "no_check_delete")
    if no_check_delete and no_check_delete:IsVisible() == 1 then
        AUTO_CAST(no_check_delete)
        local iesid = icon_info:GetIESID()
        local inv_item = session.GetInvItemByGuid(iesid)
        local item_obj = GetIES(inv_item:GetObject())
        if g.no_check_iesids[iesid] then
            local msg = g.lang == "Japanese" and "{ol}既に登録されています" or "{ol}Already registered"
            ui.SysMsg(msg)
            return
        end
        if not No_check_delete_check(iesid, item_obj.ClassID) then
            return
        end
        local delete_slotset = GET_CHILD_RECURSIVELY(no_check_delete, "delete_slotset")
        AUTO_CAST(delete_slotset)
        local slot_count = delete_slotset:GetSlotCount()
        for i = 1, slot_count do
            local slot = GET_CHILD(delete_slotset, "slot" .. i)
            AUTO_CAST(slot)
            local icon = slot:GetIcon()
            if not icon then
                icon = CreateIcon(slot)
                slot:SetUserValue("DELETE_IDSID", iesid)
                slot:SetUserValue("DELETE_NAME", item_obj.Name)
                slot:SetUserValue("DELETE_COUNT", inv_item.count)
                g.no_check_iesids[iesid] = true
                SET_SLOT_ITEM_CLS(slot, item_obj)
                SET_SLOT_ITEM_TEXT(slot, inv_item, item_obj)
                SET_SLOT_STYLESET(slot, item_obj)
                SET_SLOT_IESID(slot, iesid)
                SET_SLOT_ICOR_CATEGORY(slot, item_obj)
                icon:SetTooltipArg("None", 0, iesid)
                SET_ITEM_TOOLTIP_TYPE(icon, item_obj.ClassID, item_obj, "None")
                SET_SLOT_ICOR_CATEGORY(slot, item_obj)
                slot:SetEventScript(ui.RBUTTONUP, "No_check_delete_item_clear")
                slot:SetEventScriptArgString(ui.RBUTTONUP, iesid)
                local inventory = ui.GetFrame("inventory")
                local inv_slot = INV_GET_SLOT_BY_ITEMGUID(iesid)
                if inv_slot then
                    AUTO_CAST(inv_slot)
                    inv_slot:SetSelectedImage('socket_slot_check')
                    inv_slot:Select(1)
                    inv_slot:RunUpdateScript("No_check_inv_invalidate", 0.1)
                    inv_slot:Invalidate()
                end
                return
            end
        end
    end
end

function No_check_frame_close(frame, ctrl)
    if frame:GetName() ~= "_nexus_addons_p" then
        -- ボタン / ESC から: 自分の窓。POP で前の横取りへ戻してから壊す(順番が逆だと控えが消える)
        No_check_clear_inv_rbtn(frame)
        ui.DestroyFrame(frame:GetName())
    else
        -- INVENTORY_CLOSE の購読から: 素の INVENTORY_CLOSE が自分で横取りを外しているので、
        -- こちらは自分の横取りが残っていれば外すだけにする(他の窓の横取りは触らない)。
        -- 開いていた自分の窓はインベントリと一緒に畳む。
        No_check_clear_inv_rbtn(nil)
        for _, suffix in ipairs({"no_check_use", "no_check_delete"}) do
            if ui.GetFrame(addon_name_lower .. suffix) then
                ui.DestroyFrame(addon_name_lower .. suffix)
            end
        end
    end
    INVENTORY_CLEAR_SELECT(nil)
    -- この関数は 2 通りの呼ばれ方をする。
    --   * ボタン       … (frame, コントロール)
    --   * INVENTORY_CLOSE の購読 … (frame, メッセージ名の文字列, str, num)
    -- 後者で ctrl:GetName() を呼ぶと "attempt to call a nil value (method 'GetName')" で
    -- 落ちる(実機の verbose_log で確認。インベントリを閉じるたびに出ていた)。
    -- ボタン経由のときだけ名前を見る。
    --
    -- 判定は「既知の壊れ方(= 文字列)を外す」側で書くこと。type(ctrl) == "userdata" と
    -- 書くと、コントロールの実体が userdata でなくなった途端に**何も出さずに黙る**ため、
    -- 退行しても気付けない(この向きの想定はリポジトリ内に裏付けが無い)。
    -- 呼べるかどうかは pcall で確かめ、呼べなかったときはログに残す。
    if ctrl ~= nil and type(ctrl) ~= "string" then
        local ok, name = pcall(function()
            return ctrl:GetName()
        end)
        if ok then
            if name == "delete_slotset" then
                ui.SysMsg("{ol}[No Check]End of Operation")
            end
        else
            g.vlog("{#FF6347}No_check_frame_close: ctrl:GetName() を呼べなかった{/} type=%s", type(ctrl))
        end
    end
end

function No_check_inv_invalidate(inv_slot)
    inv_slot:Invalidate()
end
-- 欠片アイテム他使用時のメッセージボックス非表示
function No_check_BEFORE_APPLIED_YESSCP_OPEN_BASIC_MSG(my_frame, my_msg)
    local inv_item = g.get_event_args(my_msg)
    if No_check_enabled("skip_item_use") then
        if not inv_item then
            return
        end
        local item_obj = GetIES(inv_item:GetObject())
        if not item_obj then
            return
        end
        local inventory = ui.GetFrame("inventory")
        -- 2026-12-25 のパッチで素の REQUEST_SUMMON_BOSS_TX は品物の GUID を引数で受けるようになった
        -- (inventory.lua。素の呼び出し元は INV_ITEM_YES_SCP で "REQUEST_SUMMON_BOSS_TX('<guid>')" を組む)。
        -- 引数なしだと session.GetInvItemByGuid(nil) で何もせず帰る。旧来のクライアントは
        -- REQ_USE_ITEM_GUID を読むので、そちらも残す(余った引数は捨てられるだけ)。
        inventory:SetUserValue("REQ_USE_ITEM_GUID", inv_item:GetIESID())
        g.vlog("no_check: REQUEST_SUMMON_BOSS_TX guid=%s", tostring(inv_item:GetIESID()))
        REQUEST_SUMMON_BOSS_TX(inv_item:GetIESID())
    else
        g.FUNCS["BEFORE_APPLIED_YESSCP_OPEN_BASIC_MSG"](inv_item)
    end
end
-- レジェンドカード装着時のメッセージボックス非表示
function No_check_CARD_SLOT_EQUIP(my_frame, my_msg)
    local slot, item, group_name_str = g.get_event_args(my_msg)
    if No_check_enabled("skip_card_equip") then
        local item_obj = GetIES(item:GetObject())
        if item_obj.GroupName == "Card" then
            local slot_index = CARD_SLOT_GET_SLOT_INDEX(group_name_str, slot:GetSlotIndex())
            local card_info = equipcard.GetCardInfo(slot_index + 1)
            if card_info then
                ui.SysMsg(ClMsg("AlreadyEquippedThatCardSlot"))
                return
            end
            if item.isLockState == true then
                ui.SysMsg(ClMsg("MaterialItemIsLock"))
                return
            end
            local item_guid = item:GetIESID()
            local inventory = ui.GetFrame("inventory")
            inventory:SetUserValue("EQUIP_CARD_GUID", item_guid)
            inventory:SetUserValue("EQUIP_CARD_SLOTINDEX", slot_index)
            local pc_etc = GetMyEtcObject()
            if pc_etc.IS_LEGEND_CARD_OPEN ~= 1 and group_name_str == 'LEG' then
                ui.SysMsg(ClMsg("LegendCard_Slot_NotOpen"))
                return
            end
            REQUEST_EQUIP_CARD_TX()
        end
    else
        g.FUNCS["CARD_SLOT_EQUIP"](slot, item, group_name_str)
    end
end
-- レジェンドカード脱着時
function No_check_EQUIP_CARDSLOT_INFO_OPEN(my_frame, my_msg)
    local slot_index = g.get_event_args(my_msg)
    if No_check_enabled("skip_card_remove") then
        slot_index = slot_index .. " 1"
        pc.ReqExecuteTx_NumArgs("SCR_TX_UNEQUIP_CARD_SLOT", slot_index)
    else
        g.FUNCS["EQUIP_CARDSLOT_INFO_OPEN"](slot_index)
    end
end
-- ゴッデスカード脱着時
function No_check_EQUIP_GODDESSCARDSLOT_INFO_OPEN(my_frame, my_msg)
    local slot_index = g.get_event_args(my_msg)
    if No_check_enabled("skip_card_remove") then
        slot_index = slot_index .. " 1"
        pc.ReqExecuteTx_NumArgs("SCR_TX_UNEQUIP_CARD_SLOT", slot_index)
    else
        g.FUNCS["EQUIP_GODDESSCARDSLOT_INFO_OPEN"](slot_index)
    end
end
-- エーテルジェム着脱時のメッセージ非表示
function No_check_GODDESS_MGR_SOCKET_REQ_GEM_REMOVE(my_frame, my_msg)
    local parent, btn = g.get_event_args(my_msg)
    if No_check_enabled("skip_gem_remove") then
        local frame = parent:GetTopParentFrame()
        local slot = GET_CHILD_RECURSIVELY(frame, 'socket_slot')
        local guid = slot:GetUserValue('ITEM_GUID')
        if guid ~= 'None' then
            local index = parent:GetUserValue('SLOT_INDEX')
            local inv_item = session.GetInvItemByGuid(guid)
            if not inv_item then
                return
            end
            local item_obj = GetIES(inv_item:GetObject())
            local item_name = dic.getTranslatedStr(TryGetProp(item_obj, 'Name', 'None'))
            local gem_id = inv_item:GetEquipGemID(index)
            local gem_cls = GetClassByType('Item', gem_id)
            local gem_numarg1 = TryGetProp(gem_cls, 'NumberArg1', 0)
            local price = gem_numarg1 * 100
            local clmsg = 'None'
            local msg_cls_name = ''
            if TryGetProp(gem_cls, 'GemType', 'None') == 'Gem_High_Color' then
                _GODDESS_MGR_SOCKET_REQ_GEM_REMOVE(index)
            else
                local pc = GetMyPCObject()
                local is_gem_remove_care = IS_GEM_EXTRACT_FREE_CHECK(pc)
                local free_gem = nil
                for optionIdx = 1, 4 do
                    free_gem = GET_GEM_PROPERTY_TEXT(item_obj, optionIdx, index)
                    if free_gem then
                        _GODDESS_MGR_SOCKET_REQ_GEM_REMOVE(index)
                        return
                    end
                end
                if is_gem_remove_care then
                    msg_cls_name = "ReallyRemoveGem_Care"
                else
                    msg_cls_name = "ReallyRemoveGem"
                end
                local clmsg = "'" .. item_name .. ScpArgMsg("Auto_'_SeonTaeg") .. ScpArgMsg(msg_cls_name)
                local yes_scp = string.format('_GODDESS_MGR_SOCKET_REQ_GEM_REMOVE(%s)', index)
                local msgbox = ui.MsgBox(clmsg, yes_scp, '')
                SET_MODAL_MSGBOX(msgbox)
            end
        end
    else
        g.FUNCS["GODDESS_MGR_SOCKET_REQ_GEM_REMOVE"](parent, btn)
    end
end
-- ゴッデス装備帰属解除時の簡易化
function No_check_UNLOCK_TRANSMUTATIONSPREADER_BELONGING_SCROLL_EXEC_ASK_AGAIN(my_frame, my_msg)
    local frame, btn = g.get_event_args(my_msg)
    if No_check_enabled("skip_unbind") then
        local scroll_type = frame:GetUserValue("ScrollType")
        local clickable = frame:GetUserValue("EnableTranscendButton")
        if tonumber(clickable) ~= 1 then
            return
        end
        local slot = GET_CHILD(frame, "slot")
        local inv_item = GET_SLOT_ITEM(slot)
        if not inv_item then
            ui.MsgBox(ScpArgMsg("DropItemPlz"))
            imcSound.PlaySoundEvent(frame:GetUserConfig("TRANS_BTN_OVER_SOUND"))
            return
        end
        local item_obj = GetIES(inv_item:GetObject())
        local scroll_guid = frame:GetUserValue("ScrollGuid")
        local scroll_inv_item = session.GetInvItemByGuid(scroll_guid)
        if not scroll_inv_item then
            return
        end
        UNLOCK_TRANSMUTATIONSPREADER_BELONGING_SCROLL_EXEC()
    else
        g.FUNCS["UNLOCK_TRANSMUTATIONSPREADER_BELONGING_SCROLL_EXEC_ASK_AGAIN"](frame, btn)
    end
end
-- ゴッデスアクセ帰属解除時の簡易化
function No_check_UNLOCK_ACC_BELONGING_SCROLL_EXEC_ASK_AGAIN(my_frame, my_msg)
    local frame, btn = g.get_event_args(my_msg)
    if No_check_enabled("skip_unbind") then
        local scroll_type = frame:GetUserValue("ScrollType")
        local clickable = frame:GetUserValue("EnableTranscendButton")
        if tonumber(clickable) ~= 1 then
            return
        end
        local slot = GET_CHILD(frame, "slot")
        local inv_item = GET_SLOT_ITEM(slot)
        if not inv_item then
            ui.MsgBox(ScpArgMsg("DropItemPlz"))
            imcSound.PlaySoundEvent(frame:GetUserConfig("TRANS_BTN_OVER_SOUND"))
            return
        end
        local item_obj = GetIES(inv_item:GetObject())
        local scroll_guid = frame:GetUserValue("ScrollGuid")
        local scroll_inv_item = session.GetInvItemByGuid(scroll_guid)
        if not scroll_inv_item then
            return
        end
        UNLOCK_ACC_BELONGING_SCROLL_EXEC()
    else
        g.FUNCS["UNLOCK_ACC_BELONGING_SCROLL_EXEC_ASK_AGAIN"](frame, btn)
    end
end
-- チャンネル移動時の確認を削除
function No_check_SELECT_ZONE_MOVE_CHANNEL(my_frame, my_msg)
    local index, channel_id = g.get_event_args(my_msg)
    if No_check_enabled("skip_channel") then
        local zone_insts = session.serverState.GetMap()
        if not zone_insts or zone_insts.pcCount == -1 then
            ui.SysMsg(ClMsg("ChannelIsClosed"))
            return
        end
        local pc = GetMyPCObject()
        if IS_BOUNTY_BATTLE_BUFF_APPLIED(pc) == 1 then
            ui.SysMsg(ClMsg("DoingBountyBattle"))
            return
        end
        if IS_JUMP_MAP_BUFF_APPLIED(pc) == 1 then
            return
        end
        RUN_GAMEEXIT_TIMER("Channel", channel_id)
    else
        g.FUNCS["SELECT_ZONE_MOVE_CHANNEL"](index, channel_id)
    end
end
-- カードブック使用時の確認削除
function No_check_BEFORE_APPLIED_NON_EQUIP_ITEM_OPEN(my_frame, my_msg)
    local inv_item = g.get_event_args(my_msg)
    if No_check_enabled("skip_cardbook") then
        if not inv_item then
            return
        end
        local inventory = ui.GetFrame("inventory")
        local item_obj = GetIES(inv_item:GetObject())
        if not item_obj then
            return
        end
        -- GUID の受け渡しは上の No_check の召喚と同じ(素は引数で受ける。旧来は REQ_USE_ITEM_GUID)
        local guid = inv_item:GetIESID()
        inventory:SetUserValue("REQ_USE_ITEM_GUID", guid)
        g.vlog("no_check: 非装備品の使用 script=%s guid=%s", tostring(item_obj.Script), tostring(guid))
        if item_obj.Script == 'SCR_SUMMON_MONSTER_FROM_CARDBOOK' then
            REQUEST_SUMMON_BOSS_TX(guid)
        elseif item_obj.Script == 'SCR_QUEST_CLEAR_LEGEND_CARD_LIFT' then
            local textmsg = string.format("[ %s ]{nl}%s", item_obj.Name, ScpArgMsg("Use_Item_LegendCard_Slot_Open2"))
            -- 「はい」のスクリプトにも GUID を埋める(素の INV_ITEM_YES_SCP と同じ形の文字列)
            ui.MsgBox_NonNested(textmsg, item_obj.Name, string.format("REQUEST_SUMMON_BOSS_TX('%s')", guid), "None")
            return
        end
    else
        g.FUNCS["BEFORE_APPLIED_NON_EQUIP_ITEM_OPEN"](inv_item)
    end
end

-- 交換ショップ(女神の証など)の手間を減らす。ほかの項目と違い、どちらも既定は OFF。
--   shop_auto_register … 交換回数を変えたら材料を自動で登録する
--   shop_skip_review   … 「交換内訳確認」を押したら、次の確認画面を出さずに交換する
--
-- 置換方式(g.setup_hook)で掛けるのは、素の処理が終わった直後に**同期で**続きを走らせたいため。
-- 素は必ず先に呼び、その結果へ足すだけにする。
function No_check_shop_hooks()
    for _, name in ipairs({"EARTHTOWERSHOP_CHANGECOUNT", "EARTH_LEDGER_REVIEW"}) do
        if type(_G[name]) == "function" then
            g.setup_hook(_G["No_check_" .. name], name)
        else
            g.vlog("no_check: 素に %s が無いので掛けない", name)
        end
    end
end

-- 交換回数を変えると必要数が変わり、素が登録を外す。その後で登録し直す。
function No_check_EARTHTOWERSHOP_CHANGECOUNT(frame, ctrl, change)
    g.FUNCS["EARTHTOWERSHOP_CHANGECOUNT"](frame, ctrl, change)
    if not No_check_enabled("shop_auto_register") or not ctrl then
        return
    end
    -- 行の探し方は素の EARTHTOWERSHOP_CHANGECOUNT と同じ
    local row = ctrl:GetParent()
    while row and not row:GetChild("tradeBtn") do
        row = row:GetParent()
    end
    if row and row:GetTopParentFrame():GetName() == "earthtowershop" then
        No_check_shop_register_materials(row)
    end
end

-- 行の材料のうち、押せる「材料登録」ボタンを代わりに押す。
-- **装備は登録しない。** どの 1 個を消費するかは利用者が選ぶもので、確認画面も飛ばす設定だと
-- 取り違えに気付く機会が無くなる。
function No_check_shop_register_materials(row)
    local names = {}
    for i = 0, row:GetChildCount() - 1 do
        local name = row:GetChildByIndex(i):GetName()
        if string.find(name, "^EACHMATERIALITEM_") then
            table.insert(names, name)
        end
    end
    local result = {}
    for _, name in ipairs(names) do
        local material = row:GetChild(name)
        local btn = material:GetChild("btn")
        local slot = GET_CHILD(material, "slot", "ui::CSlot")
        local item_name = material:GetUserValue("ClassName")
        local item_cls = GetClass("Item", item_name)
        local needed = slot and tonumber(slot:GetEventScriptArgString(ui.DROP)) or 0
        local state
        if not btn or not material:GetChild("registered") then
            state = "旧画面"
        elseif material:GetUserValue("MATERIAL_IS_SELECTED") == "selected" then
            state = "登録済み"
        elseif material:GetUserIValue("LEDGER_EQUIPMENT") == 1 or TryGetProp(item_cls, "ItemType", "None") == "Equip" then
            state = "装備なので触らない"
        elseif needed <= 0 or btn:IsVisible() ~= 1 then
            state = "登録できない"
        else
            -- ボタンに付いている素の関数を、ボタンを押したときと同じ引数で呼ぶ
            local script = btn:GetEventScript(ui.LBUTTONUP)
            if script == "CRAFT_ITEM_ALL" or script == "CRAFT_PVP_MINE_ITEM_ALL" then
                _G[script](material, btn)
                state = script .. " -> " .. tostring(material:GetUserValue("MATERIAL_IS_SELECTED"))
            else
                state = "知らないボタン " .. tostring(script)
            end
        end
        table.insert(result, string.format("%s(%s x%s): %s", name, tostring(item_name), tostring(needed), state))
    end
    g.vlog("no_check: 材料の自動登録 row=%s %s", row:GetName(), table.concat(result, " / "))
end

-- 確認画面を組み立てさせてから、その場で「交換確定」を押す。
-- 素の EARTH_LEDGER_CONFIRM は内訳を作り直して照合し、食い違えば EARTH_LEDGER_REVIEW を
-- 呼び直す。そこで再び確定しないよう、確定中は素に任せる(= 確認画面が出たまま残る)。
function No_check_EARTH_LEDGER_REVIEW(row)
    g.FUNCS["EARTH_LEDGER_REVIEW"](row)
    if not No_check_enabled("shop_skip_review") or g.no_check_shop_confirming then
        return
    end
    local frame = ui.GetFrame("earthtowershop")
    local review = frame and GET_CHILD_RECURSIVELY(frame, "ledgerReview")
    if not review or review:IsVisible() ~= 1 then
        g.vlog("no_check: 交換の確認画面が出なかったので何もしない row=%s", row and row:GetName() or "nil")
        return
    end
    g.no_check_shop_confirming = true
    local ok, err = pcall(EARTH_LEDGER_CONFIRM)
    g.no_check_shop_confirming = false
    g.vlog("no_check: 交換の確認画面を飛ばした row=%s ok=%s 確認画面=%s %s", row:GetName(), tostring(ok),
        tostring(review:IsVisible()), ok and "" or tostring(err))
end

-- 設定画面に並べる項目。{キー, 日本語, 韓国語, 英語} と、要るものだけ tip(ツールチップ)
function No_check_settings_options()
    return {{
        title = {"確認を省く", "확인 생략", "Skip confirmations"},
        {"skip_item_use", "欠片アイテムなどの使用", "조각 아이템 등의 사용", "Using fragments and similar items"},
        {"skip_cardbook", "カードブックの使用", "카드북 사용", "Using card books"},
        {"skip_card_equip", "カードの装着", "카드 장착", "Equipping cards"},
        {"skip_card_remove", "カードの取り外し", "카드 해제", "Removing cards"},
        {"skip_gem_remove", "エーテルジェムの取り外し", "에테르 젬 해제", "Removing aether gems",
         tip = {"有料で取り外すジェムの確認は残ります", "유료로 해제하는 젬의 확인은 남습니다",
                "Gems that cost silver to remove still ask"}},
        {"skip_unbind", "ゴッデス装備・アクセの帰属解除", "가디스 장비·액세서리 귀속 해제",
         "Unbinding goddess gear and accessories"},
        {"skip_channel", "チャンネルの移動", "채널 이동", "Changing channels"},
        {"fill_destroy_text", "破棄の警告に文字を自動で入力する", "파기 경고에 문자를 자동으로 입력",
         "Fill in the text for destroy warnings"}
    }, {
        title = {"強化・インベントリ", "강화·인벤토리", "Enhancement / Inventory"},
        {"moru_repeat", "金床の強化を連続で行う", "모루 강화를 연속으로 진행", "Repeat anvil enhancement"},
        {"inventory_button", "インベントリにボタンを出す", "인벤토리에 버튼 표시", "Show the inventory button",
         tip = {"左クリック: アイテム連続使用{nl}右クリック: ゴミ箱", "왼쪽 클릭: 아이템 연속 사용{nl}오른쪽 클릭: 휴지통",
                "Left click: continuous use{nl}Right click: discard"}}
    }, {
        title = {"交換ショップ（女神の証など）", "교환 상점(여신의 증표 등)", "Exchange shops"},
        {"shop_auto_register", "回数を変えたら材料を自動で登録する", "횟수를 바꾸면 재료를 자동으로 등록",
         "Register materials when the count changes",
         tip = {"装備の材料は自動で登録しません", "장비 재료는 자동으로 등록하지 않습니다",
                "Equipment materials are not registered automatically"}},
        {"shop_skip_review", "確認画面を飛ばしてすぐ交換する", "확인 화면을 건너뛰고 바로 교환",
         "Skip the confirmation and trade at once",
         tip = {"「交換内訳確認」を押した時点で交換します。取り消せません",
                "「교환 내역 확인」을 누르는 즉시 교환합니다. 취소할 수 없습니다",
                "Trades as soon as you press the review button. This cannot be undone"}}
    }}
end

function No_check_settings_frame_init()
    local lang = g.lang == "Japanese" and 1 or g.lang == "kr" and 2 or 3
    local frame_name = addon_name_lower .. "no_check_settings"
    local setting = ui.CreateNewFrame("notice_on_pc", frame_name, 0, 0, 10, 10)
    AUTO_CAST(setting)
    g.block_click_through(setting)
    setting:SetSkinName("test_frame_low")
    setting:SetLayerLevel(999)
    setting:RemoveAllChild()
    local title = setting:CreateOrGetControl("richtext", "title", 20, 12, 0, 0)
    AUTO_CAST(title)
    title:SetText("{ol}{s18}No Check")
    local close = setting:CreateOrGetControl("button", "close", 0, 0, 25, 25)
    AUTO_CAST(close)
    close:SetImage("testclose_button")
    close:SetGravity(ui.RIGHT, ui.TOP)
    close:SetEventScript(ui.LBUTTONUP, "No_check_settings_frame_close")
    local gb = setting:CreateOrGetControl("groupbox", "gb", 10, 40, 10, 10)
    AUTO_CAST(gb)
    gb:SetSkinName("bg")
    local y, width = 10, 0
    for index, section in ipairs(No_check_settings_options()) do
        local heading = gb:CreateOrGetControl("richtext", "heading_" .. index, 10, y, 0, 0)
        AUTO_CAST(heading)
        heading:SetText("{ol}{s16}{#FFD900}" .. section.title[lang])
        width = math.max(width, heading:GetWidth())
        y = y + 27
        for _, option in ipairs(section) do
            local key = option[1]
            local check = gb:CreateOrGetControl("checkbox", key, 20, y, 30, 25)
            AUTO_CAST(check)
            check:SetText("{ol}" .. option[lang + 1])
            if option.tip then
                check:SetTextTooltip("{ol}" .. option.tip[lang])
            end
            check:SetCheck(g.settings.no_check[key] == 1 and 1 or 0)
            check:SetEventScript(ui.LBUTTONUP, "No_check_settings_toggle")
            width = math.max(width, check:GetWidth() + 10)
            y = y + 28
        end
        y = y + 10
    end
    gb:Resize(width + 30, y)
    setting:Resize(width + 50, y + 50)
    setting:SetPos(g.settings_frame_pos(width + 50, y + 50))
    setting:ShowWindow(1)
    g.esc_register_destroy(frame_name)
end

function No_check_settings_frame_close()
    ui.DestroyFrame(addon_name_lower .. "no_check_settings")
end

function No_check_settings_toggle(parent, ctrl)
    AUTO_CAST(ctrl)
    local key = ctrl:GetName()
    g.settings.no_check[key] = ctrl:IsChecked() == 1 and 1 or 0
    _nexus_addons_p_save_settings()
    if key == "inventory_button" then
        No_check_inventory_frame_init()
    end
    g.vlog("no_check: 設定 %s=%s", key, tostring(g.settings.no_check[key]))
end

function No_check_timer_update(_nexus_addons_p, no_check_timer)
    if g.settings.no_check.use == 0 then
        return 0
    end
    -- 項目が OFF でもタイマーは止めない(止めると、ON に戻しても次のマップまで効かない)
    if No_check_enabled("fill_destroy_text") then
        No_check_WARNINGMSGBOX_FRAME_OPEN()
        No_check_WARNINGMSGBOX_EX_FRAME_OPEN()
    end
    return 1
end
-- warning_boxs制御
function No_check_WARNINGMSGBOX_FRAME_OPEN()
    local warningmsgbox = ui.GetFrame("warningmsgbox")
    if warningmsgbox:IsVisible() == 0 then
        return
    end
    local warningtext = GET_CHILD_RECURSIVELY(warningmsgbox, "warningtext")
    local msg = ClMsg("destory_now")
    msg = dictionary.ReplaceDicIDInCompStr(msg)
    if string.find(warningtext:GetText(), msg) then
        local input = GET_CHILD_RECURSIVELY(warningmsgbox, "input")
        input:SetText(msg)
    end
end

function No_check_WARNINGMSGBOX_EX_FRAME_OPEN()
    local warningmsgbox_ex = ui.GetFrame('warningmsgbox_ex')
    if warningmsgbox_ex:IsVisible() == 0 then
        return
    end
    local compareText = GET_CHILD_RECURSIVELY(warningmsgbox_ex, "comparetext")
    local start, finish = string.find(compareText:GetText(), "nl%}%[")
    if start and finish then
        local next_sub_string = compareText:GetText():sub(finish + 1)
        local next_start, next_finish = string.find(next_sub_string, "%]")
        if next_start and next_finish then
            local desiredText = next_sub_string:sub(1, next_start - 1)
            local input = GET_CHILD_RECURSIVELY(warningmsgbox_ex, "input")
            input:SetText(desiredText)
        end
    end
end
-- 連続金床強化
function No_check_MORU_LBTN_CLICK(my_frame, my_msg)
    if not No_check_enabled("moru_repeat") then
        return
    end
    No_check_REINFORCE_131014_MSGBOX()
end

function No_check_REINFORCE_131014_MSGBOX()
    local reinforce_131014 = ui.GetFrame("reinforce_131014")
    local from_item, from_moru = GET_REINFORCE_TARGET_AND_MORU(reinforce_131014)
    local from_item_obj = GetIES(from_item:GetObject())
    local moru_obj = GetIES(from_moru:GetObject())
    local exec = GET_CHILD_RECURSIVELY(reinforce_131014, "exec")
    local skipOver5 = GET_CHILD_RECURSIVELY(reinforce_131014, "skipOver5")
    skipOver5:SetCheck(1)
    exec:ShowWindow(0)
    No_check_REINFORCE_131014_EXEC(reinforce_131014, from_item, from_moru)
end

function No_check_REINFORCE_131014_EXEC(reinforce_131014)
    if reinforce_131014:IsVisible() == 0 then
        reinforce_131014:StopUpdateScript("No_check_REINFORCE_131014_EXEC")
        return 0
    end
    local from_item, from_moru = GET_REINFORCE_TARGET_AND_MORU(reinforce_131014)
    if from_item and from_moru ~= nil and reinforce_131014:IsVisible() == 1 then
        session.ResetItemList()
        session.AddItemID(from_item:GetIESID())
        session.AddItemID(from_moru:GetIESID())
        local resultlist = session.GetItemIDList()
        item.DialogTransaction("ITEM_REINFORCE_131014", resultlist)
        reinforce_131014:RunUpdateScript("No_check_REINFORCE_131014_EXEC", 0.3)
    end
    REINFORCE_131014_UPDATE_MORU_COUNT(reinforce_131014)
    return 1
end
-- no_check ここまで

