local function party_icons_folded()
    local pio = core_g.settings and core_g.settings.party_icon_only
    return pio and pio.use == 1 and pio.expanded ~= 1
end

-- Both the timer and PARTY_BUFFLIST_UPDATE can be the first call after disabling.
-- Release each property once, and only if our last value is still in place.
local function restore_party_layout(frame)
    if not frame then
        return
    end
    local width = tonumber(frame:GetUserValue("MINI_ADDONS_P_PREVIOUS_WIDTH"))
    if width then
        local applied = tonumber(frame:GetUserValue("MINI_ADDONS_P_APPLIED_WIDTH"))
        frame:SetUserValue("MINI_ADDONS_P_PREVIOUS_WIDTH", "None")
        frame:SetUserValue("MINI_ADDONS_P_APPLIED_WIDTH", "None")
        -- Party Icon Only owns the folded width but leaves the layer alone.
        if not party_icons_folded() and frame:GetWidth() == applied then
            frame:Resize(width, frame:GetHeight())
        end
    end
    local layer = tonumber(frame:GetUserValue("MINI_ADDONS_P_PREVIOUS_LAYER"))
    if layer then
        frame:SetUserValue("MINI_ADDONS_P_PREVIOUS_LAYER", "None")
        if frame:GetLayerLevel() == 0 then
            frame:SetLayerLevel(layer)
        end
    end
end

-- パーティー情報フレームを小さくする
function Mini_addons_PARTY_BUFFLIST_UPDATE(frame, msg)
    local party_info = ui.GetFrame("partyinfo")
    if g.settings.party_info ~= 1 then
        restore_party_layout(party_info)
        return
    end
    if not party_info or party_icons_folded() then
        return
    end
    local list = session.party.GetPartyMemberList(PARTY_NORMAL)
    local member_count = list:Count()
    local display_count = member_count - 1
    if display_count < 0 then
        display_count = 0
    end
    local max_buff_width = 0
    local slot_size = 25 -- スロット1つの幅
    for i = 0, member_count - 1 do
        local party_member_info = list:Element(i)
        local party_info_ctrl_set = party_info:GetChild('PTINFO_' .. party_member_info:GetAID())
        if party_info_ctrl_set then
            local current_member_buffs = 0
            local buff_list = GET_CHILD(party_info_ctrl_set, "buffList", "ui::CSlotSet")
            if buff_list then
                for j = 0, buff_list:GetSlotCount() - 1 do
                    local slot = buff_list:GetSlotByIndex(j)
                    if slot and slot:IsVisible() == 1 then
                        local icon = slot:GetIcon()
                        if icon then
                            current_member_buffs = current_member_buffs + 1
                        end
                    end
                end
            end
            local debuff_list = GET_CHILD(party_info_ctrl_set, "debuffList", "ui::CSlotSet")
            if debuff_list then
                for j = 0, debuff_list:GetSlotCount() - 1 do
                    local slot = debuff_list:GetSlotByIndex(j)
                    if slot and slot:IsVisible() == 1 then
                        local icon = slot:GetIcon()
                        if icon then
                            current_member_buffs = current_member_buffs + 1
                        end
                    end
                end
            end
            local needed_width = current_member_buffs * slot_size
            if needed_width > max_buff_width then
                max_buff_width = needed_width
            end
        end
    end
    local width = 250 + max_buff_width
    local current = party_info:GetWidth()
    if current ~= width then
        -- A change in buff count must not replace the baseline with our previous width.
        if current ~= tonumber(party_info:GetUserValue("MINI_ADDONS_P_APPLIED_WIDTH")) then
            party_info:SetUserValue("MINI_ADDONS_P_PREVIOUS_WIDTH", current)
        end
        party_info:SetUserValue("MINI_ADDONS_P_APPLIED_WIDTH", width)
    end
    local height = display_count * 100 + 60
    if current ~= width or party_info:GetHeight() ~= height then
        party_info:Resize(width, height)
    end
    local layer = party_info:GetLayerLevel()
    if layer ~= 0 then
        party_info:SetUserValue("MINI_ADDONS_P_PREVIOUS_LAYER", layer)
        party_info:SetLayerLevel(0)
    end
end

--[[function mini_addons_partyinfo_resize(partyinfo, ctrl, str, num)
    local list = session.party.GetPartyMemberList(PARTY_NORMAL)
    local count = list:Count() - 1
    if count < 0 then
        count = 0
    end
    if partyinfo:GetWidth() == 80 then
        partyinfo:Resize(560, count * 100 + 60)
    else
        partyinfo:Resize(80, count * 100 + 60)
    end
end]]

