-- continue_reinforce ここから
--
-- 2026-12-25 のパッチで女神装備マネージャー（addon.ipf/goddess_equip_manager/goddess_equip_manager.lua）の
-- 強化タブが作り直された。古い素との違いと、それに合わせた掛け先:
--
-- * 古い素は結果演出の後に `_END_REFORGE_REINFORCE_EXEC` を呼び、「確認」ボタン（ref_ok_reinforce /
--   GODDESS_MGR_REINFORCE_CLEAR_BTN）を押すまで次の強化を受け付けなかった。新しい素ではどちらも消え、
--   結果は ON_SUCCESS_REFORGE_REINFORCE_EXEC / ON_FAILED_REFORGE_REINFORCE_EXEC → （local）
--   GODDESS_MGR_REINFORCE_RESULT が受け、強化欄の作り直しまで自分で済ませる。そのあと演出の長さだけ待って
--   ReserveScript で GODDESS_MGR_FINISH_REINFORCE_RESULT(serial) を呼び、そこで初めて受付中の印
--   （local の reinforceRequest）を外す。
--   → 「強化 1 回が終わった」合図は GODDESS_MGR_FINISH_REINFORCE_RESULT の後ろに掛ける。それより前に
--     次の強化を呼ぶと、素の GODDESS_MGR_REFORGE_REINFORCE_EXEC が reinforceRequest を見て黙って捨てる。
-- * 成否は古い素では frame の 'REINFORCE_RESULT' に入っていたが、新しい素は書かない。
--   ON_SUCCESS_ / ON_FAILED_ の後ろに掛けて、こちらで覚える。
-- * 要求がサーバーに届かず捨てられたとき（REQUEST_DROP_WATCH）は ON_REJECTED_REFORGE_REINFORCE_EXEC が来て、
--   FINISH は来ない。連続強化はそこで止める。
-- * 「強化欄をクリアする」処理は GODDESS_MGR_REFORGE_REINFORCE_UPDATE(frame, selections) になった
--   （GODDESS_MGR_REFORGE_REINFORCE_CLEAR(frame) も中身はこれを呼ぶだけで、is_success 引数は無くなった）。
--   第 2 引数に { [補助剤の GUID] = 個数 } を渡すと、作り直した補助剤の一覧にその選択を復元してくれる。
--   補助剤の自動選択はこれに選択を渡す形にした（素の一覧の作り方に手を入れない）。
-- * 受付中かどうか（local の reinforceRequest）は外から読めない。素の（local）
--   GODDESS_MGR_REFRESH_REINFORCE_ACTION が受付中だけ reinf_no_msgbox を SetEnable(0) にするので、
--   それを受付中の印として読む（Continue_reinforce_is_busy）。
-- * 主材料は新しい素では足りていれば最初から選択済み（GODDESS_MGR_MATERIAL_ROW）で、「登録」ボタンは無い。
--   材料不足などで強化できないときは、素が ref_do_reinforce を SetEnable(0) にする。
--
-- 窓の作りも変わった（1060x722。強化タブは ref_reinforce_bg 1010x548）。操作パネルは
-- ref_reinforce_bg の下段（reinf_no_msgbox と ref_do_reinforce の間の空き）に置く。
-- ref_reinforce_bg は tabname 付きなので、別のタブへ移ると素が一緒に隠す。

g.continue_reinforce = {
    use = true,
    rf_count = 0,
    limit_clear = false,
    is_first = false,
    delay = 0.1,
    count = 0,
    premium_mat = false,
    normal_mat = false,
    last_result = nil,
    cancel_pending = false,
    inv_tbl = {}
}

function continue_reinforce_on_init()
    if g.settings.continue_reinforce.use == 0 then
        return
    end
    g.setup_hook_and_event(g.addon, "GODDESS_MGR_TAB_CHANGE", "Continue_reinforce_GODDESS_MGR_TAB_CHANGE", true)
    g.setup_hook_and_event(g.addon, "GODDESS_EQUIP_MANAGER_OPEN", "Continue_reinforce_GODDESS_EQUIP_MANAGER_OPEN", true)
    g.setup_hook_and_event(g.addon, "GODDESS_EQUIP_MANAGER_CLOSE", "Continue_reinforce_GODDESS_EQUIP_MANAGER_CLOSE", true)
    g.setup_hook_and_event(g.addon, "GODDESS_MGR_REFORGE_REG_ITEM", "Continue_reinforce_GODDESS_MGR_REFORGE_REG_ITEM",
        true)
    g.setup_hook_and_event(g.addon, "GODDESS_MGR_REFORGE_ITEM_REMOVE",
        "Continue_reinforce_GODDESS_MGR_REFORGE_ITEM_REMOVE", true)
    g.setup_hook_and_event(g.addon, "GODDESS_MGR_REFORGE_TAB_CHANGE",
        "Continue_reinforce_GODDESS_MGR_REFORGE_TAB_CHANGE", true)
    -- 結果の受け取りと「1 回が終わった」合図（冒頭のコメント）
    g.setup_hook_and_event(g.addon, "ON_SUCCESS_REFORGE_REINFORCE_EXEC",
        "Continue_reinforce_ON_SUCCESS_REFORGE_REINFORCE_EXEC", true)
    g.setup_hook_and_event(g.addon, "ON_FAILED_REFORGE_REINFORCE_EXEC",
        "Continue_reinforce_ON_FAILED_REFORGE_REINFORCE_EXEC", true)
    g.setup_hook_and_event(g.addon, "ON_REJECTED_REFORGE_REINFORCE_EXEC",
        "Continue_reinforce_ON_REJECTED_REFORGE_REINFORCE_EXEC", true)
    g.setup_hook_and_event(g.addon, "GODDESS_MGR_FINISH_REINFORCE_RESULT",
        "Continue_reinforce_GODDESS_MGR_FINISH_REINFORCE_RESULT", true)
