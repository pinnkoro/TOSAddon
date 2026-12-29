-- cc_helper_status ここから
-- チーム倉庫を開いている間、倉庫とインベントリの間の空きに「CCH で登録した物がいまどうなっているか」を出す。
-- 搬出・搬入の後に、ちゃんと装備できたか(倉庫に入ったか)をひと目で確かめるための簡易表示。
-- 武器・防具は CCH の対象外なので出さない。
--
-- 状態は 1 秒ごとに引き直す(倉庫が開いている間だけ。閉じたら止めて隠す)。
-- 引き直すのは登録した 14 個ぶんの GUID 引きだけなので、毎フレーム走る経路には当たらない。

-- 並べる順と、何で「装備した」とみなすか(kind)。
--   equip … session.GetEquipItemByGuid(登録した GUID) が引ければ装備中
--   card  … equipcard.GetCardInfo(slot):GetCardID() が登録したクラス ID なら装備中
--           (slot は CCH の着脱と同じ。Cc_helper_unequip_card_god / _leg)
--   gem   … 武器 4 か所のエーテルジェム枠(添字 2)に、登録したクラス ID が入っていれば装着中
--           (Cc_helper_out_btn_agm / Aethergem Manager と同じ枠)
--   pet   … 召喚中のペットの GUID が登録した GUID なら召喚中
g.cc_helper_status_rows = {{
    key = "hair1",
    label = "HAIR1",
    kind = "equip"
}, {
    key = "hair2",
    label = "HAIR2",
    kind = "equip"
}, {
    key = "hair3",
    label = "HAIR3",
    kind = "equip"
}, {
    key = "seal",
    label = "SEAL",
    kind = "equip"
}, {
    key = "ark",
    label = "ARK",
    kind = "equip"
}, {
    key = "relic",
    label = "RELIC",
    kind = "equip"
}, {
    key = "core",
    label = "CORE",
    kind = "equip"
}, {
    key = "god",
    label = "GODDESS",
    kind = "card",
    card_slot = 14
}, {
    key = "leg",
    label = "LEGEND",
    kind = "card",
    card_slot = 13
}, {
    key = "gem1",
    label = "GEM1",
    kind = "gem"
}, {
    key = "gem2",
    label = "GEM2",
    kind = "gem"
}, {
    key = "gem3",
    label = "GEM3",
    kind = "gem"
}, {
    key = "gem4",
    label = "GEM4",
    kind = "gem"
}, {
    key = "pet",
    label = "PET",
    kind = "pet"
}}
g.cc_helper_status_cols = 7 -- 列の上限。インベントリを「広く」にして空きが狭いときは減らす
g.cc_helper_status_min_cols = 4
g.cc_helper_status_cell_w = 66
g.cc_helper_status_cell_h = 80
g.cc_helper_status_icon = 44
g.cc_helper_status_title_h = 30
-- 通常のモンスターカード 12 枠(赤・青・紫・緑 × 3)の段
g.cc_helper_status_card_count = 12
g.cc_helper_status_card_icon = 34
g.cc_helper_status_card_step = 36 -- 1 枠ぶんの横幅
g.cc_helper_status_card_gap = 10 -- 色の切れ目の隙間
g.cc_helper_status_card_h = 70

-- 状態ごとの表示。ok = 期待どおり(装備・召喚できている)
g.cc_helper_status_text = {
    equipped = {
        jp = "装備中",
        en = "Equipped",
        color = "#7CFC00",
        ok = true
    },
    summoned = {
        jp = "召喚中",
        en = "Summoned",
        color = "#7CFC00",
        ok = true
    },
    inv = {
        jp = "手元",
        en = "In bag",
        color = "#FFD700"
    },
    warehouse = {
        jp = "倉庫",
        en = "Storage",
        color = "#FF8C00"
    },
    other_card = {
        jp = "別のカード",
        en = "Other card",
        color = "#FF6347"
    },
    not_summoned = {
        jp = "未召喚",
        en = "Not out",
        color = "#FF6347"
    },
    not_socketed = {
        jp = "未装着",
        en = "Not set",
        color = "#FF6347"
    },
    missing = {
        jp = "見当たらない",
        en = "Not found",
        color = "#FF6347"
    },
    eco = {
        jp = "エコ",
        en = "Eco",
        color = "#A0A0A0",
        ok = true
    },
    unset = {
        jp = "未登録",
        en = "Not set",
        color = "#808080",
        ok = true
    }
}

