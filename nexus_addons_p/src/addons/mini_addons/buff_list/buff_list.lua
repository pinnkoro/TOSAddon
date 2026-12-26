-- PTバフの表示非表示切り替え
-- 一覧に出すバフを列挙する。**表示と一括操作で必ずこれを共有すること。**
-- 条件(Group1 / ShowIcon / TeamLevel 除外 / 検索語 / アイコン無しの除外)が 2 箇所に
-- 分かれると、「見えているものと一括操作の対象」が食い違って、出ていないバフまで
-- 勝手に切り替わる。
function Mini_addons_buff_list_each(filter_text, func)
    local cls_list, count = GetClassList("Buff")
    for i = 0, count - 1 do
        local buff_cls = GetClassByIndexFromList(cls_list, i)
        -- パーティ窓に出るバフの条件は、2026-12-25 のパッチで旧 IS_PARTY_INFO_SHOWICON による ShowIcon の判定から
        -- party_buff_display の一覧に載っているかへ変わった(addon.ipf/partyinfo/partyinfo.lua の
        -- PARTYINFO_DRAW_MEMBER_BUFF)。素と同じ条件で並べないと、出ないバフに設定が付く。
        if buff_cls and buff_cls.Group1 == "Buff" and GetClass("party_buff_display", buff_cls.ClassName) ~= nil and
            buff_cls.ClassName ~= "TeamLevel" then
            local buff_name = dictionary.ReplaceDicIDInCompStr(buff_cls.Name)
            if filter_text == "" or string.find(buff_name, filter_text) then
                local image_name = GET_BUFF_ICON_NAME(buff_cls)
                if buff_name ~= "None" and image_name ~= "icon_None" then
                    func(i, buff_cls, buff_name, image_name)
                end
            end
        end
    end
end

-- いま検索欄に入っている絞り込み。一括操作の対象を「見えている分」に合わせるために使う。
function Mini_addons_buff_list_filter_text(buff_list)
    local search_edit = GET_CHILD_RECURSIVELY(buff_list, "search_edit")
    return search_edit and search_edit:GetText() or ""
end

-- 一覧に出ているバフをまとめて ON / OFF にする(num: 1=ON, 0=OFF)。
function Mini_addons_buff_list_set_all(frame, ctrl, str, num)
    local value = num == 1 and 1 or 0
    local filter_text = Mini_addons_buff_list_filter_text(frame)
    local changed = 0
    g.buffs = g.buffs or {}
    Mini_addons_buff_list_each(filter_text, function(_, buff_cls)
        local key = tostring(buff_cls.ClassID)
        -- 未設定は「表示する(1)」扱い。既定値と同じ値を入れても変更にはしない。
        if (g.buffs[key] or 1) ~= value then
            g.buffs[key] = value
            changed = changed + 1
        end
    end)
    Mini_addons_save_buffs()
    core_g.vlog("mini_addons: バフ一覧を一括変更 value=%d 変更 %d 件 filter=%s", value, changed, tostring(filter_text))
    ui.SysMsg(g.lang == "Japanese" and
                  string.format("{ol}{#00BFFF}[Nexus Addons P] バフ表示を %d 件 %s にしました", changed,
            value == 1 and "ON" or "OFF") or
                  string.format("{ol}{#00BFFF}[Nexus Addons P] Turned %s %d buff(s)", value == 1 and "ON" or "OFF",
            changed))
    Mini_addons_buff_list_open(frame, ctrl, filter_text, num)
end

-- いまのチェック状態を控える。控えは 1 つだけで、押すたびに上書きする。
function Mini_addons_buff_list_backup(frame, ctrl, str, num)
    g.buffs = g.buffs or {}
    -- 控えも .lua。json のままにすると、復元のたびに 5 秒の json.decode を通る
    -- (中身は buffs と同じ、バフ ID をキーにした平坦なテーブルなので条件が同じ)。
    g.save_lua(g.buffs_backup_path, g.buffs)
    -- **旧 json の控えも消さず、.lua が壊れたときの逃げ道として残す**
    -- (理由は Mini_addons_load_buffs のコメント。復元の仕組みとは無関係)。
    -- Mini_addons_buff_list_restore は .lua を先に見るので、新しい控えを書けていれば
    -- 旧 json の控えが戻ってくることはない。
    core_g.vlog("mini_addons: バフ一覧をバックアップした (%s)", tostring(g.buffs_backup_path))
    ui.SysMsg(g.lang == "Japanese" and "{ol}{#00BFFF}[Nexus Addons P] バフ一覧をバックアップしました" or
                  "{ol}{#00BFFF}[Nexus Addons P] Backed up the buff list")