end

-- 素が強化の要求を受付中か。新しい素の（local）GODDESS_MGR_REFRESH_REINFORCE_ACTION は
-- reinf_no_msgbox:SetEnable(busy and 0 or 1) とするので、それを読む。
function Continue_reinforce_is_busy(frame)
    if frame == nil then
        return false
    end
    local reinf_no_msgbox = GET_CHILD_RECURSIVELY(frame, 'reinf_no_msgbox')
    return reinf_no_msgbox ~= nil and reinf_no_msgbox:IsEnable() == 0
end

-- 素の（local）GODDESS_MGR_IS_REINFORCE_TAB と同じ判定
function Continue_reinforce_is_reinforce_tab(frame)
    if frame == nil then
        return false
    end
    local main_tab = GET_CHILD_RECURSIVELY(frame, 'main_tab')
    local reforge_tab = GET_CHILD_RECURSIVELY(frame, 'reforge_tab')
    return main_tab ~= nil and reforge_tab ~= nil and main_tab:GetSelectItemIndex() == 0 and
               reforge_tab:GetSelectItemIndex() == 0
end

function Continue_reinforce_auto_mat_on()
    return g.continue_reinforce.normal_mat or g.continue_reinforce.premium_mat
end

function Continue_reinforce_remove_panel(frame)
    local parent = frame and GET_CHILD_RECURSIVELY(frame, 'ref_reinforce_bg')
    if parent == nil then
        return
    end
    parent:RemoveChild("continue_reinforce_gbox")
    parent:RemoveChild("continue_reinforce_cancel")
end

function Continue_reinforce_GODDESS_MGR_TAB_CHANGE()
    local goddess_equip_manager = ui.GetFrame('goddess_equip_manager')
    local main_tab = GET_CHILD_RECURSIVELY(goddess_equip_manager, 'main_tab')
    local tab_index = main_tab:GetSelectItemIndex()
    if tab_index == 0 then
        Continue_reinforce_GODDESS_EQUIP_MANAGER_OPEN()
    else
        Continue_reinforce_reset_loop(goddess_equip_manager)
        Continue_reinforce_remove_panel(goddess_equip_manager)
    end
end