-- PT 情報をバフアイコンに重なる位置へも置けるようにする(設定 party_free_move)。
--
-- 素の PARTYINFO_AVOID_BUFF_OVERLAP(2026-11-24 のパッチで追加)は、PT 情報の窓が
-- 自キャラのバフアイコンと縦横とも重なると、窓をアイコンの下端 + 4px へ MoveFrame する。
-- 呼ばれるのは「窓をドラッグして離したとき(LBUTTONUP)」「バフの付け外し・更新のたび
-- (BUFF_ON_MSG)」「PT の組み直し(PARTYINFO_CONTROLSET_AUTO_ALIGN)」の 3 か所なので、
-- 離したときだけ止めても次のバフ更新で押し戻される。ON のときは素を丸ごと呼ばない。
--
-- **素が守っているもの**: 窓は hittestframe="true" なので、バフアイコンの上に置くと
-- そのアイコンを右クリックしてバフを消せなくなる(押し出しはそれを避けるため)。
-- 位置そのものの制約はサーバーにもネイティブにも無く、外すのは見た目と当たり判定だけ。
-- 承知のうえで選べるよう既定は OFF にしている。
function Mini_addons_PARTYINFO_AVOID_BUFF_OVERLAP(frame, ctrl, ...)
    if g.settings.party_free_move ~= 1 then
        local origin = g.FUNCS["PARTYINFO_AVOID_BUFF_OVERLAP"]
        if origin then
            return origin(frame, ctrl, ...)
        end
        return
    end
    -- バフ更新のたびに呼ばれるので、ログは「ドラッグして離したとき」だけ出す
    -- (LBUTTONUP のときだけ 2 つ目の引数に押された部品が来る)。
    if ctrl ~= nil and frame ~= nil then
        local x, y = frame:GetX(), frame:GetY()
        local pushed = nil
        if type(BUFF_GET_OVERLAP_BOTTOM) == "function" then
            pushed = BUFF_GET_OVERLAP_BOTTOM(x, y, x + frame:GetWidth(), y + frame:GetHeight())
        end
        core_g.vlog("mini_addons: party_free_move で PT 情報の押し出しを止めた 位置=%d,%d 大きさ=%dx%d 素なら y=%s", x,
            y, frame:GetWidth(), frame:GetHeight(), pushed and tostring(pushed + 4) or "そのまま")
    end
end

-- 素の REFRESH_PARTYINFO_TAB が最後で落ちても、PT 情報の組み立てを止めない。
--
-- 2026-12-26 に実機で、マップ移動(チャンネル変更を含む)の後から PT 情報が空のままになった。
-- 素の ON_PARTYINFO_UPDATE は先頭で REFRESH_PARTYINFO_TAB を呼び、その**末尾**の
-- ショートカットキーの取得(summonsinfo の GetUserConfig / config.GetHotKeyElementIndex /
-- config.GetHotKeyElementAttributeForConfig(<番号>, "Key") のどれか)がネイティブのエラー「Key」で落ちる
-- (呼び出しの通過記録で、PARTYINFO_CONTROLSET_AUTO_ALIGN を抜けた後・
-- SUMMONSINFO_BUTTON_TOOLTIP_CHANGE の前で落ちていることを確かめた)。落ちると
-- ON_PARTYINFO_UPDATE がそこで止まり、メンバーの行が 1 つも作られない。HP やバフの更新のたびに
-- 素が組み直しを試みるので、同じエラーが 1 秒に何度も出続ける。
--
-- 落ちる箇所より前(タブの切り替え・窓の表示・行の整列)は済んでいるので、ここでは素を呼んで
-- 失敗を受け止めるだけにする。飛ぶのは最後の 1 行(召喚獣情報のボタンのツールチップに
-- ショートカットキーの文字を入れる処理)だけで、守っているものは無い。素の本文は写さない。
function Mini_addons_REFRESH_PARTYINFO_TAB(...)
    local origin = g.FUNCS["REFRESH_PARTYINFO_TAB"]
    if type(origin) ~= "function" then
        return
    end
    local results = {pcall(origin, ...)}
    if results[1] then
        return select(2, table.unpack(results))
    end
    g.refresh_partyinfo_tab_failed = (g.refresh_partyinfo_tab_failed or 0) + 1
    if g.refresh_partyinfo_tab_failed == 1 then
        -- 判断材料: ショートカットキーの番号が引けているか(引けていなければ素のバグの形が確定する)
        local ok_idx, idx = pcall(config.GetHotKeyElementIndex, "ID", "PartyMemberInfo")
        core_g.vlog("{#FF6347}mini_addons: 素の REFRESH_PARTYINFO_TAB が失敗したので受け止めた: %s " ..
                        "(PartyMemberInfo の番号=%s %s){/}", tostring(results[2]), tostring(idx),
            ok_idx and "" or "(番号の取得も失敗)")
    end
end