end

-- 控えたチェック状態へ戻す。控えが無いときは何もしない(黙って空で上書きしないこと)。
function Mini_addons_buff_list_restore(frame, ctrl, str, num)
    -- .lua を先に見て、無ければ旧 json の控えへ落ちる(移行前に取った控えを失わないため)。
    --
    -- **旧 json へ落ちる理由は 2 通りあり、片方は事故になる。**
    --   * .lua の控えがまだ無い … 移行前に取った控えしかない。正常な経路
    --   * .lua の控えが**在るのに読めない** … 壊れている。移行当時の内容へ巻き戻り、
    --     そのまま live へ書き戻されるので、以降のバフ設定の変更が黙って消える
    -- バックアップ時に旧 json の控えを消さなくなった(逃げ道として残す)ぶん、この経路は
    -- 恒久的に残る。**逃げ道として残す以上、使われたことを必ず知らせること。**
    -- 判定と知らせ方は Mini_addons_load_buffs の旧 json フォールバックと揃えてある。
    local backup = g.load_lua(g.buffs_backup_path)
    if type(backup) ~= "table" then
        -- 「在るのに読めなかった」のかを、json へ落ちる前に見ておく
        local lua_file_there = false
        local probe = io.open(g.buffs_backup_path, "rb")
        if probe then
            probe:close()
            lua_file_there = true
        end
        backup = g.load_json(g.buffs_backup_json_path)
        if type(backup) == "table" and lua_file_there then
            local err_msg = string.format(
                "mini_addons: バフ一覧の控え .lua を読めず旧 json の控えへ戻しました。控えが移行当時の内容に巻き戻っている可能性があります (%s)",
                tostring(g.buffs_backup_path))
            ts(err_msg)
            core_g.log_to_file(err_msg)
            core_g.vlog("{#FF6347}%s{/}", err_msg)
            ui.SysMsg(g.lang == "Japanese" and
                          "{ol}{#FF6347}[Nexus Addons P] バフ一覧の控えが読めず、古い控えから復元しました" or
                          "{ol}{#FF6347}[Nexus Addons P] Buff list backup unreadable; restored from an older backup")
        end
    end
    if type(backup) ~= "table" then
        core_g.vlog("mini_addons: バフ一覧の控えが無い (%s)", tostring(g.buffs_backup_path))
        ui.SysMsg(g.lang == "Japanese" and "{ol}{#FF6347}[Nexus Addons P] バフ一覧のバックアップがありません" or
                      "{ol}{#FF6347}[Nexus Addons P] No buff list backup")
        return
    end
    g.buffs = backup
    Mini_addons_save_buffs()
    core_g.vlog("mini_addons: バフ一覧を復元した")
    ui.SysMsg(g.lang == "Japanese" and "{ol}{#00BFFF}[Nexus Addons P] バフ一覧を復元しました" or
                  "{ol}{#00BFFF}[Nexus Addons P] Restored the buff list")
    Mini_addons_buff_list_open(frame, ctrl, Mini_addons_buff_list_filter_text(frame), num)
end