function Continue_reinforce_GODDESS_EQUIP_MANAGER_OPEN()
    local goddess_equip_manager = ui.GetFrame('goddess_equip_manager')
    local parent = GET_CHILD_RECURSIVELY(goddess_equip_manager, 'ref_reinforce_bg')
    local reinf_no_msgbox = GET_CHILD_RECURSIVELY(goddess_equip_manager, 'reinf_no_msgbox')
    if parent == nil or reinf_no_msgbox == nil then
        if not g.continue_reinforce.warned_layout then
            g.continue_reinforce.warned_layout = true
            g.vlog("{#FF6347}continue_reinforce: 強化タブの部品 ref_reinforce_bg / reinf_no_msgbox が見つからない。" ..
                       "操作パネルを出さない{/}")
        end
        return
    end
    local enabled = g.continue_reinforce.use and g.settings.continue_reinforce.use == 1
    AUTO_CAST(reinf_no_msgbox)
    -- 連続強化中に確認ダイアログが出ると止まるので、ON の間は「確認窓を省略」を入れておく
    reinf_no_msgbox:SetCheck(enabled and 1 or 0)
    local use_toggle = parent:CreateOrGetControl('picture', "continue_reinforce_toggle", 198, 502, 50, 25)
    AUTO_CAST(use_toggle)
    use_toggle:SetImage(g.continue_reinforce.use and "test_com_ability_on" or "test_com_ability_off")
    use_toggle:SetEnableStretch(1)
    use_toggle:EnableHitTest(1)
    use_toggle:SetTextTooltip(g.lang == "Japanese" and "{ol}ON/Continue Reinfoceを使用" or
                                  "{ol}ON/Use Continue Reinforce")
    use_toggle:SetEventScript(ui.LBUTTONUP, "Continue_reinforce_setting_change")
    Continue_reinforce_remove_panel(goddess_equip_manager)
    if not enabled then
        return
    end
    local cancel = parent:CreateOrGetControl("button", "continue_reinforce_cancel", 710, 496, 110, 36)
    AUTO_CAST(cancel)
    cancel:SetEventScript(ui.LBUTTONDOWN, "Continue_reinforce_stop_script")
    cancel:SetSkinName("test_red_button")
    cancel:SetText("{@st41b}{s16}Cancel")

    local gbox = parent:CreateOrGetControl("groupbox", "continue_reinforce_gbox", 300, 486, 310, 60)
    AUTO_CAST(gbox)
    gbox:SetSkinName("None")
    gbox:RunUpdateScript("Continue_reinforce_run_update_script", 0.5)
    g.continue_reinforce.inv_tbl = {}
    gbox:SetUserValue("IESID", "None")
    local clear = gbox:CreateOrGetControl("button", "clear", 0, 0, 60, 28)
    AUTO_CAST(clear)
    clear:SetText("{ol}clear")
    clear:SetSkinName("test_red_button")
    clear:SetTextTooltip(g.lang == "Japanese" and "{ol}強化回数制限をクリアーします" or
                             "{ol}Clear the reinforcement count limit")
    clear:SetEventScript(ui.LBUTTONUP, "Continue_reinforce_setting_change")
    local normal = gbox:CreateOrGetControl("button", "normal", 62, 0, 60, 28)
    AUTO_CAST(normal)
    normal:SetText("{ol}{s13}normal")
    normal:SetSkinName("relic_btn_purple")
    normal:SetTextTooltip(g.lang == "Japanese" and "{ol}強化補助剤をセットします" or
                              "{ol}Set the reinforcement aid")
    normal:SetEventScript(ui.LBUTTONUP, "Continue_reinforce_mat_select")
    local premium = gbox:CreateOrGetControl("button", "premium", 124, 0, 60, 28)
    AUTO_CAST(premium)
    premium:SetText("{ol}{s10}Premium")
    premium:SetSkinName("baseyellow_btn")
    premium:SetTextTooltip(g.lang == "Japanese" and "{ol}プレミアム強化補助剤をセットします" or
                               "{ol}Set the Premium Reinforcement Aid")
    premium:SetEventScript(ui.LBUTTONUP, "Continue_reinforce_mat_select")
    -- 数字ボタンは 1〜5, 10, 15, 20, 25, 30 を 1 列に並べる（下段の高さが 60 しか無いため）
    local text = 1
    for i = 0, 9 do
        local number = gbox:CreateOrGetControl("button", "number" .. i, 30 * i, 32, 30, 26)
        AUTO_CAST(number)
        number:SetEventScript(ui.LBUTTONDOWN, "Continue_reinforce_count_input")
        number:SetEventScriptArgNumber(ui.LBUTTONDOWN, text)
        number:SetText("{ol}" .. text)
        if i >= 4 then
            text = text + 5
        else
            text = text + 1
        end
    end
    local clear_toggle = gbox:CreateOrGetControl('picture', "clear_toggle", 190, 0, 50, 28)
    AUTO_CAST(clear_toggle)
    clear_toggle:SetImage(g.continue_reinforce.limit_clear and "test_com_ability_on" or "test_com_ability_off")
    clear_toggle:SetEnableStretch(1)
    clear_toggle:EnableHitTest(1)
    clear_toggle:SetTextTooltip(g.lang == "Japanese" and "{ol}ON/回数制限到達時に制限をクリアーします" or
                                    "{ol}upon reaching the limit")
    clear_toggle:SetEventScript(ui.LBUTTONUP, "Continue_reinforce_setting_change")
    local count_edit = gbox:CreateOrGetControl('edit', 'count_edit', 245, 0, 55, 28)
    AUTO_CAST(count_edit)
    count_edit:SetFontName("white_16_ol")
    count_edit:SetTextAlign("center", "center")
    count_edit:SetText(g.continue_reinforce.rf_count ~= 0 and "{ol}" .. g.continue_reinforce.rf_count or "")
    count_edit:SetNumberMode(0)
    count_edit:SetMaxLen(2)
    count_edit:SetTypingScp("Continue_reinforce_count_input")
    count_edit:SetTextTooltip(g.lang == "Japanese" and "{ol}強化回数制限" or "{ol}Continuous Reinforcement Limit")
end