-- 武器 4 か所のエーテルジェム枠に入っているジェムのクラス ID を数える(同じジェムを複数登録できるので個数で持つ)
function Cc_helper_status_socketed_gems()
    local counts = {}
    for _, spot in ipairs({"RH", "LH", "RH_SUB", "LH_SUB"}) do
        local ok, equip_item = pcall(function()
            return session.GetEquipItemBySpot(item.GetEquipSpotNum(spot))
        end)
        if ok and equip_item then
            local ok2, gem_id = pcall(function()
                if equip_item:IsAvailableSocket(2) then
                    return equip_item:GetEquipGemID(2)
                end
                return 0
            end)
            if ok2 and gem_id and gem_id ~= 0 then
                counts[gem_id] = (counts[gem_id] or 0) + 1
            end
        end
    end
    return counts
end

-- 1 行ぶんの状態を返す(g.cc_helper_status_text のキー)
function Cc_helper_status_of(row, item_data, wh_list, gem_counts)
    local clsid = tonumber(item_data and item_data.clsid) or 0
    local iesid = item_data and item_data.iesid or ""
    if row.kind == "gem" then
        if clsid == 0 then
            return "unset"
        end
        if (gem_counts[clsid] or 0) > 0 then
            gem_counts[clsid] = gem_counts[clsid] - 1
            return "equipped"
        end
        if session.GetInvItemByType(clsid) then
            return "inv"
        end
        return "not_socketed"
    end
    if row.kind == "pet" then
        if iesid == "" or iesid == "0" then
            return "unset"
        end
        local pet = session.pet.GetSummonedPet()
        if pet and pet:GetStrGuid() == iesid then
            return "summoned"
        end
        return "not_summoned"
    end
    if iesid == "" or iesid == "0" then
        return "unset"
    end
    if row.kind == "card" then
        if row.key == "leg" and g.cc_helper_settings.etc.eco == 1 then
            return "eco"
        end
        local card_info = equipcard.GetCardInfo(row.card_slot)
        local card_id = card_info and card_info:GetCardID() or 0
        if card_id == clsid then
            return "equipped"
        end
        if session.GetInvItemByGuid(iesid) then
            return "inv"
        end
        if wh_list and wh_list:GetItemByGuid(iesid) then
            return "warehouse"
        end
        if card_id ~= 0 then
            return "other_card"
        end
        return "missing"
    end
    if session.GetEquipItemByGuid(iesid) then
        return "equipped"
    end
    if session.GetInvItemByGuid(iesid) then
        return "inv"
    end
    if wh_list and wh_list:GetItemByGuid(iesid) then
        return "warehouse"
    end
    return "missing"
end

-- 搬出で着けるはずのカード(1〜12 枠のクラス ID)と、比べる元のプリセット番号。
-- CCH の今のセットに MCC のプリセットを指定していて、MCC 連携が有効なときだけ返す。
-- 保護した色の枠は MCC が触らないので、比べない(nil にする)。
function Cc_helper_status_expected_cards(char_data)
    if char_data.mcc ~= 1 or not g.settings.monster_card_changer or g.settings.monster_card_changer.use ~= 1 then
        return nil, 0
    end
    local preset_no = Cc_helper_mcc_preset()
    if preset_no <= 0 then
        return nil, 0
    end
    local presets = Cc_helper_mcc_presets()
    local preset = presets and presets[preset_no]
    if not preset or not preset.slots then
        return nil, preset_no
    end
    local expect = {}
    for i = 1, g.cc_helper_status_card_count do
        local protected = type(_G["Monster_card_changer_is_protected"]) == "function" and
                              Monster_card_changer_is_protected(i)
        if not protected then
            local slot = preset.slots[i]
            expect[i] = tonumber(slot and slot.card_id) or 0
        end
    end
    return expect, preset_no
end