function Mini_addons_buff_list_open(frame, ctrl, ctrl_text, num)
    local buff_list = ui.GetFrame(addon_name_lower .. "buff_list")
    if not buff_list then
        buff_list = ui.CreateNewFrame("notice_on_pc", addon_name_lower .. "buff_list", 0, 0, 10, 10)
        AUTO_CAST(buff_list)
        core_g.block_click_through(buff_list)
        buff_list:SetSkinName("test_frame_low")
        buff_list:Resize(500, 1005)
        buff_list:SetPos(20, 30)
        buff_list:SetLayerLevel(999)
        local title_text = buff_list:CreateOrGetControl('richtext', 'title_text', 15, 15, 10, 30)
        AUTO_CAST(title_text)
        title_text:SetText("{#000000}{s20}Buff List")
        local search_edit = buff_list:CreateOrGetControl("edit", "search_edit", title_text:GetWidth() + 30, 10, 305, 38)
        AUTO_CAST(search_edit)
        search_edit:SetFontName("white_18_ol")
        search_edit:SetTextAlign("left", "center")
        search_edit:SetSkinName("inventory_serch")
        search_edit:SetEventScript(ui.ENTERKEY, "Mini_addons_buff_list_search")
        core_g.setup_incremental_search(search_edit, "Mini_addons_buff_list_search")
        local search_btn = search_edit:CreateOrGetControl("button", "search_btn", 0, 0, 40, 38)
        AUTO_CAST(search_btn)
        search_btn:SetImage("inven_s")
        search_btn:SetGravity(ui.RIGHT, ui.TOP)
        search_btn:SetEventScript(ui.LBUTTONUP, "Mini_addons_buff_list_search")
        local close_button = buff_list:CreateOrGetControl('button', 'close_button', 0, 0, 20, 20)
        AUTO_CAST(close_button)
        close_button:SetImage("testclose_button")
        close_button:SetGravity(ui.RIGHT, ui.TOP)
        close_button:SetEventScript(ui.LBUTTONUP, "Mini_addons_buff_list_frame_close")
        -- 一括操作のボタン列。文言はまとめ版の設定バックアップと揃える(バックアップ/復元)。
        local ja = g.lang == "Japanese"
        local buttons = {{
            name = "all_on_btn",
            text = ja and "{ol}全部ON" or "{ol}All ON",
            tooltip = ja and "{ol}いま一覧に出ているバフを全部 ON にします{nl}検索で絞り込んでいるときは、その分だけが対象です" or
                "{ol}Turn ON every buff currently listed{nl}Only the filtered ones while searching",
            script = "Mini_addons_buff_list_set_all",
            arg = 1
        }, {
            name = "all_off_btn",
            text = ja and "{ol}全部OFF" or "{ol}All OFF",
            tooltip = ja and "{ol}いま一覧に出ているバフを全部 OFF にします{nl}検索で絞り込んでいるときは、その分だけが対象です" or
                "{ol}Turn OFF every buff currently listed{nl}Only the filtered ones while searching",
            script = "Mini_addons_buff_list_set_all",
            arg = 0
        }, {
            name = "backup_btn",
            text = ja and "{ol}バックアップ" or "{ol}Backup",
            tooltip = ja and "{ol}いまのチェック状態を控えます{nl}控えは 1 つだけで、押すたびに上書きします" or
                "{ol}Save the current checks{nl}Only one copy is kept; each press overwrites it",
            script = "Mini_addons_buff_list_backup",
            arg = 0
        }, {
            name = "restore_btn",
            text = ja and "{ol}復元" or "{ol}Restore",
            tooltip = ja and "{ol}控えたチェック状態に戻します{nl}いまの状態は上書きされます" or
                "{ol}Restore the saved checks{nl}The current state is overwritten",
            script = "Mini_addons_buff_list_restore",
            arg = 0
        }}
        local btn_x = 10
        for _, spec in ipairs(buttons) do
            local btn = buff_list:CreateOrGetControl("button", spec.name, btn_x, 50, 115, 30)
            AUTO_CAST(btn)
            btn:SetText(spec.text)
            btn:SetTextTooltip(spec.tooltip)
            btn:SetEventScript(ui.LBUTTONUP, spec.script)
            btn:SetEventScriptArgNumber(ui.LBUTTONUP, spec.arg)
            btn_x = btn_x + 120
        end
    end
    -- ボタン列のぶん下げる
    local buff_list_gb = buff_list:CreateOrGetControl("groupbox", "buff_list_gb", 10, 85, 480,
        buff_list:GetHeight() - 95)
    AUTO_CAST(buff_list_gb)
    buff_list_gb:SetSkinName("bg")
    buff_list_gb:RemoveAllChild()
    local y = 0
    Mini_addons_buff_list_each(ctrl_text or "", function(i, buff_cls, buff_name, image_name)
        local buff_id = buff_cls.ClassID
        local buff_slot = buff_list_gb:CreateOrGetControl('slot', 'buffslot' .. i, 10, y + 5, 30, 30)
        AUTO_CAST(buff_slot)
        SET_SLOT_IMG(buff_slot, image_name)
        local icon = CreateIcon(buff_slot)
        AUTO_CAST(icon)
        icon:SetTooltipType('buff')
        icon:SetTooltipArg(buff_name, buff_id, 0)
        local buffcheck = buff_list_gb:CreateOrGetControl("checkbox", "buffcheck" .. buff_id, 45, y + 5, 30, 30)
        AUTO_CAST(buffcheck)
        buffcheck:SetCheck(g.buffs[tostring(buff_id)] or 1)
        buffcheck:SetEventScript(ui.LBUTTONUP, "Mini_addons_buff_check")
        buffcheck:SetEventScriptArgNumber(ui.LBUTTONUP, buff_id)
        buffcheck:SetText("{ol}" .. buff_cls.Name)
        buffcheck:SetTextTooltip(g.lang == "Japanese" and "{ol}" .. buff_id .. "{nl}チェックするとパーティーバフ表示" or
                                     "{ol}" .. buff_id .. "{nl}Party buff display when checked")
        buffcheck:AdjustFontSizeByWidth(380)
        y = y + 35
    end)
    -- 0 件なら party_buff_display を引けていない(素の一覧名が変わった)疑いがある
    if y == 0 and (ctrl_text or "") == "" then
        core_g.vlog("{#FF6347}mini_addons: バフ一覧が 0 件。party_buff_display の一覧を引けていない疑い{/}")
    else
        core_g.vlog("mini_addons: バフ一覧 %d 件 filter=%s", y / 35, tostring(ctrl_text))
    end
    buff_list:ShowWindow(1)
    -- 設定画面の「パーティーバフ」から開くサブ画面なので、設定画面と同じく ESC で閉じられる
    -- ようにする。検索し直すとこの関数がもう一度呼ばれるが、esc_register は同じフレームの
    -- 古い登録を外してから積み直すので二重には積まれない。
    core_g.esc_register(addon_name_lower .. "buff_list", "Mini_addons_buff_list_ESCAPE_PRESSED")
