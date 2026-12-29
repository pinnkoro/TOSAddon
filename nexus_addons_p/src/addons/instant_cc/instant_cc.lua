-- Instant CC ここから
g.instant_cc = {
    wait = nil,
    do_cc = nil,
    layer = 1
}
function Instant_cc_save_settings()
    g.save_json(g.instant_cc_path, g.instant_cc_settings)
end

function Instant_cc_load_settings()
    g.instant_cc_path = string.format("../addons/%s/%s/instant_cc.json", addon_name_lower, g.active_id)
    local changed = false
    local settings = g.load_json(g.instant_cc_path)
    if not settings then
        settings = {
            characters = {},
            per_barracks = false
        }
        changed = true
    end
    g.instant_cc_settings = settings
    if changed then
        Instant_cc_save_settings()
    end
end

function instant_cc_on_init()
    if not g.instant_cc_settings then
        Instant_cc_load_settings()
    end
    g.instant_cc.do_cc = nil
    g.instant_cc.wait = nil
    _G["norisan"] = _G["norisan"] or {}
    _G["norisan"]["HOOKS"] = _G["norisan"]["HOOKS"] or {}
    if not _G["norisan"]["HOOKS"]["BARRACK_START_FRAME_OPEN"] then
        _G["norisan"]["HOOKS"]["BARRACK_START_FRAME_OPEN"] = addon_name
        Instant_cc_hook_BARRACK_START_FRAME_OPEN()
    end
    if _G["BARRACK_CHARLIST_ON_INIT"] and _G["current_layer"] then
        g.instant_cc.layer = _G["current_layer"]
    end
    _G["INSTANTCC_ON_INIT"] = instant_cc_on_init
    if g.settings.instant_cc.use == 0 then
        _G["INSTANTCC_DO_CC"] = nil
        _G["INSTANTCC_APPS_TRY_MOVE_BARRACK"] = nil
        return
    else
        _G["INSTANTCC_DO_CC"] = Instant_cc_do_cc
        _G["INSTANTCC_APPS_TRY_MOVE_BARRACK"] = Instant_cc_APPS_TRY_MOVE_BARRACK_
    end
    local acc_info = session.barrack.GetMyAccount()
    local barrack_count = acc_info:GetBarrackPCCount() -- ゲーム起動直後はtonumber(0)
    Instant_cc_save_char_data(acc_info, barrack_count)
end

function Instant_cc_APPS_TRY_LEAVE_(type)
    if g.instant_cc.do_cc or g.get_map_type() ~= "City" then
        APPS_TRY_LEAVE("Barrack")
        return
    end
    Instant_cc_APPS_TRY_MOVE_BARRACK_(nil, nil, nil, 0)
end

function Instant_cc_APPS_TRY_MOVE_BARRACK_(frame, msg, str, barrack_layer)
    if barrack_layer == 0 then
        barrack_layer = g.instant_cc.layer
    end
    local context = ui.CreateContextMenu("instant_cc_select_character", "{ol}Barrack Charactor List", 0, 0, 0, 0)
    ui.AddContextMenuItem(context, "Return To Barrack", "Instant_cc_do_cc()")
    if not g.instant_cc_settings.per_barracks then
        for i = 1, #g.instant_cc_sorted_list do
            local info = g.instant_cc_sorted_list[i]
            local str = Instant_cc_menu_label(info)
            ui.AddContextMenuItem(context, str, string.format("Instant_cc_do_cc('%s',%d)", info.cid, info.layer))
        end
    else
        ui.AddContextMenuItem(context, "Barrack 1",
            string.format("Instant_cc_APPS_TRY_MOVE_BARRACK_(nil, nil, nil, %d)", 1))
        ui.AddContextMenuItem(context, "Barrack 2",
            string.format("Instant_cc_APPS_TRY_MOVE_BARRACK_(nil, nil, nil, %d)", 2))
        ui.AddContextMenuItem(context, "Barrack 3",
            string.format("Instant_cc_APPS_TRY_MOVE_BARRACK_(nil, nil, nil, %d)", 3))
        for i = 1, #g.instant_cc_sorted_list do
            local info = g.instant_cc_sorted_list[i]
            local layer = info.layer
            if barrack_layer == layer then
                local str = Instant_cc_menu_label(info)
                ui.AddContextMenuItem(context, str, string.format("Instant_cc_do_cc('%s',%d)", info.cid, info.layer))
            end
        end
    end
    ui.OpenContextMenu(context)
end

-- キャラ選択メニューの 1 行("Lv480 名前 (職業)")。CC Helper の「搬入してキャラチェンジ」も同じ表示にするので共有する。
function Instant_cc_menu_label(info)
    local job_cls = GetClassByType("Job", info.jobid)
    local job_name = job_cls and GET_JOB_NAME(job_cls, info.gender) or ""
    job_name = string.gsub(dic.getTranslatedStr(job_name), "{s18}", "")
    return "Lv" .. tostring(info.level) .. " " .. tostring(info.name) .. " (" .. job_name .. ")          "