-- カードの段を描く。戻り値は(一致した数, 比べた数, 比べた元のプリセット番号, ログ用の文字列)
function Cc_helper_status_update_cards(frame, char_data, jp)
    local expect, preset_no = Cc_helper_status_expected_cards(char_data)
    local match, compared = 0, 0
    local sig = {}
    for i = 1, g.cc_helper_status_card_count do
        -- MCC と同じく、i 枠目は GETMYCARD_INFO(i - 1)(= equipcard.GetCardInfo(i))
        local card_id, _, card_exp = GETMYCARD_INFO(i - 1)
        card_id = card_id or 0
        local lv = 0
        if card_id ~= 0 then
            if type(_G["Monster_card_changer_card_level"]) == "function" then
                lv = Monster_card_changer_card_level(card_id, card_exp)
            end
        end
        local color = "#FFFFFF"
        local want = expect and expect[i]
        if want ~= nil then
            compared = compared + 1
            if want == card_id then
                match = match + 1
                color = "#7CFC00"
            else
                color = "#FF6347"
            end
        end
        local pic = GET_CHILD(frame, "card_" .. i)
        local cls = card_id ~= 0 and GetClassByType("Item", card_id) or nil
        if pic then
            AUTO_CAST(pic)
            if cls then
                pic:SetImage(TryGetProp(cls, "Icon", "None"))
                pic:ShowWindow(1)
                pic:SetColorTone((want == nil or want == card_id) and "FFFFFFFF" or "FF707070")
                local tip = "{ol}" .. dictionary.ReplaceDicIDInCompStr(TryGetProp(cls, "Name", ""))
                if want ~= nil and want ~= card_id then
                    local want_cls = want ~= 0 and GetClassByType("Item", want) or nil
                    tip = tip .. "{nl}" .. (jp and "プリセット: " or "Preset: ") ..
                              (want_cls and dictionary.ReplaceDicIDInCompStr(TryGetProp(want_cls, "Name", "")) or
                                  (jp and "空" or "Empty"))
                end
                pic:SetTextTooltip(tip)
            else
                pic:ShowWindow(0)
            end
        end
        local text = GET_CHILD(frame, "card_lv_" .. i)
        if text then
            AUTO_CAST(text)
            local body = card_id ~= 0 and ("Lv" .. lv) or (jp and "空" or "-")
            text:SetText(string.format("{ol}{s11}{%s}%s{/}", color, body))
        end
        sig[#sig + 1] = tostring(card_id)
    end
    local label = GET_CHILD(frame, "card_label")
    if label then
        AUTO_CAST(label)
        if expect then
            label:SetText(string.format("{ol}{s12}CARD  {%s}%s %d: %d / %d{/}",
                match == compared and "#7CFC00" or "#FF6347", jp and "MCC プリセット" or "MCC preset", preset_no,
                match, compared))
        else
            label:SetText("{ol}{s12}CARD")
        end
    end
    return match, compared, preset_no, table.concat(sig, ",")
end

-- 登録した物のアイコン(設定窓の Cc_helper_slot_create と同じ引き方。ペットは Monster)
function Cc_helper_status_icon_of(item_data)
    local clsid = tonumber(item_data and item_data.clsid) or 0
    if clsid == 0 then
        return nil, nil
    end
    local cls = GetClassByType("Item", clsid)
    if cls then
        local image = item_data.image
        if not image or image == "" then
            image = TryGetProp(cls, "Icon", "None")
        end
        return image, dictionary.ReplaceDicIDInCompStr(TryGetProp(cls, "Name", ""))
    end
    cls = GetClassByType("Monster", clsid)
    if cls then
        return TryGetProp(cls, "Icon", "None"), dictionary.ReplaceDicIDInCompStr(TryGetProp(cls, "Name", ""))
    end
    return nil, nil
end

-- 倉庫の右端とインベントリの左端(どちらも出そろった後の位置)
function Cc_helper_status_space()
    local accountwarehouse = ui.GetFrame("accountwarehouse")
    -- 倉庫とインベントリは開くときに画面の外から滑り込んでくるので、開いた直後の GetX は途中の値になる
    -- (実機: 倉庫の右端=120 インベントリの左端=1800 で置いてから、出そろったところで横へずれていた)。
    -- 出そろった後の位置(倉庫は左端、インベントリは右端に寄る)で決める
    local left = math.max(accountwarehouse:GetX(), 0) + accountwarehouse:GetWidth()
    return left, g.inventory_left()
end

-- 空きに収まる列の数(左に 4 空け、枠の余白が 20)
function Cc_helper_status_fit_cols()
    local left, right = Cc_helper_status_space()
    local cols = math.floor((right - left - 4 - 20) / g.cc_helper_status_cell_w)
    return math.max(g.cc_helper_status_min_cols, math.min(g.cc_helper_status_cols, cols))
end

-- 倉庫とインベントリの間の空きに置く。空きが足りなければ倉庫の右隣に寄せる
function Cc_helper_status_place(frame)
    local width = frame:GetWidth()
    local left, right = Cc_helper_status_space()
    local x = left + math.floor((right - left - width) / 2)
    if x < left + 4 then
        x = left + 4
    end
    frame:SetPos(x, 50)
    return x, left, right
end

function Cc_helper_status_open()
    if g.settings.cc_helper.use == 0 then
        return
    end
    local accountwarehouse = ui.GetFrame("accountwarehouse")
    if not accountwarehouse then
        return
    end
    local cols = Cc_helper_status_fit_cols()
    local rows = math.ceil(#g.cc_helper_status_rows / cols)
    local width = cols * g.cc_helper_status_cell_w + 20
    -- カードは色(3 枠)ごとのまとまりで、幅に入るだけ並べて折り返す
    local group_w = 3 * g.cc_helper_status_card_step + g.cc_helper_status_card_gap
    local card_groups = math.max(1, math.floor((width - 20 + g.cc_helper_status_card_gap) / group_w))
    local card_line_h = g.cc_helper_status_card_icon + 18
    local card_lines = math.ceil(g.cc_helper_status_card_count / 3 / card_groups)
    local height = g.cc_helper_status_title_h + rows * g.cc_helper_status_cell_h + g.cc_helper_status_card_h +
                       (card_lines - 1) * card_line_h + 10
    local frame = ui.CreateNewFrame("notice_on_pc", addon_name_lower .. "cch_status", 0, 0, width, height)
    AUTO_CAST(frame)
    frame:RemoveAllChild()
    frame:SetSkinName("test_frame_low")
    frame:Resize(width, height)
    frame:SetLayerLevel(95)
    frame:EnableMove(0)
    g.block_click_through(frame)
    local title = frame:CreateOrGetControl("richtext", "title", 10, 7, width - 20, 20)
    AUTO_CAST(title)
    for i, row in ipairs(g.cc_helper_status_rows) do
        local col = (i - 1) % cols
        local line = math.floor((i - 1) / cols)
        local cx = 10 + col * g.cc_helper_status_cell_w
        local cy = g.cc_helper_status_title_h + line * g.cc_helper_status_cell_h
        local label = frame:CreateOrGetControl("richtext", "label_" .. row.key, cx, cy, g.cc_helper_status_cell_w, 14)
        AUTO_CAST(label)
        label:SetText("{ol}{s12}" .. row.label)
        local icon_x = cx + math.floor((g.cc_helper_status_cell_w - g.cc_helper_status_icon) / 2)
        local pic = frame:CreateOrGetControl("picture", "icon_" .. row.key, icon_x, cy + 15, g.cc_helper_status_icon,
            g.cc_helper_status_icon)
        AUTO_CAST(pic)
        pic:SetEnableStretch(1)
        local state = frame:CreateOrGetControl("richtext", "state_" .. row.key, cx, cy + 17 + g.cc_helper_status_icon,
            g.cc_helper_status_cell_w, 16)
        AUTO_CAST(state)
    end
    -- 通常のカード 12 枠の段(色ごとに 3 枠ずつ、間を少し空ける)
    local card_y = g.cc_helper_status_title_h + rows * g.cc_helper_status_cell_h
    local card_label = frame:CreateOrGetControl("richtext", "card_label", 10, card_y, width - 20, 14)
    AUTO_CAST(card_label)
    for i = 1, g.cc_helper_status_card_count do
        local group = math.floor((i - 1) / 3)
        local cx = 10 + (group % card_groups) * group_w + ((i - 1) % 3) * g.cc_helper_status_card_step
        local cy = card_y + math.floor(group / card_groups) * card_line_h
        local pic = frame:CreateOrGetControl("picture", "card_" .. i, cx, cy + 17, g.cc_helper_status_card_icon,
            g.cc_helper_status_card_icon)
        AUTO_CAST(pic)
        pic:SetEnableStretch(1)
        local lv = frame:CreateOrGetControl("richtext", "card_lv_" .. i, cx, cy + 19 + g.cc_helper_status_card_icon,
            g.cc_helper_status_card_step, 14)
        AUTO_CAST(lv)
    end
    frame:SetUserValue("WAIT", 0)
    frame:SetUserValue("SIG", "")
    frame:SetUserValue("PLACED_X", -1)
    frame:SetUserValue("COLS", cols)
    frame:ShowWindow(0)
    -- 倉庫の窓は OPEN_DLG_ACCOUNTWAREHOUSE の直後にはまだ出ていないことがあるので、更新の中で待つ
    frame:RunUpdateScript("Cc_helper_status_update", 1.0)
    Cc_helper_status_update(frame)
end

-- インベントリの幅が変わったとき(g.INV_WIDTH_FOLLOWERS)。列の数が変わるので組み直す
function Cc_helper_status_on_width()
    local frame = ui.GetFrame(addon_name_lower .. "cch_status")
    if frame and frame:IsVisible() == 1 then
        Cc_helper_status_open()
    end
end

function Cc_helper_status_close()
    local frame = ui.GetFrame(addon_name_lower .. "cch_status")
    if frame then
        frame:StopUpdateScript("Cc_helper_status_update")
        frame:ShowWindow(0)
    end
end

function Cc_helper_status_update(frame)
    frame = frame or ui.GetFrame(addon_name_lower .. "cch_status")
    if not frame then
        return 0
    end
    local accountwarehouse = ui.GetFrame("accountwarehouse")
    if not accountwarehouse or accountwarehouse:IsVisible() == 0 then
        frame:ShowWindow(0)
        -- 開いた直後は出るまで少し待つ。一度出た後に閉じたなら止める
        local wait = frame:GetUserIValue("WAIT")
        if frame:GetUserValue("SHOWN") == "1" or wait >= 5 then
            frame:SetUserValue("SHOWN", "0")
            return 0
        end
        frame:SetUserValue("WAIT", wait + 1)
        return 1
    end
    local char_data = g.cc_helper_settings and g.cc_helper_settings[g.cid]
    if not char_data then
        frame:ShowWindow(0)
        return 1
    end
    -- 作ったときはまだインベントリの幅が反映されていないことがある(ログイン後に初めて開いたとき)。
    -- 置く直前に列の数が合わなくなっていれば組み直す
    if frame:GetUserIValue("PLACED_X") < 0 and frame:GetUserIValue("COLS") ~= Cc_helper_status_fit_cols() then
        Cc_helper_status_open()
        return 1
    end
    Cc_helper_ensure_sets(char_data)
    local items = char_data.items
    local wh_list = session.GetEtcItemList(IT_ACCOUNT_WAREHOUSE)
    local gem_counts = Cc_helper_status_socketed_gems()
    local jp = g.lang == "Japanese"
    local sig = {}
    local ok_count, target_count = 0, 0
    for _, row in ipairs(g.cc_helper_status_rows) do
        local item_data = items[row.key]
        local status = Cc_helper_status_of(row, item_data, wh_list, gem_counts)
        local view = g.cc_helper_status_text[status]
        if status ~= "unset" and status ~= "eco" then
            target_count = target_count + 1
            if view.ok then
                ok_count = ok_count + 1
            end
        end
        sig[#sig + 1] = row.key .. "=" .. status
        local pic = GET_CHILD(frame, "icon_" .. row.key)
        local image, name = Cc_helper_status_icon_of(item_data)
        if pic then
            AUTO_CAST(pic)
            if image and image ~= "None" then
                pic:SetImage(image)
                pic:ShowWindow(1)
                -- 期待どおりでない物は暗くして目立たせない(文字の色で知らせる)
                pic:SetColorTone(view.ok and "FFFFFFFF" or "FF707070")
                pic:SetTextTooltip("{ol}" .. row.label .. "{nl}" .. (name or ""))
            else
                pic:ShowWindow(0)
            end
        end
        local state = GET_CHILD(frame, "state_" .. row.key)
        if state then
            AUTO_CAST(state)
            state:SetText(string.format("{ol}{s12}{%s}%s{/}", view.color, jp and view.jp or view.en))
        end
    end
    local card_match, card_compared, card_preset, card_sig = Cc_helper_status_update_cards(frame, char_data, jp)
    sig[#sig + 1] = string.format("card=%s(preset%d %d/%d)", card_sig, card_preset, card_match, card_compared)
    local title = GET_CHILD(frame, "title")
    if title then
        AUTO_CAST(title)
        local all_ok = ok_count == target_count
        title:SetText(string.format("{ol}{s14}[CCH] %s %d  {%s}%d / %d{/}", jp and "装備の状態  セット" or
                                        "Equipment  Set", char_data.current or 1, all_ok and "#7CFC00" or "#FF6347",
            ok_count, target_count))
    end
    -- 置くのは開いて最初の 1 回だけ。出そろった後のインベントリは右端から 4 だけ内側に止まる
    -- (実機: 1230 → 1226)ので、毎回置き直すと開いた直後に 2 だけ横へ動いて見えた
    frame:SetUserValue("SHOWN", "1")
    if frame:GetUserIValue("PLACED_X") < 0 then
        local x, left, right = Cc_helper_status_place(frame)
        frame:SetUserValue("PLACED_X", x)
        g.vlog("[CCH] 装備の状態の位置 x=%d (倉庫の右端=%d インベントリの左端=%d 幅=%d)", x, left, right,
            frame:GetWidth())
    end
    frame:ShowWindow(1)
    -- 状態が変わったときだけ出す(1 秒ごとに来るので)
    local sig_text = table.concat(sig, " ")
    if frame:GetUserValue("SIG") ~= sig_text then
        frame:SetUserValue("SIG", sig_text)
        g.vlog("[CCH] 装備の状態 セット%d %d/%d: %s", char_data.current or 1, ok_count, target_count, sig_text)
    end
    return 1
end
-- cc_helper_status ここまで