function Continue_reinforce_setting_change(frame, ctrl)
    local ctrl_name = ctrl:GetName()
    if ctrl_name == "continue_reinforce_toggle" then
        g.continue_reinforce.use = not g.continue_reinforce.use
        if not g.continue_reinforce.use then
            Continue_reinforce_reset_loop(ui.GetFrame('goddess_equip_manager'))
        end
        g.vlog("continue_reinforce: ON/OFF を切り替えた use=%s", tostring(g.continue_reinforce.use))
    elseif ctrl_name == "clear" then
        g.continue_reinforce.rf_count = 0
        local format_string
        local limit_text
        if g.lang == "Japanese" then
            format_string = "強化制限回数を %s に設定しました"
            limit_text = "無制限"
        else
            format_string = "Continuous Reinforcement Limit set to %s"
            limit_text = "Unlimited"
        end
        local msg = string.format(format_string, limit_text)
        imcAddOn.BroadMsg("NOTICE_Dm_Bell", msg, 2.5)
    elseif ctrl_name == "clear_toggle" then
        g.continue_reinforce.limit_clear = not g.continue_reinforce.limit_clear
    end
    Continue_reinforce_GODDESS_EQUIP_MANAGER_OPEN()
end

function Continue_reinforce_count_input(parent, ctrl, str, num)
    if ctrl:GetName() ~= "count_edit" then
        local count_edit = GET_CHILD(parent, "count_edit")
        count_edit:SetText("{ol}" .. num)
        g.continue_reinforce.rf_count = num
    else
        local number_text = string.gsub(ctrl:GetText(), "%D", "")
        number_text = tonumber(number_text)
        if number_text then
            g.continue_reinforce.rf_count = number_text
        else
            g.continue_reinforce.rf_count = 0
        end
    end
    g.continue_reinforce.is_first = false
    ctrl:StopUpdateScript("Continue_reinforce_save_settings_reserve")
    ctrl:RunUpdateScript("Continue_reinforce_save_settings_reserve", 0.5)
end

function Continue_reinforce_save_settings_reserve(ctrl)
    Continue_reinforce_GODDESS_EQUIP_MANAGER_OPEN()
    local count_text
    if g.continue_reinforce.rf_count == 0 then
        count_text = g.lang == "Japanese" and "無制限" or "Unlimited"
    else
        count_text = g.continue_reinforce.rf_count
    end
    local format_string
    if g.lang == "Japanese" then
        format_string = "強化制限回数を %s に設定しました"
    else
        format_string = "Continuous Reinforcement Limit set to %s"
    end
    local msg = string.format(format_string, count_text)
    imcAddOn.BroadMsg("NOTICE_Dm_Bell", msg, 2.5)
end

-- 連続強化の状態を捨てる（予約した次の強化も止める）
function Continue_reinforce_reset_loop(frame)
    if frame ~= nil then
        frame:StopUpdateScript("Continue_reinforce_GODDESS_MGR_REFORGE_REINFORCE_EXEC")
    end
    g.continue_reinforce.is_first = false
    g.continue_reinforce.count = 0
    g.continue_reinforce.last_result = nil
end

-- 連続強化を止める。補助剤の自動選択を使っていれば選び直し、「制限到達時にクリア」が ON なら回数制限を外す。
function Continue_reinforce_stop_process(goddess_equip_manager, reason)
    g.vlog("continue_reinforce: 連続強化を止める reason=%s limit_clear=%s", tostring(reason),
        tostring(g.continue_reinforce.limit_clear))
    Continue_reinforce_reset_loop(goddess_equip_manager)
    if Continue_reinforce_auto_mat_on() then
        Continue_reinforce_apply_mats(goddess_equip_manager, false)
    end
    if g.continue_reinforce.limit_clear then
        g.continue_reinforce.rf_count = 0
        Continue_reinforce_GODDESS_EQUIP_MANAGER_OPEN()
    end
end

function Continue_reinforce_ON_SUCCESS_REFORGE_REINFORCE_EXEC()
    g.continue_reinforce.last_result = "SUCCESS"
end

function Continue_reinforce_ON_FAILED_REFORGE_REINFORCE_EXEC()
    g.continue_reinforce.last_result = "FAILED"
end

-- 要求が捨てられたときは FINISH が来ない（素の ON_REJECTED_REFORGE_REINFORCE_EXEC）ので、ここで止める
function Continue_reinforce_ON_REJECTED_REFORGE_REINFORCE_EXEC()
    local frame = ui.GetFrame('goddess_equip_manager')
    local was_running = g.continue_reinforce.is_first
    g.continue_reinforce.cancel_pending = false
    Continue_reinforce_reset_loop(frame)
    g.vlog("continue_reinforce: 強化の要求がサーバーに届かず捨てられた (ON_REJECTED)。連続強化中=%s", tostring(was_running))
end