end

function Instant_cc_do_cc(cid, layer)
    if cid then
        g.instant_cc.do_cc = {
            cid = cid,
            layer = layer
        }
    end
    if Indun_list_viewer_CHECK_ALERT("Barrack") then
        return
    end
    APPS_TRY_LEAVE("Barrack")
end

function Instant_cc_settings_frame_init()
    local settings = ui.CreateNewFrame("chat_memberlist", addon_name_lower .. "instant_cc_settings")
    AUTO_CAST(settings)
    g.block_click_through(settings)
    -- 位置は g.settings_frame_pos に任せる(一覧が開いていなければ画面中央)。
    -- **素で list_frame:GetX() を呼ばないこと。** Addons Menu のショートカットから
    -- 開くと一覧は開いておらず nil で落ちる = 空の窓が出る(g.settings_frame_pos のコメント)。
    settings:SetPos(g.settings_frame_pos(340, 260))
    settings:EnableHitTest(1)
    settings:SetLayerLevel(999)
    settings:SetSkinName("test_frame_low")
    local width = 0
    local title = settings:CreateOrGetControl("richtext", "title", 20, 10, 10, 30)
    AUTO_CAST(title)
    title:SetText("{#000000}{s20}instant CC Settings")
    width = width + 20 + title:GetWidth() + 40
    local close = settings:CreateOrGetControl("button", "close", 0, 0, 20, 20)
    AUTO_CAST(close)
    close:SetImage("testclose_button")
    close:SetGravity(ui.RIGHT, ui.TOP)
    close:SetEventScript(ui.LBUTTONUP, "Instant_cc_settings_frame_close")
    local gb = settings:CreateOrGetControl("groupbox", "gb", 10, 40, 100, 100)
    AUTO_CAST(gb)
    gb:SetSkinName("bg")
    gb:RemoveAllChild()
    local per_barracks = gb:CreateOrGetControl("checkbox", "per_barracks", 10, 5, 100, 30)
    AUTO_CAST(per_barracks)
    per_barracks:SetText(g.lang == "Japanese" and "{ol}チェックするとバラックごとに表示" or
                             "{ol}Check to display per barracks")
    per_barracks:SetCheck(g.instant_cc_settings.per_barracks and 1 or 0)
    per_barracks:SetEventScript(ui.LBUTTONUP, "Instant_cc_setting")
    width = per_barracks:GetWidth() + 40
    settings:Resize(width, 90)
    gb:Resize(settings:GetWidth() - 20, 40)
    settings:ShowWindow(1)
    g.esc_register_destroy(addon_name_lower .. "instant_cc_settings")
end

function Instant_cc_settings_frame_close(frame)
    local frame_name = addon_name_lower .. "instant_cc_settings"
    ui.DestroyFrame(frame_name)
end

function Instant_cc_setting(frame, ctrl)
    local is_check = ctrl:IsChecked()
    if is_check == 1 then
        g.instant_cc_settings.per_barracks = true
    else
        g.instant_cc_settings.per_barracks = false
    end
    Instant_cc_save_settings()
end

function Instant_cc_save_char_data(acc_info, barrack_count)
    local characters = g.instant_cc_settings.characters
    local pc_count = acc_info:GetPCCount() -- 毎回同じレイヤーのキャラは順番を取得
    for i = 0, pc_count - 1 do
        local pc_info = acc_info:GetPCByIndex(i)
        if pc_info then
            local pc_cid = pc_info:GetCID()
            local pc_apc = pc_info:GetApc()
            if pc_apc then
                local pc_name = pc_apc:GetName()
                characters[pc_name] = {
                    name = pc_name,
                    layer = g.instant_cc.layer,
                    order = i,
                    jobid = (acc_info:GetByStrCID(pc_cid) and acc_info:GetByStrCID(pc_cid):GetRepID()) or
                        pc_apc:GetJob(),
                    gender = pc_apc:GetGender(),
                    level = pc_apc:GetLv(),
                    cid = pc_cid
                }
            end
        end
    end
    if barrack_count > 0 then -- ゲーム起動直後はカウント0なので、2回目以降動かす
        local barrack_chars = {}
        for i = 0, barrack_count - 1 do
            local pc_info = acc_info:GetBarrackPCByIndex(i)
            if pc_info then
                barrack_chars[pc_info:GetName()] = true
            end
        end
        local chars_to_delete = {}
        for char_name, _ in pairs(characters) do
            if not barrack_chars[char_name] then
                table.insert(chars_to_delete, char_name)
            end
        end
        if #chars_to_delete > 0 then
            for _, char_name in ipairs(chars_to_delete) do
                characters[char_name] = nil
            end
        end
    end
    Instant_cc_save_settings()
    Instant_cc_sort_char_data()
end