end

-- ESC 用の入口。理由は Mini_addons_setting_ESCAPE_PRESSED と同じ
-- (esc_register は引数無しで呼ぶが、閉じる側はフレームを受け取る前提のため)。
function Mini_addons_buff_list_ESCAPE_PRESSED()
    local buff_list = ui.GetFrame(addon_name_lower .. "buff_list")
    if buff_list then
        Mini_addons_buff_list_frame_close(buff_list)
    end
end

function Mini_addons_buff_list_frame_close(buff_list)
    ui.DestroyFrame(buff_list:GetName())
end

function Mini_addons_buff_list_search(frame, ctrl, str, num)
    Mini_addons_buff_list_open(frame, ctrl, Mini_addons_buff_list_filter_text(frame), num)
end

function Mini_addons_buff_check(frame, ctrl, str, buff_id)
    local check = ctrl:IsChecked()
    local buff_id_str = tostring(buff_id)
    g.buffs[buff_id_str] = check
    Mini_addons_save_buffs()
end

-- PT メンバーのバフ欄から、一覧で外したバフを隠す(設定 party_buff)。
--
-- **素の本文を書き写さない**(Issue #94)。2026-12-25 のパッチで素のパーティ窓は作り直され、
-- 描画は addon.ipf/partyinfo/partyinfo.lua の local 関数 PARTYINFO_DRAW_MEMBER_BUFF に移った。
-- 入口は 3 つあり、どれも local の PARTYINFO_UPDATE_MEMBER_STATUS を経てそこへ来る:
--   * ON_PARTYINFO_BUFFLIST_UPDATE(frame, msg, argStr) … PARTY_BUFFLIST_UPDATE(argStr = 対象の AID)
--   * ON_PARTYINFO_INST_UPDATE(frame) … PARTY_INST_UPDATE(HP/SP の更新。頻繁に来る)
--   * ON_PARTYINFO_UPDATE(frame, ...) … PARTY_UPDATE(組み直し。最後に全員ぶん描き直す)
-- 新しい素は「パーティ窓に出すバフ」を GetClass("party_buff_display", cls.ClassName) ~= nil で
-- 決めている(旧 IS_PARTY_INFO_SHOWICON による ShowIcon の判定の置き換え)。そこで、素を呼ぶ同期実行の
-- 間だけ GetClass を差し替え、隠すバフ(Group1 == "Buff" かつ一覧でチェックが付いていないもの)
-- については party_buff_display を引けなかったことにする。抜けるときは必ず戻す。
-- デバフは従来どおり設定に関わらず出す。
--
-- 隠すのは一覧でチェックを外したバフ(g.buffs[id] == 0)だけ。**未設定は表示する。**
-- 一覧のチェック欄は未設定を「表示する(1)」として描いており(Mini_addons_buff_list_open の
-- SetCheck(g.buffs[id] or 1))、一括操作も同じ扱いなので、そちらに揃える。
-- 旧版の写しは g.buffs[id] == 1 のときだけ表示していたので、新しく足されたバフや
-- 一覧を一度も開いていないバフは、チェックが付いて見えるのに隠れていた(2026-12-26 に揃えた)。
function Mini_addons_party_buff_hidden(buff_cls)
    return buff_cls ~= nil and buff_cls.Group1 == "Buff" and g.buffs ~= nil and
               tonumber(g.buffs[tostring(buff_cls.ClassID)]) == 0
end

function Mini_addons_party_buff_call(origin_name, frame, msg, arg_str, arg_num)
    local origin = g.FUNCS and g.FUNCS[origin_name]
    if type(origin) ~= "function" then
        if not g.party_buff_no_origin_logged then
            g.party_buff_no_origin_logged = true
            core_g.vlog("{#FF6347}mini_addons: %s の素の実装が控えに無いので、PT バフの表示切替は効かない{/}",
                origin_name)
        end
        return
    end
    -- OFF は素そのもの。**先に返すこと**(下の差し替えを OFF のときに通さない)。
    if g.settings.party_buff ~= 1 then
        return origin(frame, msg, arg_str, arg_num)
    end
    local orig_get_class = _G.GetClass
    local hidden, shown = 0, 0
    _G.GetClass = function(list_name, class_name, ...)
        local cls = orig_get_class(list_name, class_name, ...)
        if cls ~= nil and list_name == "party_buff_display" then
            if Mini_addons_party_buff_hidden(orig_get_class("Buff", class_name)) then
                hidden = hidden + 1
                return nil
            end
            shown = shown + 1
        end
        return cls
    end
    local ok, err = pcall(origin, frame, msg, arg_str, arg_num)
    _G.GetClass = orig_get_class
    -- INST_UPDATE は HP の変化ごとに来るので、件数が変わったときだけ出す
    local key = origin_name .. ":" .. tostring(arg_str)
    local stat = hidden .. "/" .. shown
    g.party_buff_last_stat = g.party_buff_last_stat or {}
    if g.party_buff_last_stat[key] ~= stat then
        g.party_buff_last_stat[key] = stat
        core_g.vlog("mini_addons: PT バフ表示切替 %s aid=%s 隠した=%d 出した=%d", origin_name, tostring(arg_str),
            hidden, shown)
    end
    if not ok then
        core_g.vlog("{#FF6347}mini_addons: PT バフ表示切替で素が失敗: %s{/}", tostring(err))
        error(err, 0)
    end
end

function Mini_addons_ON_PARTYINFO_BUFFLIST_UPDATE(frame, msg, arg_str, arg_num)
    return Mini_addons_party_buff_call("ON_PARTYINFO_BUFFLIST_UPDATE", frame, msg, arg_str, arg_num)
end

-- PARTY_INST_UPDATE でも素は全員のバフ欄を描き直す。ここも掛けないと、HP が動くたびに
-- 隠したバフが戻ってくる(掛けるのは lifecycle/init.lua)。
function Mini_addons_ON_PARTYINFO_INST_UPDATE(frame, msg, arg_str, arg_num)
    return Mini_addons_party_buff_call("ON_PARTYINFO_INST_UPDATE", frame, msg, arg_str, arg_num)
end