-- 「強化 1 回が終わった」合図。新しい素はここで受付中の印を外し、強化ボタンの有効/無効を決め直している。
function Continue_reinforce_GODDESS_MGR_FINISH_REINFORCE_RESULT()
    local result = g.continue_reinforce.last_result
    g.continue_reinforce.last_result = nil
    if result == nil then
        -- 素が serial の食い違いで何もせず抜けた回など。次の FINISH を待つ
        return
    end
    if not g.continue_reinforce.use or g.settings.continue_reinforce.use == 0 then
        return
    end
    local frame = ui.GetFrame('goddess_equip_manager')
    if frame == nil or frame:IsVisible() == 0 or not Continue_reinforce_is_reinforce_tab(frame) then
        Continue_reinforce_reset_loop(frame)
        return
    end
    if g.continue_reinforce.cancel_pending then
        -- Cancel を押したときに飛んでいた 1 回の結果。ここで止める
        g.continue_reinforce.cancel_pending = false
        Continue_reinforce_stop_process(frame, "cancel")
        return
    end
    if Continue_reinforce_is_busy(frame) then
        -- 素の FINISH が serial 違いで受付中のまま抜けた。止めずに次の結果を待つ
        g.vlog("continue_reinforce: FINISH の後も素が受付中のまま。次の結果を待つ result=%s", result)
        g.continue_reinforce.last_result = result
        return
    end
    if not g.continue_reinforce.is_first then
        g.continue_reinforce.is_first = true
        g.continue_reinforce.count = g.continue_reinforce.rf_count
    end
    local ref_do_reinforce = GET_CHILD_RECURSIVELY(frame, 'ref_do_reinforce')
    local ready = ref_do_reinforce ~= nil and ref_do_reinforce:IsEnable() == 1
    g.vlog("continue_reinforce: 1 回終わった result=%s ready=%s rf_count=%d count=%d normal=%s premium=%s", result,
        tostring(ready), g.continue_reinforce.rf_count, g.continue_reinforce.count,
        tostring(g.continue_reinforce.normal_mat), tostring(g.continue_reinforce.premium_mat))
    if result == "SUCCESS" then
        Continue_reinforce_stop_process(frame, "success")
        return
    end
    if not ready then
        -- 素が強化ボタンを無効にした＝主材料不足・ロック・上限など（素の GODDESS_MGR_REFRESH_REINFORCE_ACTION）
        Continue_reinforce_stop_process(frame, "not_ready")
        return
    end
    if g.continue_reinforce.rf_count > 0 and g.continue_reinforce.count <= 1 then
        Continue_reinforce_stop_process(frame, "limit")
        return
    end
    if g.continue_reinforce.rf_count > 0 then
        g.continue_reinforce.count = g.continue_reinforce.count - 1
    end
    -- 失敗のとき素は補助剤の選択を残すが、在庫を超えた分は 0 に落とす（GODDESS_MGR_REINFORCE_EXTRA_MAT_UPDATE）。
    -- 自動選択を使っているなら、毎回在庫から選び直す
    if Continue_reinforce_auto_mat_on() then
        Continue_reinforce_apply_mats(frame, false)
    end
    frame:StopUpdateScript("Continue_reinforce_GODDESS_MGR_REFORGE_REINFORCE_EXEC")
    frame:RunUpdateScript("Continue_reinforce_GODDESS_MGR_REFORGE_REINFORCE_EXEC", g.continue_reinforce.delay)
end

function Continue_reinforce_GODDESS_MGR_REFORGE_REINFORCE_EXEC(goddess_equip_manager)
    if not Continue_reinforce_is_reinforce_tab(goddess_equip_manager) then
        Continue_reinforce_reset_loop(goddess_equip_manager)
        return 0
    end
    local ref_reinforce_bg = GET_CHILD_RECURSIVELY(goddess_equip_manager, "ref_reinforce_bg")
    local ref_do_reinforce = GET_CHILD_RECURSIVELY(goddess_equip_manager, "ref_do_reinforce")
    GODDESS_MGR_REFORGE_REINFORCE_EXEC(ref_reinforce_bg, ref_do_reinforce)
    if not Continue_reinforce_is_busy(goddess_equip_manager) then
        -- 素が要求を出さずに抜けた（確認窓を出した・材料が欠けた など）
        g.vlog("{#FF6347}continue_reinforce: 次の強化を呼んだが素が要求を出さなかった。連続強化を止める{/}")
        Continue_reinforce_reset_loop(goddess_equip_manager)
    end
    return 0
end