function Instant_cc_sort_char_data()
    g.instant_cc_sorted_list = {}
    for _, char_data in pairs(g.instant_cc_settings.characters) do
        table.insert(g.instant_cc_sorted_list, char_data)
    end
    local function dabble_sort(a, b)
        if a.layer == b.layer then
            return a.order < b.order
        else
            return a.layer < b.layer
        end
    end
    table.sort(g.instant_cc_sorted_list, dabble_sort)
end

function Instant_cc_hook_BARRACK_START_FRAME_OPEN()
    g.FUNCS = g.FUNCS or {}
    local origin_func_name = "BARRACK_START_FRAME_OPEN"
    if _G[origin_func_name] then
        if not g.FUNCS[origin_func_name] then
            g.FUNCS[origin_func_name] = _G[origin_func_name]
        end
        _G[origin_func_name] = Instant_cc_BARRACK_START_FRAME_OPEN
    end
end

function Instant_cc_BARRACK_START_FRAME_OPEN(...)
    local frame = select(1, ...)
    if not frame then
        return
    end
    local original_func = g.FUNCS["BARRACK_START_FRAME_OPEN"]
    local result
    if original_func then
        result = original_func(...)
    end
    local barrack_gamestart = ui.GetFrame("barrack_gamestart")
    local hidelogin = GET_CHILD_RECURSIVELY(barrack_gamestart, "hidelogin")
    hidelogin:SetCheck(1)
    if g.instant_cc.do_cc then
        g.instant_cc.wait = g.instant_cc.wait or {
            tick = 0
        }
        -- 層を切り替えている間に素がこの窓を閉じて開き直すことがあるので、待っている途中なら掛け直す
        if not g.instant_cc.wait.entered then
            barrack_gamestart:StopUpdateScript("Instant_cc_poll")
            barrack_gamestart:RunUpdateScript("Instant_cc_poll", 0.2)
        end
    end
    return result
end

-- バラックで目的のキャラが選ばれるまでの待ち方。単位は Instant_cc_poll の回数(0.2 秒に 1 回)。
--
-- **層の切り替えを毎回送り直さないこと。** 以前は 0.2 秒ごとに層の切り替えからやり直し、
-- キャラ数ぶん(15 人なら約 3 秒)で諦めていた。2026-12-29 のクライアントから高い確率で
-- 間に合わなくなった。素の画面も、層を切り替えたら最大 5 秒は次の切り替えを受け付けない
-- (barrack_charlist.lua の SELECT_BARRACK_LAYER)ので、送り直しはそれに合わせる。
g.instant_cc.layer_ticks = 25 -- 5 秒
g.instant_cc.select_ticks = 5 -- 1 秒
g.instant_cc.limit_ticks = 100 -- 20 秒

function Instant_cc_poll(barrack_gamestart)
    local do_cc = g.instant_cc.do_cc
    local wait = g.instant_cc.wait
    if not do_cc or not wait or wait.entered then
        return 0
    end
    wait.tick = wait.tick + 1
    if wait.tick > g.instant_cc.limit_ticks then
        g.vlog("[ICC] 時間切れ cid=%s layer=%s state=%s", tostring(do_cc.cid), tostring(do_cc.layer),
            tostring(wait.state))
        -- バラックに居るまま知らせる(ログイン画面へ戻すと、手動で選ぶのに入り直しになる)
        g.instant_cc.do_cc = nil
        g.instant_cc.wait = nil
        ui.SysMsg(g.lang == "Japanese" and
                      "キャラクターの自動取得に失敗しました{nl}手動で選択してください" or
                      "Failed to automatically retrieve the character{nl}Please select manually")
        return 0
    end
    local loaded = barrack.GetBarrackPCInfoByCID(do_cc.cid) ~= nil
    if wait.tick == 1 or (not loaded and wait.tick - wait.layer_tick >= g.instant_cc.layer_ticks) then
        g.vlog("[ICC] 層を切り替える tick=%d cid=%s layer=%s loaded=%s", wait.tick, tostring(do_cc.cid),
            tostring(do_cc.layer), tostring(loaded))
        wait.layer_tick = wait.tick
        barrack.SelectBarrackLayer(do_cc.layer)
        return 1 -- 切り替えの結果は次の回に見る
    end
    local start_char = loaded and barrack.GetGameStartAccount() or nil
    local start_cid = start_char and start_char:GetCID() or nil
    local state = not loaded and "未読込" or start_cid == do_cc.cid and "選択済" or "別のキャラを選択中"
    if state ~= wait.state then
        g.vlog("[ICC] %s tick=%d start_cid=%s", state, wait.tick, tostring(start_cid))
        wait.state = state
    end
    if not loaded then
        return 1
    end
    if start_cid == do_cc.cid then
        wait.entered = true
        BARRACK_TO_GAME()
        return 0
    end
    if not wait.select_tick or wait.tick - wait.select_tick >= g.instant_cc.select_ticks then
        wait.select_tick = wait.tick
        barrack.SelectCharacterByCID(do_cc.cid)
    end
    return 1
end
-- Instant CC ここまで