function Continue_reinforce_stop_script()
    local goddess_equip_manager = ui.GetFrame('goddess_equip_manager')
    local busy = Continue_reinforce_is_busy(goddess_equip_manager)
    -- 結果の演出中（ON_SUCCESS / ON_FAILED は届いたが FINISH はまだ）に押されると、結果はもう控えにある。
    -- reset_loop はそれも消すので、busy のときは控え直す。消したままだと FINISH が result == nil で抜け、
    -- cancel_pending が残って stop_process（補助剤の選び直し・回数制限の解除）が走らず、
    -- 次に手で押した 1 回が cancel として止められてしまう
    local pending_result = g.continue_reinforce.last_result
    Continue_reinforce_reset_loop(goddess_equip_manager)
    if busy then
        -- 飛んでいる 1 回の結果（FINISH）で止める。ここで素の強化欄を作り直すと、受付中の素と食い違う
        g.continue_reinforce.cancel_pending = true
        g.continue_reinforce.last_result = pending_result
    elseif Continue_reinforce_auto_mat_on() then
        Continue_reinforce_apply_mats(goddess_equip_manager, false)
    end
    g.vlog("continue_reinforce: Cancel busy=%s 届いていた結果=%s", tostring(busy), tostring(pending_result))
    ui.SysMsg("{ol}Continuous Reinforcement Cancelled")
end

-- 窓を閉じたら補助剤の自動選択を忘れる。素は開き直すと補助剤欄を空で作るので、
-- 覚えたままだと次に開いて片方のボタンを押しただけで、前回の両方が選ばれてしまう
function Continue_reinforce_GODDESS_EQUIP_MANAGER_CLOSE()
    -- 素は UI が掴まれている間(ui.CheckHoldedUI)は閉じずに抜ける。閉じていなければ何もしない
    local frame = ui.GetFrame('goddess_equip_manager')
    if frame ~= nil and frame:IsVisible() == 1 then
        return
    end
    if g.continue_reinforce.normal_mat or g.continue_reinforce.premium_mat then
        g.vlog("continue_reinforce: 窓を閉じたので補助剤の自動選択を外す normal=%s premium=%s",
            tostring(g.continue_reinforce.normal_mat), tostring(g.continue_reinforce.premium_mat))
    end
    g.continue_reinforce.normal_mat = false
    g.continue_reinforce.premium_mat = false
    Continue_reinforce_reset_loop(ui.GetFrame('goddess_equip_manager'))
end

-- その種類の補助剤が素の欄で 1 つでも選ばれているか
function Continue_reinforce_mat_selected(goddess_equip_manager, mat_type)
    local slotset = GET_CHILD_RECURSIVELY(goddess_equip_manager, "reinf_extra_mat_list")
    if slotset == nil then
        return false
    end
    AUTO_CAST(slotset)
    for i = 0, slotset:GetSlotCount() - 1 do
        local slot = slotset:GetSlotByIndex(i)
        if slot:GetUserValue('MAT_TYPE') == mat_type and slot:GetSelectCount() > 0 then
            return true
        end
    end
    return false
end

-- ボタンは「選ばれていなければ最大まで選ぶ / 選ばれていれば外す」。ON/OFF は覚えた値ではなく
-- **いま素の欄で選ばれているか**で決める(手で外した後に押しても、意図と逆にならない)
function Continue_reinforce_mat_select(parent, ctrl)
    local goddess_equip_manager = ctrl:GetTopParentFrame()
    local ctrl_name = ctrl:GetName()
    if ctrl_name ~= "normal" and ctrl_name ~= "premium" then
        return
    end
    local now_on = Continue_reinforce_mat_selected(goddess_equip_manager, ctrl_name)
    -- 押していない方は、いま選ばれているかどうかに合わせ直す(自動選択の印だけ残っている状態を消す)
    local other = ctrl_name == "normal" and "premium" or "normal"
    g.continue_reinforce[other .. "_mat"] = g.continue_reinforce[other .. "_mat"] and
                                               Continue_reinforce_mat_selected(goddess_equip_manager, other)
    g.continue_reinforce[ctrl_name .. "_mat"] = not now_on
    g.vlog("continue_reinforce: %s を押した 選択中=%s → 自動選択 normal=%s premium=%s", ctrl_name,
        tostring(now_on), tostring(g.continue_reinforce.normal_mat), tostring(g.continue_reinforce.premium_mat))
    Continue_reinforce_apply_mats(goddess_equip_manager, true)
end

-- 補助剤の選択を決めて、素の GODDESS_MGR_REFORGE_REINFORCE_UPDATE(frame, selections) に渡す。
-- 自動選択が OFF の種類は、いま選ばれている数をそのまま渡す（手で選んだ分を消さない）。
-- 上限を超えた分は素の SCR_LBTNDOWN_GODDESS_REINFORCE_EXTRA_MAT が切り詰める。
function Continue_reinforce_apply_mats(goddess_equip_manager, notify)
    if goddess_equip_manager == nil or not Continue_reinforce_is_reinforce_tab(goddess_equip_manager) then
        return
    end
    if Continue_reinforce_is_busy(goddess_equip_manager) then
        g.vlog("continue_reinforce: 素が受付中なので補助剤の選び直しをしない")
        return
    end
    local ref_slot = GET_CHILD_RECURSIVELY(goddess_equip_manager, 'ref_slot')
    local use_lv = ref_slot:GetUserIValue('ITEM_USE_LEVEL')
    if ref_slot:GetUserValue('ITEM_GUID') == 'None' or use_lv == 0 then
        return
    end
    local slotset = GET_CHILD_RECURSIVELY(goddess_equip_manager, "reinf_extra_mat_list")
    AUTO_CAST(slotset)
    local selections = {}
    local normals = {}
    local premium_pick = nil
    for i = 0, slotset:GetSlotCount() - 1 do
        local slot = slotset:GetSlotByIndex(i)
        local guid = slot:GetUserValue('ITEM_GUID')
        local inv_item = (slot:GetIcon() ~= nil and guid ~= 'None') and session.GetInvItemByGuid(guid) or nil
        if inv_item then
            local mat_type = slot:GetUserValue('MAT_TYPE')
            local auto = (mat_type == "normal" and g.continue_reinforce.normal_mat) or
                             (mat_type == "premium" and g.continue_reinforce.premium_mat)
            if not auto then
                if slot:GetSelectCount() > 0 then
                    selections[guid] = slot:GetSelectCount()
                end
            elseif mat_type == "normal" then
                local obj = GetIES(inv_item:GetObject())
                local item_lv = tonumber(string.match(TryGetProp(obj, "ClassName", ""), "_([%d]+)_")) or
                                    TryGetProp(obj, "NumberArg1", 0)
                table.insert(normals, {
                    guid = guid,
                    level = item_lv,
                    count = inv_item.count
                })
            elseif premium_pick == nil then
                premium_pick = {
                    guid = guid,
                    count = inv_item.count
                }
            end
        end
    end
    local used_higher_level = false
    if g.continue_reinforce.normal_mat then
        table.sort(normals, function(a, b)
            return a.level < b.level
        end)
        local need = GET_MAX_SUB_REVISION_COUNT(use_lv)
        for _, mat in ipairs(normals) do
            if need <= 0 then
                break
            end
            local amount = math.min(mat.count, need)
            selections[mat.guid] = amount
            need = need - amount
            if mat.level > use_lv then
                used_higher_level = true
            end
        end
    end
    if g.continue_reinforce.premium_mat and premium_pick then
        selections[premium_pick.guid] = math.min(premium_pick.count, GET_MAX_PREMIUM_SUB_REVISION_COUNT(use_lv))
    end
    GODDESS_MGR_REFORGE_REINFORCE_UPDATE(goddess_equip_manager, selections)
    g.vlog("continue_reinforce: 補助剤を選び直した normal=%s(候補 %d 件) premium=%s(候補 %s) higher=%s",
        tostring(g.continue_reinforce.normal_mat), #normals, tostring(g.continue_reinforce.premium_mat),
        tostring(premium_pick ~= nil), tostring(used_higher_level))
    if notify and used_higher_level then
        local msg = g.lang == "Japanese" and
                        "同レベルの補助材がありません{nl}上位レベルの補助剤を使用します" or
                        "No same-level aid available{nl}Using a higher-level aid"
        imcAddOn.BroadMsg("NOTICE_Dm_!", msg, 2.5)
    end
end

-- 補助剤の所持数が変わったら、素の補助剤一覧を作り直す（新しい素はインベントリの変化で強化欄を更新しない）。
-- 古い版は強化枠を外して入れ直していたが、新しい素は GODDESS_MGR_REFORGE_REINFORCE_UPDATE に
-- 選択を渡せば作り直してくれるので、そちらを使う（Continue_reinforce_apply_mats）。
function Continue_reinforce_run_update_script(gbox)
    local frame = gbox:GetTopParentFrame()
    if g.continue_reinforce.inv_tbl["first"] == nil then
        g.continue_reinforce.inv_tbl["first"] = true
    end
    if g.continue_reinforce.inv_tbl["first"] then
        local inv_item_list = session.GetInvItemList()
        local inv_guid_list = inv_item_list:GetGuidList()
        local count = inv_guid_list:Count()
        for i = 0, count - 1 do
            local guid = inv_guid_list:Get(i)
            local inv_item = inv_item_list:GetItemByGuid(guid)
            local inv_obj = GetIES(inv_item:GetObject())
            local inv_clsname = inv_obj.ClassName
            if (string.find(inv_clsname, "misc_reinforce_percentUp_") and
                (not string.find(inv_clsname, "_NoTrade") or string.find(inv_clsname, "ea_"))) or
                (string.find(inv_clsname, "misc_Premium_reinforce_percentUp_") and string.find(inv_clsname, "plus")) then
                g.continue_reinforce.inv_tbl[inv_clsname] = inv_item.count
            end
        end
        g.continue_reinforce.inv_tbl["first"] = false
    end
    for cls_name, count in pairs(g.continue_reinforce.inv_tbl) do
        if cls_name ~= "first" then
            local inv_item = session.GetInvItemByName(cls_name)
            local item_count = inv_item and inv_item.count or 0
            if count ~= item_count then
                if Continue_reinforce_is_busy(frame) or g.continue_reinforce.is_first then
                    -- 強化の最中は素が結果のたびに作り直すので触らない（止まった後に拾う）
                    return 1
                end
                if GET_CHILD_RECURSIVELY(frame, 'ref_slot'):GetUserValue('ITEM_GUID') ~= 'None' then
                    g.vlog("continue_reinforce: 補助剤の所持数が変わった %s %d -> %d。補助剤一覧を作り直す", cls_name,
                        count, item_count)
                    Continue_reinforce_apply_mats(frame, false)
                end
                g.continue_reinforce.inv_tbl = {
                    first = true
                }
                return 1
            end
        end
    end
    return 1
end

function Continue_reinforce_GODDESS_MGR_REFORGE_INV_RBTN(item_obj, slot, guid)
    local frame = ui.GetFrame('goddess_equip_manager')
    local inv_item = session.GetInvItemByGuid(guid)
    if inv_item then
        local item_cls = GetClassByType("Item", inv_item.type)
        if string.find(item_cls.MarketCategory, "Weapon_") or string.find(item_cls.MarketCategory, "Armor_") or
            string.find(item_cls.MarketCategory, "Accessory_") then
            GODDESS_MGR_REFORGE_REG_ITEM(frame, inv_item, item_obj)
        else
            INV_ICON_USE(inv_item)
            frame:StopUpdateScript("Continue_reinforce_GODDESS_MGR_REFORGE_REG_ITEM_reserve")
            frame:RunUpdateScript("Continue_reinforce_GODDESS_MGR_REFORGE_REG_ITEM_reserve", 0.2)
        end
    end
end

-- 強化券などを使ったあと、確認窓が閉じてから強化欄を最新にする
function Continue_reinforce_GODDESS_MGR_REFORGE_REG_ITEM_reserve(frame)
    local warningmsgbox = ui.GetFrame("warningmsgbox")
    if warningmsgbox:IsVisible() == 1 then
        return 1
    end
    local inputstring = ui.GetFrame("inputstring")
    if inputstring:IsVisible() == 1 then
        return 1
    end
    if Continue_reinforce_is_reinforce_tab(frame) and not Continue_reinforce_is_busy(frame) then
        Continue_reinforce_apply_mats(frame, false)
    end
    Continue_reinforce_GODDESS_MGR_REFORGE_REG_ITEM()
    return 0
end

function Continue_reinforce_GODDESS_MGR_REFORGE_REG_ITEM()
    if not g.continue_reinforce.use or g.settings.continue_reinforce.use == 0 then
        return
    end
    INVENTORY_SET_CUSTOM_RBTNDOWN('GODDESS_MGR_REFORGE_INV_RBTN')
    local frame = ui.GetFrame('goddess_equip_manager')
    if not Continue_reinforce_is_reinforce_tab(frame) then
        return
    end
    INVENTORY_SET_CUSTOM_RBTNDOWN('Continue_reinforce_GODDESS_MGR_REFORGE_INV_RBTN')
    local ref_slot = GET_CHILD_RECURSIVELY(frame, 'ref_slot')
    local iesid = ref_slot:GetUserValue("ITEM_GUID")
    local gbox = GET_CHILD_RECURSIVELY(frame, 'continue_reinforce_gbox')
    if gbox then
        gbox:SetUserValue("IESID", iesid)
    end
    g.continue_reinforce.is_first = false
end

function Continue_reinforce_GODDESS_MGR_REFORGE_ITEM_REMOVE()
    INVENTORY_SET_CUSTOM_RBTNDOWN('GODDESS_MGR_REFORGE_INV_RBTN')
end

function Continue_reinforce_GODDESS_MGR_REFORGE_TAB_CHANGE()
    INVENTORY_SET_CUSTOM_RBTNDOWN('GODDESS_MGR_REFORGE_INV_RBTN')
    local goddess_equip_manager = ui.GetFrame('goddess_equip_manager')
    local reforge_tab = GET_CHILD_RECURSIVELY(goddess_equip_manager, 'reforge_tab')
    local tab_index = reforge_tab:GetSelectItemIndex()
    if tab_index == 0 then
        Continue_reinforce_GODDESS_EQUIP_MANAGER_OPEN()
    else
        Continue_reinforce_reset_loop(goddess_equip_manager)
        Continue_reinforce_remove_panel(goddess_equip_manager)
    end
end
-- continue_reinforce ここまで
