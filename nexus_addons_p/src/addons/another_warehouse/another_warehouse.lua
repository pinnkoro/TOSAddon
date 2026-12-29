-- another_warehouse ここから
function Another_warehouse_save_settings()
    g.save_lua(g.another_warehouse_path, g.awh_settings)
end

function Another_warehouse_load_settings()
    g.another_warehouse_path = string.format("../addons/%s/%s/another_warehouse.lua", addon_name_lower, g.active_id)
    local json_path = string.format("../addons/%s/%s/another_warehouse.json", addon_name_lower, g.active_id)
    g.another_warehouse_old_path = string.format("../addons/%s/%s/settings.json", "another_warehouse", g.active_id)
    local settings = g.load_lua(g.another_warehouse_path)
    local need_save = false
    local ver = 1.1 -- ■ バージョン定義
    if not settings then
        settings = g.load_json(json_path)
        if settings then
            need_save = true
        end
    end
    if not settings then
        local old_settings = g.load_json(g.another_warehouse_old_path)
        if old_settings then
            local new_take_set = {}
            local old_items_map = old_settings.setitems or {}
            local old_names_list = old_settings.handlelist or {}
            for i, name in ipairs(old_names_list) do
                local index_str = tostring(i)
                local items = old_items_map[index_str]
                if items then
                    table.insert(new_take_set, {
                        name = name,
                        items = items
                    })
                end
            end
            settings = {
                chars = {},
                etc = {
                    display_change = 0,
                    leave_item = 0,
                    auto_silver = 0
                },
                take_list = new_take_set,
                items = old_settings.items or {},
                ver = ver
            }
        else
            local new_take_set = {}
            for i = 1, 10 do
                table.insert(new_take_set, {
                    name = "Take Items " .. i,
                    items = {}
                })
            end
            settings = {
                chars = {},
                etc = {
                    display_change = 0,
                    leave_item = 0,
                    auto_silver = 0
                },
                take_list = new_take_set,
                items = {},
                ver = ver
            }
        end
        need_save = true
    end
    -- **10 セットの埋め直しはバージョン判定の外で行うこと。** 中に置くと、移行経路が
    -- take_list を空のまま ver = 最新 で書いたとき(旧アドオンの設定に handlelist /
    -- setitems が無かった場合)に一度も走らず、TAKE SET が 0 個のまま固定される。
    -- セットを足す導線は一覧から開く編集画面しか無いので、**ゲーム内からは復旧できない**
    -- (Issue #90)。読み込みのたびに「足りない分だけ足す」形にしておけば、
    -- 既にその状態になっている利用者も次のログインで直る。
    --
    -- 10 個より多いぶんは減らさない(利用者が増やした結果を勝手に捨てない)。
    if type(settings.take_list) ~= "table" then
        settings.take_list = {}
        need_save = true
    end
    while #settings.take_list < 10 do
        local next_num = #settings.take_list + 1
        table.insert(settings.take_list, {
            name = "Take Items " .. next_num,
            items = {}
        })
        need_save = true
    end
    -- お気に入り(settings.favorites)はここでは作らない。
    -- **読み込みのついでに書き足すと、何も変えていない利用者の設定まで毎回
    -- 保存し直すことになる**(take_list の埋め直しと違って、無くても困らない)。
    -- 入れ物は Another_warehouse_favorites が必要になった時点で作る。
    if not settings.ver or settings.ver < ver then
        settings.ver = ver
        need_save = true
    end
    g.awh_settings = settings
    if need_save then
        Another_warehouse_save_settings()
    end
end

-- ── お気に入り ───────────────────────────────────────────────
-- よく取り出すアイテムを一覧の先頭へ固定する。
--
-- 置き場は g.awh_settings.favorites で、**ClassID を並べた配列**。
-- 並び順そのものが表示順なので、▲▼ で入れ替えるだけで済む
-- (「何番目か」を別に持つと、消したときに番号が飛んで直しづらい)。
--
-- 設定ファイルは `../addons/_nexus_addons_p/<AID>/another_warehouse.lua` で
-- **アカウント単位**なので、お気に入りは自動で全キャラ共通になる。
--
-- **TAKE SET とは別物。** あちらは「いくつ出すか」まで持つ搬出の指定で、
-- こちらは並べ方だけを変える。自動の搬出/搬入の判断には一切関わらない。
g.AWH_FAVORITE_SLOTSET = "sset_awh_favorites"
-- お気に入りだけを出すタブの番号。**0 は使えない**(「まだ何も選んでいない」の印に
-- 使われていて、Another_warehouse_tab_change がタブ 1 へ落とす)。
-- **タグのタブ(1 〜 12)と重ねないこと。** 以前は 11 だったが、2026-12-25 の刷新でタブを
-- タグ方式(Another_warehouse_tab_keys)へ移して 12 個になり、11 番が「生活」と重なった。
g.AWH_FAVORITE_TAB = 100
-- タブの列の幅と一覧の幅(窓の幅 670 は倉庫に合わせた固定値)。
-- 2026-12-25 の刷新直後はタブを文字ボタンにしたので列を 40 → 62 へ広げ、一覧の枠を詰めていたが、
-- タブを絵(g.INV_TAG_ICON_W = 40)に戻した後も 62 のままで、**一覧の右端の列がスクロールバーの下に
-- 潜っていた**(枠 586 に対し、中身はスロット 10 列 540 + 見出しの字下げ + スクロールバーで収まらない)。
-- 絵のタブに合わせて刷新前と同じ幅(列 40 / 枠 613 / 木 600)へ戻す。
g.AWH_TAB_WIDTH = g.INV_TAG_ICON_W
g.AWH_TREE_WIDTH = 600

-- `etc` の入れ物。**添字を引く前に必ずここを通すこと。**
-- 移行してきた設定ファイルには `etc` が無いことがあり(読み込みは作らない)、
-- そのまま `g.awh_settings.etc.fav_x` を読むとそこで落ちる。
function Another_warehouse_etc()
    local settings = g.awh_settings
    if type(settings.etc) ~= "table" then
        settings.etc = {}
    end
    return settings.etc
end

function Another_warehouse_favorites()
    local settings = g.awh_settings
    if not settings then
        return {}
    end
    if type(settings.favorites) ~= "table" then
        settings.favorites = {}
    end
    return settings.favorites
end

-- ClassID -> 何番目か。**毎回作り直さないこと**を気にしなくてよいよう、
-- 呼び元(一覧の組み立て)は 1 回だけ呼んで使い回す。
function Another_warehouse_favorite_index()
    local map = {}
    for i, class_id in ipairs(Another_warehouse_favorites()) do
        map[class_id] = i
    end
    return map
end

function Another_warehouse_is_favorite(class_id)
    return Another_warehouse_favorite_index()[class_id] ~= nil
end

-- 足す。**既に入っていたら足さない**(同じものが 2 つ並ぶと、消すときにどちらが
-- 消えたのか分からなくなる)。足せたら true。
function Another_warehouse_favorite_add(class_id)
    class_id = tonumber(class_id)
    if not class_id then
        return false
    end
    local list = Another_warehouse_favorites()
    for _, id in ipairs(list) do
        if id == class_id then
            ui.SysMsg(g.lang == "Japanese" and "既にお気に入りに入っています" or "Already in favorites")
            return false
        end
    end
    table.insert(list, class_id)
    Another_warehouse_save_settings()
    g.vlog("another_warehouse: お気に入りに足した clsid=%d (計 %d 件)", class_id, #list)
    return true
end

function Another_warehouse_favorite_delete(class_id)
    class_id = tonumber(class_id)
    local list = Another_warehouse_favorites()
    for i, id in ipairs(list) do
        if id == class_id then
            table.remove(list, i)
            Another_warehouse_save_settings()
            g.vlog("another_warehouse: お気に入りから外した clsid=%d (計 %d 件)", class_id, #list)
            return true
        end
    end
    return false
end

-- 並べ替え。**端では何もしない**(押しても動かないことを呼び元が見て、
-- ▲▼ を灰色で描く)。
function Another_warehouse_favorite_swap(class_id, delta)
    class_id = tonumber(class_id)
    delta = tonumber(delta) or 0
    if delta == 0 then
        return false
    end
    local list = Another_warehouse_favorites()
    for i, id in ipairs(list) do
        if id == class_id then
            local to = i + delta
            if to < 1 or to > #list then
                return false
            end
            list[i], list[to] = list[to], list[i]
            Another_warehouse_save_settings()
            return true
        end
    end
    return false
end

-- お気に入りの編集窓。**開いている間だけ、倉庫とインベントリの右クリックが
-- 「お気に入りに足す」になる**(Another_warehouse_on_rbutton / _inv_rbtn)。
--
-- 並べ替えは▲▼。このリポジトリの他の一覧(Indun Panel / Addons Menu)と同じ操作にしてある。
function Another_warehouse_favorite_frame_open()
    local is_jp = g.lang == "Japanese"
    local frame_name = addon_name_lower .. "awh_favorite"
    local fav = ui.CreateNewFrame("notice_on_pc", frame_name, 0, 0, 0, 0)
    AUTO_CAST(fav)
    g.block_click_through(fav)
    fav:RemoveAllChild()
    fav:SetSkinName("test_frame_low")
    fav:SetLayerLevel(99)
    fav:EnableMove(1)
    fav:SetTitleBarSkin("None")
    local title = fav:CreateOrGetControl("richtext", "title", 12, 8, 300, 24)
    AUTO_CAST(title)
    title:SetText(is_jp and "{ol}{s18}お気に入り" or "{ol}{s18}Favorites")
    local close = fav:CreateOrGetControl("button", "close", 0, 0, 24, 24)
    AUTO_CAST(close)
    close:SetImage("testclose_button")
    close:SetGravity(ui.RIGHT, ui.TOP)
    close:SetEventScript(ui.LBUTTONUP, "Another_warehouse_favorite_frame_close")
    local note = fav:CreateOrGetControl("richtext", "note", 12, 34, 330, 40)
    AUTO_CAST(note)
    note:SetText(is_jp and
                     "{ol}{#CCCCCC}{s14}この窓を開いている間、倉庫かインベントリの{nl}アイテムを右クリックすると足します" or
                     "{ol}{#CCCCCC}{s14}While this is open, right-click an item in the{nl}warehouse or inventory to add it")
    local list = Another_warehouse_favorites()
    local y = 78
    for i, class_id in ipairs(list) do
        local item_cls = GetClassByType("Item", class_id)
        local icon = item_cls and TryGetProp(item_cls, "Icon", "None") or "None"
        local name = item_cls and dictionary.ReplaceDicIDInCompStr(item_cls.Name) or ("? " .. tostring(class_id))
        local pic = fav:CreateOrGetControl("picture", "fav_icon" .. i, 12, y, 26, 26)
        AUTO_CAST(pic)
        pic:SetImage(icon)
        pic:SetEnableStretch(1)
        pic:EnableHitTest(0)
        local text = fav:CreateOrGetControl("richtext", "fav_name" .. i, 44, y + 3, 200, 22)
        AUTO_CAST(text)
        text:SetText("{ol}{s16}" .. name)
        text:AdjustFontSizeByWidth(200)
        -- ▲▼。押せない端は灰色にして、押しても何も起きないことを見せる。
        local up = fav:CreateOrGetControl("button", "fav_up" .. i, 250, y, 24, 26)
        AUTO_CAST(up)
        up:SetSkinName("None")
        up:SetTextAlign("center", "center")
        up:SetText(i > 1 and "{ol}{s18}{#FFFFFF}▲" or "{ol}{s18}{#555555}▲")
        if i > 1 then
            up:SetTextTooltip(is_jp and "{ol}1 つ前へ" or "{ol}Move up")
            up:SetEventScript(ui.LBUTTONUP, "Another_warehouse_favorite_move")
            up:SetEventScriptArgString(ui.LBUTTONUP, tostring(class_id))
            up:SetEventScriptArgNumber(ui.LBUTTONUP, -1)
        end
        local down = fav:CreateOrGetControl("button", "fav_down" .. i, 276, y, 24, 26)
        AUTO_CAST(down)
        down:SetSkinName("None")
        down:SetTextAlign("center", "center")
        down:SetText(i < #list and "{ol}{s18}{#FFFFFF}▼" or "{ol}{s18}{#555555}▼")
        if i < #list then
            down:SetTextTooltip(is_jp and "{ol}1 つ後ろへ" or "{ol}Move down")
            down:SetEventScript(ui.LBUTTONUP, "Another_warehouse_favorite_move")
            down:SetEventScriptArgString(ui.LBUTTONUP, tostring(class_id))
            down:SetEventScriptArgNumber(ui.LBUTTONUP, 1)
        end
        local del = fav:CreateOrGetControl("button", "fav_del" .. i, 306, y, 26, 26)
        AUTO_CAST(del)
        del:SetSkinName("None")
        del:SetTextAlign("center", "center")
        del:SetText("{ol}{s18}{#FF6666}×")
        del:SetTextTooltip(is_jp and "{ol}お気に入りから外す" or "{ol}Remove from favorites")
        del:SetEventScript(ui.LBUTTONUP, "Another_warehouse_favorite_del")
        del:SetEventScriptArgString(ui.LBUTTONUP, tostring(class_id))
        y = y + 30
    end
    if #list == 0 then
        local empty = fav:CreateOrGetControl("richtext", "fav_empty", 12, y, 330, 22)
        AUTO_CAST(empty)
        empty:SetText(is_jp and "{ol}{#FFA500}{s16}まだ 1 つも入っていません" or
                          "{ol}{#FFA500}{s16}Nothing here yet")
        y = y + 30
    end
    y = y + 10
    fav:Resize(350, y)
    -- **位置は開くたびに計算し直さない。** 中身は足す / 消す / 並べ替えのたびに
    -- 組み直すので、そのつど g.settings_frame_pos へ**今の高さ**を渡すと、
    -- 行が 1 つ増えるたびに窓が 15px ずつ上へ跳ぶ(中央寄せは高さの半分だけ上げるため)。
    -- **初めて開いたときに決めた位置をその場で控える**ことで、以降は控えを使う。
    local etc = Another_warehouse_etc()
    local pos_x = etc.fav_x
    local pos_y = etc.fav_y
    if type(pos_x) ~= "number" or type(pos_y) ~= "number" then
        pos_x, pos_y = g.settings_frame_pos(350, y)
        etc.fav_x = pos_x
        etc.fav_y = pos_y
        Another_warehouse_save_settings()
    end
    fav:SetPos(pos_x, pos_y)
    fav:SetEventScript(ui.LBUTTONUP, "Another_warehouse_favorite_drag")
    fav:ShowWindow(1)
    -- **積み直さない形で積む。** この関数は足す / 消す / 並べ替えのたびに呼ばれるので、
    -- esc_register だと押すたびに最前面へ積み直されることになる。
    g.esc_register_keep(frame_name, "Another_warehouse_favorite_frame_close")
end

function Another_warehouse_favorite_drag(fav)
    local etc = Another_warehouse_etc()
    local x = fav:GetX()
    local y = fav:GetY()
    if x == etc.fav_x and y == etc.fav_y then
        return
    end
    etc.fav_x = x
    etc.fav_y = y
    Another_warehouse_save_settings()
end

-- **× と ESC で同じ動きにする。** どちらから閉じても倉庫の一覧を描き直す
-- (開いている間に足したぶんを反映するため)。
function Another_warehouse_favorite_frame_close()
    ui.DestroyFrame(addon_name_lower .. "awh_favorite")
    Another_warehouse_favorite_refresh_list()
end

-- お気に入りの編集窓が開いているか。倉庫とインベントリの右クリックが
-- 「お気に入りに足す」へ変わる条件。
function Another_warehouse_favorite_open()
    local fav = ui.GetFrame(addon_name_lower .. "awh_favorite")
    return fav ~= nil and fav:IsVisible() == 1
end

-- 倉庫の一覧を今のタブのまま描き直す。**スクロール位置は awh 側が控えている**ので、
-- 足すたびに先頭へ飛ぶことはない(Another_warehouse_set_scroll_pos)。
--
-- **検索語は空で渡さないこと。** 絞り込んだ状態でお気に入りを足す / 消すと、
-- 一覧だけ全件へ戻るのに検索欄には語が残る、という食い違いになる。
-- 語は Another_warehouse_search と同じく**検索欄を名前で引いて読む**。
function Another_warehouse_favorite_refresh_list()
    local awh = ui.GetFrame(addon_name_lower .. "awh")
    if not awh then
        return
    end
    AUTO_CAST(awh)
    local gb = GET_CHILD(awh, "gb")
    if not gb then
        return
    end
    AUTO_CAST(gb)
    local search_text = ""
    local accountwarehouse = ui.GetFrame("accountwarehouse")
    if accountwarehouse then
        local search_edit = GET_CHILD_RECURSIVELY(accountwarehouse, "awh_search_edit")
        if search_edit then
            AUTO_CAST(search_edit)
            search_text = search_edit:GetText() or ""
        end
    end
    gb:RemoveAllChild()
    Another_warehouse_frame_update(awh, gb, search_text, awh:GetUserIValue("TAB_INDEX"))
end

function Another_warehouse_favorite_move(frame, ctrl, class_id, delta)
    if Another_warehouse_favorite_swap(class_id, delta) then
        Another_warehouse_favorite_frame_open()
        Another_warehouse_favorite_refresh_list()
    end
end

function Another_warehouse_favorite_del(frame, ctrl, class_id, num)
    if Another_warehouse_favorite_delete(class_id) then
        Another_warehouse_favorite_frame_open()
        Another_warehouse_favorite_refresh_list()
    end
end

-- 倉庫 / インベントリの右クリックから呼ぶ。足せたら窓と一覧を描き直す。
function Another_warehouse_favorite_add_from_click(class_id)
    if Another_warehouse_favorite_add(class_id) then
        Another_warehouse_favorite_frame_open()
        Another_warehouse_favorite_refresh_list()
    end
end

function Another_warehouse_load_cid_settings()
    local json_path = string.format("../addons/%s/%s/another_warehouse.json", addon_name_lower, g.active_id)
    local json_settings = g.load_json(json_path)
    if json_settings and json_settings.chars and json_settings.chars[g.cid] then
        g.awh_settings.chars[g.cid] = json_settings.chars[g.cid]
    else
        local old_settings = g.load_json(g.another_warehouse_old_path)
        if old_settings and old_settings[g.cid] then
            g.awh_settings.chars[g.cid] = old_settings[g.cid]
            local char_data = g.awh_settings.chars[g.cid]
            if char_data.transfer then
                char_data.transfer = nil
            end
            if char_data.maney_check then
                char_data.money_check = char_data.maney_check
                char_data.maney_check = nil
            end
        else
            g.awh_settings.chars[g.cid] = {
                money_check = 0,
                name = g.login_name,
                item_check = 0,
                items = {}
            }
        end
    end
    Another_warehouse_save_settings()
end

function another_warehouse_on_init()
    if not g.awh_settings then
        Another_warehouse_load_settings()
    end
    if not g.awh_settings.chars[g.cid] then
        Another_warehouse_load_cid_settings()
    end
    local old_func = g.settings.another_warehouse.old_init_func
    if _G[old_func] then
        return
    end
    g.setup_hook_and_event(g.addon, 'ACCOUNTWAREHOUSE_CLOSE', "Another_warehouse_ACCOUNTWAREHOUSE_CLOSE", true)
    g.register_msg("OPEN_DLG_ACCOUNTWAREHOUSE", "Another_warehouse_OPEN_DLG_ACCOUNTWAREHOUSE")
    if g.settings.another_warehouse.use == 0 then
        Another_warehouse_frame_close()
        return
    end
    if g.get_map_type() == "City" then
        Another_warehouse_accountwarehouse_init()
    end
end

function Another_warehouse_accountwarehouse_init()
    g.another_warehouse_func = false
    if g.settings.another_warehouse.use == 0 then
        Another_warehouse_frame_close()
        return
    end
    g.register_msg("ACCOUNT_WAREHOUSE_ITEM_LIST", "Another_warehouse_on_msg")
    g.register_msg("ACCOUNT_WAREHOUSE_ITEM_ADD", "Another_warehouse_on_msg")
    g.register_msg("ACCOUNT_WAREHOUSE_ITEM_REMOVE", "Another_warehouse_on_msg")
    g.register_msg("ACCOUNT_WAREHOUSE_ITEM_CHANGE_COUNT", "Another_warehouse_on_msg")
    g.register_msg("ACCOUNT_WAREHOUSE_ITEM_IN", "Another_warehouse_on_msg")
    if type(_G["YAACCOUNTINVENTORY_ON_INIT"]) == "function" then
        _G["YAACCOUNTINVENTORY_ON_INIT"] = nil
    end
    local functionName = "WAREHOUSEMANAGER_ON_INIT"
    if type(_G["WAREHOUSEMANAGER_ON_INIT"]) == "function" then
        _G["WAREHOUSEMANAGER_ON_INIT"] = nil
    end
    g.awh_new_stack_add_item = {}
end

function Another_warehouse_on_msg(frame, msg, str, num)
    if g.settings.another_warehouse.use == 0 then
        return
    end
    local awh = ui.GetFrame(addon_name_lower .. "awh")
    -- 倉庫を閉じた直後(AWH の窓は Destroy 済み)にも、搬入の結果の通知は遅れて届く。
    -- 窓が無ければ描き直す先も無いので何もしない(以前はここで落ちていた)
    local gb = awh and GET_CHILD(awh, "gb")
    if not gb then
        g.vlog("another_warehouse: 窓が無いので %s を見送った", tostring(msg))
        return
    end
    AUTO_CAST(gb)
    local cur_pos = gb:GetScrollCurPos()
    awh:SetUserValue("SCROLL_POS", cur_pos)
    if msg == 'ACCOUNT_WAREHOUSE_ITEM_REMOVE' then
        -- **一覧の作り直しを先に予約すること。** 後ろに置くと、手前の見た目の後始末が
        -- 落ちたときに一覧が更新されないまま残る(実際にそうなっていた)。
        awh:RunUpdateScript("Another_warehouse_frame_update_remove", 3.0)
        Another_warehouse_remove_recurse_guid(awh, str)
        return
    end
    local index = awh:GetUserIValue("TAB_INDEX")
    Another_warehouse_frame_update(awh, gb, "", index)
end

function Another_warehouse_frame_update_remove(awh)
    awh:StopUpdateScript("Another_warehouse_frame_update_remove")
    local gb = GET_CHILD(awh, "gb")
    AUTO_CAST(gb)
    local index = awh:GetUserIValue("TAB_INDEX")
    Another_warehouse_frame_update(awh, gb, "", index)
    return 0
end

function Another_warehouse_remove_recurse_guid(awh, guid)
    -- **ui.GetFocusObject() はスロットとは限らない。** 今フォーカスのあるコントロールを
    -- 返すだけなので、ボタンなどが返ると GetIcon が無く
    -- 「attempt to call a nil value (method 'GetIcon')」で落ちる。
    -- 倉庫からアイテムが減るたびに踏んでいて、この関数が落ちると呼び元の
    -- Another_warehouse_on_msg も止まり、**一覧が更新されないまま残っていた**。
    --
    -- 素も GetFocusObject の戻り値は GetClassName() == "slot" を見てから使っている
    -- (ui.ipf/uiscp/lib_mouse.lua の _UPDATE_MOUSE_CURSOR)。
    local slot = ui.GetFocusObject()
    if not slot or slot:GetClassName() ~= "slot" then
        return
    end
    AUTO_CAST(slot)
    local icon = slot:GetIcon()
    if not icon then
        return
    end
    local icon_info = icon:GetInfo()
    if not icon_info then
        return
    end
    if icon_info:GetIESID() == guid then
        slot:ClearIcon()
        slot:SetSkinName("invenslot2")
        slot:SetText("")
        slot:RemoveAllChild()
    end
end

-- 入出金の履歴(visgBox)の表示直しは 2026-12-25 の刷新でやめた。
-- 以前は素の AccountVisLog(ui.ipf/uixml/controlset.xml)の inputVis が margin 100 / 幅 120 /
-- 既定値 "ZZZZZ…" で桁がずれていたので、inputVis を隠して自前の文字(" new_input")を重ねていた。
-- 刷新後の AccountVisLog は inputVis が margin 150 / 幅 140 / 茶色の字 / 既定値 "0" に作り直され、
-- 直す必要が無くなった。重ねたままだと、明るくなった背景に色指定なしの字を重ねるうえ、
-- 既定値の判定("ZZZZZ" を含むか)が効かなくなって**出金の行の入金欄に "0" を出す**。

function Another_warehouse_ACCOUNTWAREHOUSE_CLOSE()
    local inventory = ui.GetFrame("inventory")
    SET_INV_LBTN_FUNC(inventory, "None")
    INVENTORY_SET_CUSTOM_RBTNDOWN("None")
    local monstercardslot = ui.GetFrame("monstercardslot")
    monstercardslot:SetLayerLevel(96)
    ui.DestroyFrame(addon_name_lower .. "awh")
    ui.DestroyFrame(addon_name_lower .. "awh_setting")
    -- **お気に入りの窓も必ず畳むこと。** 残すと画面に浮いたままになるうえ、
    -- Another_warehouse_favorite_open が真のままなので、倉庫を開き直したときに
    -- 倉庫とインベントリの右クリックが搬出入ではなく「お気に入りに足す」になる。
    ui.DestroyFrame(addon_name_lower .. "awh_favorite")
    if g.settings.another_warehouse.use == 0 then
        return
    end
    Another_warehouse_set_item_close()
end

function Another_warehouse_frame_close(parent, ctrl)
    Another_warehouse_ACCOUNTWAREHOUSE_CLOSE()
    local accountwarehouse = ui.GetFrame('accountwarehouse')
    if accountwarehouse:IsVisible() == 1 then
        INVENTORY_SET_CUSTOM_RBTNDOWN("ACCOUNT_WAREHOUSE_INV_RBTN")
    else
        INVENTORY_SET_CUSTOM_RBTNDOWN("None")
    end
    ui.DestroyFrame(addon_name_lower .. "awh")
    local accountwarehouse = ui.GetFrame("accountwarehouse")
    local accountwarehousefilter = GET_CHILD_RECURSIVELY(accountwarehouse, "accountwarehousefilter")
    accountwarehousefilter:ShowWindow(1)
    local accountwarehouse = ui.GetFrame("accountwarehouse")
    local accountwarehouse_tab = GET_CHILD_RECURSIVELY(accountwarehouse, "accountwarehouse_tab")
    accountwarehouse_tab:ShowWindow(1)
    local richtext_1 = GET_CHILD_RECURSIVELY(accountwarehouse, "richtext_1")
    richtext_1:ShowWindow(1)
    local itemcnt = GET_CHILD_RECURSIVELY(accountwarehouse, "itemcnt")
    itemcnt:ShowWindow(1)
    local slotgbox = GET_CHILD_RECURSIVELY(accountwarehouse, "slotgbox")
    slotgbox:ShowWindow(1)
    local richtext_3 = GET_CHILD_RECURSIVELY(accountwarehouse, "richtext_3")
    richtext_3:ShowWindow(1)
    local t_useprice = GET_CHILD_RECURSIVELY(accountwarehouse, "t_useprice")
    if t_useprice then
        t_useprice:ShowWindow(1)
    end
    local DepositSkin = accountwarehouse:GetChildRecursively("DepositSkin")
    AUTO_CAST(DepositSkin)
    -- 高さは決め打ち(以前は 35)ではなく、広げる前の高さへ戻す。
    Another_warehouse_money_input_restore(accountwarehouse)
    local buttons = {"cancel", "m1", "m5", "m10", "m50", "m100", "allout", "allin"}
    for _, name in ipairs(buttons) do
        DepositSkin:RemoveChild(name)
    end
    local gbox = GET_CHILD_RECURSIVELY(accountwarehouse, "gbox")
    DESTROY_CHILD_BYNAME(gbox, "awh_search_edit")
    DESTROY_CHILD_BYNAME(gbox, "awh_setting")
    DESTROY_CHILD_BYNAME(gbox, "awh_help")
    DESTROY_CHILD_BYNAME(gbox, "awh_leave")
    DESTROY_CHILD_BYNAME(gbox, "awh_display_change")
    DESTROY_CHILD_BYNAME(gbox, "awh_favorite")
    DESTROY_CHILD_BYNAME(gbox, "awh_take")
    DESTROY_CHILD_BYNAME(gbox, "awh_count_text")
    DESTROY_CHILD_BYNAME(gbox, "awh_close")
    DESTROY_CHILD_BYNAME(gbox, "awh_name_text")
end

function Another_warehouse_OPEN_DLG_ACCOUNTWAREHOUSE()
    if g.settings.another_warehouse.use == 0 then
        local accountwarehouse = ui.GetFrame('accountwarehouse')
        if accountwarehouse:IsVisible() == 1 then
            INVENTORY_SET_CUSTOM_RBTNDOWN("ACCOUNT_WAREHOUSE_INV_RBTN")
        else
            INVENTORY_SET_CUSTOM_RBTNDOWN("None")
        end
        return
    end
    local monstercardslot = ui.GetFrame("monstercardslot")
    monstercardslot:SetLayerLevel(98)
    local accountwarehouse = ui.GetFrame("accountwarehouse")
    local accountwarehousefilter = GET_CHILD_RECURSIVELY(accountwarehouse, "accountwarehousefilter")
    accountwarehousefilter:ShowWindow(0)
    local accountwarehouse = ui.GetFrame("accountwarehouse")
    local accountwarehouse_tab = GET_CHILD_RECURSIVELY(accountwarehouse, "accountwarehouse_tab")
    accountwarehouse_tab:ShowWindow(0)
    local richtext_1 = GET_CHILD_RECURSIVELY(accountwarehouse, "richtext_1")
    richtext_1:ShowWindow(0)
    local itemcnt = GET_CHILD_RECURSIVELY(accountwarehouse, "itemcnt")
    itemcnt:ShowWindow(0)
    local slotgbox = GET_CHILD_RECURSIVELY(accountwarehouse, "slotgbox")
    slotgbox:ShowWindow(0)
    local richtext_3 = GET_CHILD_RECURSIVELY(accountwarehouse, "richtext_3")
    richtext_3:ShowWindow(0)
    -- 2026-12-25 の倉庫の窓は、スロット欄の下に説明文(t_useprice「取引可能なアイテムを保管できます…」)を
    -- 直接置くようになった。消さないと AWH のタブの隙間から透けて見える
    local t_useprice = GET_CHILD_RECURSIVELY(accountwarehouse, "t_useprice")
    if t_useprice then
        t_useprice:ShowWindow(0)
    end
    local gbox = GET_CHILD_RECURSIVELY(accountwarehouse, "gbox")
    gbox:RemoveChild("awh_search_edit")
    local search_edit = gbox:CreateOrGetControl("edit", "awh_search_edit", 0, 0, 295, 35)
    AUTO_CAST(search_edit)
    search_edit:SetFontName("white_18_ol")
    search_edit:SetTextAlign("left", "center")
    search_edit:SetSkinName("inventory_serch")
    local margin = search_edit:GetMargin()
    search_edit:SetMargin(margin.left + 115, margin.top + 20, margin.right, margin.bottom)
    search_edit:SetEventScript(ui.ENTERKEY, "Another_warehouse_search")
    -- 倉庫の一覧は作り直しが重いので、素の 0.3 秒より少し伸ばす
    g.setup_incremental_search(search_edit, "Another_warehouse_search", nil, 0.5)
    local search_btn = search_edit:CreateOrGetControl("button", "search_btn", 0, 0, 60, 38)
    AUTO_CAST(search_btn)
    search_btn:SetImage("inven_s")
    search_btn:SetGravity(ui.RIGHT, ui.TOP)
    search_btn:SetEventScript(ui.LBUTTONUP, "Another_warehouse_search")
    local awsetting = gbox:CreateOrGetControl("button", "awh_setting", 0, 0, 30, 43)
    AUTO_CAST(awsetting)
    awsetting:SetText("{img config_button_normal 27 27}")
    awsetting:SetEventScript(ui.LBUTTONUP, "Another_warehouse_setting_frame_init")
    awsetting:SetMargin(145, 60, 0, 0)
    awsetting:SetSkinName("None")
    awsetting:SetTextTooltip(g.lang == "Japanese" and "{ol}[AWH]{nl}自動倉庫設定" or
                                 "{ol}[AWH]{nl}Automatic warehousing setup")
    local help = gbox:CreateOrGetControl('button', "awh_help", 0, 0, 30, 30)
    AUTO_CAST(help);
    help:SetText("{ol}{img question_mark 20 20}")
    help:SetMargin(115, 67, 0, 0)
    help:SetTextTooltip("{ol}[AWH] HELP")
    help:SetSkinName("test_pvp_btn")
    help:SetEventScript(ui.LBUTTONUP, "Another_warehouse_help")
    local leave = gbox:CreateOrGetControl('checkbox', "awh_leave", 0, 0, 30, 30)
    AUTO_CAST(leave);
    leave:SetCheck(g.awh_settings.etc.leave_item)
    leave:SetMargin(180, 67, 0, 0)
    leave:SetEventScript(ui.LBUTTONUP, "Another_warehouse_setting_check")
    local tooltip_text = g.lang == "Japanese" and "{ol}チェックすると倉庫に1個残します" or
                             "{ol}Check leaves one in the warehouse"
    leave:SetTextTooltip(tooltip_text)
    local display_change = gbox:CreateOrGetControl('checkbox', "awh_display_change", 0, 0, 30, 30)
    AUTO_CAST(display_change);
    display_change:SetCheck(g.awh_settings.etc.display_change or 0)
    display_change:SetMargin(215, 67, 0, 0)
    display_change:SetEventScript(ui.LBUTTONUP, "Another_warehouse_setting_check")
    local tooltip_text = g.lang == "Japanese" and "{ol}チェックすると表示切替" or
                             "{ol}Check to switch display"
    display_change:SetTextTooltip(tooltip_text)
    display_change:ShowWindow(1)
    -- お気に入りの編集窓を開くボタン。**TAKE SET の左隣**に置く(どちらも
    -- 「よく出すものをまとめる」話なので、離すと関係が読み取れない)。
    local fav_btn = gbox:CreateOrGetControl("button", "awh_favorite", 0, 0, 40, 43)
    AUTO_CAST(fav_btn)
    fav_btn:SetText("{ol}{s20}{#FFD900}★")
    fav_btn:SetMargin(265, 60, 0, 0)
    fav_btn:SetSkinName("test_pvp_btn")
    fav_btn:SetEventScript(ui.LBUTTONUP, "Another_warehouse_favorite_frame_open")
    fav_btn:SetTextTooltip(g.lang == "Japanese" and
                               "{ol}[AWH]{nl}お気に入りの編集{nl}よく出すものを一覧の先頭へ固定します" or
                               "{ol}[AWH]{nl}Edit favorites{nl}Pins the items you take out most to the top")
    local take = gbox:CreateOrGetControl("button", "awh_take", 10, 0, 100, 43)
    AUTO_CAST(take)
    take:SetText("{@st66b}TAKE SET")
    take:SetEventScript(ui.LBUTTONUP, "Another_warehouse_take_context")
    take:SetEventScript(ui.RBUTTONUP, "Another_warehouse_setting_context")
    take:SetMargin(310, 60, 0, 0)
    take:SetSkinName("test_pvp_btn")
    take:SetTextTooltip(g.lang == "Japanese" and
                            "{ol}左クリック: 倉庫からセットで搬出します{nl}右クリック: セット設定を呼び出します" or
                            "{ol}left-click: Move set from warehouse{nl}Right-click: Call up set settings")
    local max_count = Another_warehouse_get_maxcount()
    local item_count = Another_warehouse_item_count()
    local count_text = gbox:CreateOrGetControl("richtext", "awh_count_text", 0, 0, 200, 24)
    AUTO_CAST(count_text)
    count_text:SetMargin(420, 73, 0, 0)
    count_text:SetText("{@st42}" .. item_count .. "/" .. max_count .. "{/}")
    count_text:SetFontName("white_16_ol")
    local awclose = gbox:CreateOrGetControl("button", "awh_close", 10, 0, 100, 43)
    AUTO_CAST(awclose)
    awclose:SetText("{@st66b}AW CLOSE")
    awclose:SetEventScript(ui.LBUTTONUP, "Another_warehouse_frame_close")
    awclose:SetMargin(10, 60, 0, 0)
    awclose:SetSkinName("test_pvp_btn")
    local name_text = gbox:CreateOrGetControl("richtext", "awh_name_text", 15, 0, 200, 24)
    AUTO_CAST(name_text)
    name_text:SetMargin(10, 10, 0, 0)
    name_text:SetText("{#000000}{s18}" .. g.login_name .. "{/}")
    Another_warehouse_frame_over_lap()
    Another_warehouse_money_input_btn(accountwarehouse)
end

-- 入出金の早押しボタン(C / 1M … / ALL)の置き方。
--
-- **2026-12-25 の刷新で、倉庫の下の帯(logBox)が詰めて作り直された。** 以前は DepositSkin を
-- 高さ 45 にして、その下端へ 50px のボタンを右から 8 個並べていたが、新しい DepositSkin は
-- 幅 398 / 高さ 34 で 8 * 50 = 400 が入らず、すぐ下に履歴の枠(detailgBox)が詰まっているので
-- 高さを足すと重なる。
--
-- IMC が本家 Nexus Addons v1.1.6 向けに入れた互換処理(ui.ipf/uiscp/addon_compatibility.lua の
-- nexus116Warehouse)と同じやり方にする: logBox と DepositSkin を**ボタン 1 行ぶん高くし**、
-- ボタンを DepositSkin の元の高さの下へ**等幅で横 1 列**に並べる(右から cancel, m1, …, allin)。
-- logBox は layout_gravity="center bottom" なので上へ伸び、下端に付いた detailgBox はそのまま。
-- **元の高さは logBox に控えておき、閉じるときに戻す**(Another_warehouse_money_input_restore)。
-- 控えが既にあれば控えを使う(開き直すたびに 1 行ずつ伸びていかないように)。
g.AWH_LOG_HEIGHT_KEY = "AWH_LOG_ORIGINAL_HEIGHT"
g.AWH_MONEY_ROW_HEIGHT = 25

function Another_warehouse_money_input_restore(accountwarehouse)
    if not accountwarehouse then
        return
    end
    local log_box = GET_CHILD_RECURSIVELY(accountwarehouse, "logBox")
    local DepositSkin = accountwarehouse:GetChildRecursively("DepositSkin")
    if log_box then
        local height = log_box:GetUserIValue(g.AWH_LOG_HEIGHT_KEY)
        if height > 0 then
            log_box:Resize(log_box:GetWidth(), height)
            log_box:SetUserValue(g.AWH_LOG_HEIGHT_KEY, 0)
        end
    end
    if DepositSkin then
        AUTO_CAST(DepositSkin)
        DepositSkin:Resize(DepositSkin:GetWidth(), DepositSkin:GetOriginalHeight())
    end
end

function Another_warehouse_money_input_btn(accountwarehouse)
    local DepositSkin = accountwarehouse:GetChildRecursively("DepositSkin")
    AUTO_CAST(DepositSkin)
    local log_box = GET_CHILD_RECURSIVELY(accountwarehouse, "logBox")
    local row_h = g.AWH_MONEY_ROW_HEIGHT
    local top = DepositSkin:GetOriginalHeight()
    if log_box then
        local height = log_box:GetUserIValue(g.AWH_LOG_HEIGHT_KEY)
        if height <= 0 then
            height = log_box:GetHeight()
            log_box:SetUserValue(g.AWH_LOG_HEIGHT_KEY, height)
        end
        log_box:Resize(log_box:GetWidth(), height + row_h)
    else
        g.vlog("{#FF6347}another_warehouse: 倉庫の logBox が見つからないので入出金ボタンの帯を広げられません{/}")
    end
    DepositSkin:Resize(DepositSkin:GetWidth(), top + row_h)
    local moneyInput = accountwarehouse:GetChildRecursively("moneyInput")
    AUTO_CAST(moneyInput)
    moneyInput:SetText("0")
    local buttons = {{
        name = "cancel",
        text = "C",
        val = 0
    }, {
        name = "m1",
        text = "1M",
        val = 1000000
    }, {
        name = "m5",
        text = "5M",
        val = 5000000
    }, {
        name = "m10",
        text = "10M",
        val = 10000000
    }, {
        name = "m50",
        text = "50M",
        val = 50000000
    }, {
        name = "m100",
        text = "100M",
        val = 100000000
    }, {
        name = "allout",
        text = "{img chul_arrow 10 10}ALL",
        val = nil
    }, {
        name = "allin",
        text = "{img in_arrow 10 10}ALL",
        val = nil
    }}
    local text_style = "{@st66b}{s12}"
    local btn_w = math.floor(DepositSkin:GetWidth() / #buttons)
    local left = math.floor((DepositSkin:GetWidth() - btn_w * #buttons) / 2)
    for i, data in ipairs(buttons) do
        local btn = DepositSkin:CreateOrGetControl("button", data.name, 0, 0, btn_w, row_h)
        AUTO_CAST(btn)
        -- CreateOrGetControl は既にあるものの位置と大きさを変えないので、毎回置き直す。
        btn:Resize(btn_w, row_h)
        btn:SetOffset(left + (#buttons - i) * btn_w, top)
        btn:SetText(text_style .. data.text)
        btn:SetSkinName("test_pvp_btn")
        btn:SetEventScript(ui.LBUTTONUP, "Another_warehouse_money_input_lbtn")
        if data.val ~= nil then
            btn:SetEventScriptArgNumber(ui.LBUTTONUP, data.val)
            btn:SetEventScript(ui.RBUTTONUP, "Another_warehouse_money_input_rbtn")
            btn:SetEventScriptArgNumber(ui.RBUTTONUP, data.val)
        end
    end
end

function Another_warehouse_money_input_lbtn(parent, ctrl, str, num)
    local accountwarehouse = ctrl:GetTopParentFrame()
    local moneyInput = accountwarehouse:GetChildRecursively("moneyInput")
    AUTO_CAST(moneyInput)
    local handle = accountwarehouse:GetUserIValue('HANDLE')
    if ctrl:GetName() == "allout" then
        local item_list = session.GetEtcItemList(IT_ACCOUNT_WAREHOUSE)
        local guid_list = item_list:GetGuidList()
        local sorted_guid_list = item_list:GetSortedGuidList()
        local sorted_cnt = sorted_guid_list:Count()
        local iesid
        for i = 0, sorted_cnt - 1 do
            local guid = sorted_guid_list:Get(i)
            local inv_item = item_list:GetItemByGuid(guid)
            local obj = GetIES(inv_item:GetObject());
            if obj.ClassName == MONEY_NAME then
                moneyInput:SetText(GET_COMMAED_STRING(inv_item:GetAmountStr()))
                return
            end
        end
        moneyInput:SetText("0")
    elseif ctrl:GetName() == "allin" then
        local silver = session.GetInvItemByName(MONEY_NAME)
        if silver then
            moneyInput:SetText(GET_COMMAED_STRING(silver:GetAmountStr()))
        else
            moneyInput:SetText("0")
        end
    elseif ctrl:GetName() == "cancel" then
        moneyInput:SetText("0")
    else
        local current_val_str = string.gsub(moneyInput:GetText(), ",", "")
        local current_val = tonumber(current_val_str) or 0
        moneyInput:SetText(GET_COMMAED_STRING(SumForBigNumberInt64(current_val, "+" .. num)))
    end
end

function Another_warehouse_money_input_rbtn(parent, ctrl, str, num)
    local accountwarehouse = ctrl:GetTopParentFrame()
    local moneyInput = accountwarehouse:GetChildRecursively("moneyInput")
    AUTO_CAST(moneyInput)
    if ctrl:GetName() == "cancel" then
        moneyInput:SetText("0")
        return
    end
    local current_val_str = string.gsub(moneyInput:GetText(), ",", "")
    local current_val = tonumber(current_val_str) or 0
    if (current_val - num) > 0 then
        moneyInput:SetText(GET_COMMAED_STRING(SumForBigNumberInt64(current_val, "-" .. num)))
    else
        moneyInput:SetText("0")
    end
end

function Another_warehouse_frame_over_lap()
    local awh = ui.CreateNewFrame("notice_on_pc", addon_name_lower .. "awh", 0, 0, 670, 570)
    AUTO_CAST(awh)
    awh:SetGravity(ui.LEFT, ui.TOP)
    awh:MoveFrame(0, 0)
    awh:SetOffset(0, 205)
    awh:SetSkinName("None")
    awh:EnableMove(0)
    awh:EnableHittestFrame(1)
    awh:SetLayerLevel(97)
    awh:RemoveAllChild()
    local gb_x = g.AWH_TAB_WIDTH + 5
    local gb = awh:CreateOrGetControl("groupbox", "gb", gb_x, 0, 0, 0)
    AUTO_CAST(gb)
    gb:EnableScrollBar(1)
    gb:SetSkinName("test_frame_midle")
    awh:Resize(670, 570)
    gb:Resize(658 - gb_x, 560)
    g.vlog("another_warehouse: 一覧の枠 x=%d w=%d 木の幅=%d", gb_x, gb:GetWidth(), g.AWH_TREE_WIDTH)
    awh:ShowWindow(1)
    local inventory = ui.GetFrame("inventory")
    INVENTORY_SET_CUSTOM_RBTNDOWN("Another_warehouse_inv_rbtn")
    SET_INV_LBTN_FUNC(inventory, "Another_warehouse_inv_lbtn")
    Another_warehouse_tab_change(awh, gb, "", 0)
    Another_warehouse_auto_func_start(awh)
end

-- ── 分類(2026-12-25 の UI 刷新でタグ方式へ移った) ─────────────────────
-- 以前は inven_baseid の木(TreeGroup / TreeSSetTitle / MergedTreeTitle)で一覧を組んでいたが、
-- 刷新で **品物 → inven_baseid を引く手段が無くなった**(素の INV_GET_INVEN_BASEIDCLS_BY_ITEMGUID /
-- GET_INVENTORY_TREEGROUP が lib_inventory.lua から消え、その中で使っていたネイティブの
-- GetInvenBaseID も exe から消えた)。呼ぶと nil 呼び出しで落ち、倉庫の一覧が空になっていた。
--
-- 新しい素のインベントリ(addon.ipf/inventory/inventory.lua)は、品物の分類を
-- shared.ipf/script/inventory_item_tags.lua の INV_GET_ITEM_TAG(itemCls) → (タグ, 小分類) で決め、
-- タグごとのフィルタ(INV_QUICK_FILTERS)と小分類(INV_FILTER_DETAILS)で絞っている。こちらも同じ形にする:
--   * タブ = タグ(「すべて」+ INV_GET_ITEM_TAGS() から 'Quest' を除いたもの)
--   * 一覧の大見出し = タグ、小見出し = 小分類
--   * 見出しの名前 = 素のインベントリの userconfig `INV_FILTER_LABEL_<キー>`(inventory.xml)
-- 'Quest' を外すのは、以前も TreeGroup が Quest のものを出していなかったため(倉庫へ入らない)。

-- 小分類の並び。**素の inventory.lua の INV_FILTER_DETAILS と同じ順**(あちらはファイル内の
-- local なので参照できない)。素が小分類を足したら、ここに無いものは末尾へ回る(消えはしない)。
g.AWH_TAG_DETAILS = {
    Equip = {"Weapon", "Armor", "Accessory", "Special"},
    Gem = {"Skill", "Color", "Relic", "Aether"},
    Card = {"Standard", "Legend", "Goddess"},
    Look = {"Costume", "Head", "Toy"},
    Growth = {"Icor", "Reinforce", "Gem", "Card", "Core", "Other"},
    Consume = {"Combat", "Scroll", "Box", "Book", "Token", "Multiplier", "Premium", "Other"},
    Craft = {"Recipe", "Material"},
    Life = {"Pharmacy", "Fishing", "Housing", "Collection"},
    Archeology = {"Artifact", "Material", "Management", "Portal"}
}
-- 「消費 > その他」から、以前の「プレミアム」(inven_baseid の TreeGroup が Premium)だった品物を
-- 分ける小分類のキー。素の小分類には無いので、名前は Another_warehouse_tag_label が持つ。
-- 刷新前は MarketCategory が Premium_Consume / Premium_Special の品物がここに入っていた
-- (外見系の Premium_Costume などは素が「外形」へ入れるので対象外)。
g.AWH_PREMIUM_DETAIL = "Premium"

-- 素の (タグ, 小分類) のうち、「消費 > その他」で MarketCategory が Premium_ で始まるものを
-- プレミアムの小分類へ移す。それ以外は受け取ったまま返す。Another Inventory からも呼ぶ。
-- **素のフィルタとの照合には、移す前の小分類を使うこと**(素の INV_FILTER_DETAIL に Premium は無い)。
function Another_warehouse_premium_detail(item_cls, tag, detail)
    if tag == "Consume" and detail == "Other" then
        local category = TryGetProp(item_cls, "MarketCategory", "None")
        if type(category) == "string" and string.sub(category, 1, 8) == "Premium_" then
            return g.AWH_PREMIUM_DETAIL
        end
    end
    return detail
end

-- どのタグにも当たらない品物の置き場。**黙って捨てない**(倉庫から出せなくなる)。
-- 「すべて」のタブの末尾にだけ出す。名前は素の INV_FILTER_LABEL_Other(「その他」)。
g.AWH_OTHER_GROUP = "Other"

-- タブの並び。1 番は「すべて」。素の INV_GET_ITEM_TAGS() が無い(刷新前の)クライアントでは
-- タグで分けられないので「すべて」だけにする。
function Another_warehouse_tab_keys()
    if g.awh_tab_keys then
        return g.awh_tab_keys
    end
    local keys = {"All"}
    if type(INV_GET_ITEM_TAGS) == "function" then
        for _, tag in ipairs(INV_GET_ITEM_TAGS()) do
            if tag ~= "Quest" then
                table.insert(keys, tag)
            end
        end
    end
    g.awh_tab_keys = keys
    g.vlog("another_warehouse: タブ %d 個 (%s)", #keys, table.concat(keys, ","))
    return keys
end

-- 見出しの名前。素のインベントリと同じ辞書を使う(inventory.xml の INV_FILTER_LABEL_<キー>)。
-- 引けなければキーをそのまま出す(空の見出しにしない)。
function Another_warehouse_tag_label(key)
    if key == nil then
        return ""
    end
    if key == g.AWH_PREMIUM_DETAIL then
        return g.lang == "Japanese" and "プレミアム" or g.lang == "kr" and "프리미엄" or "Premium"
    end
    local inventory = ui.GetFrame("inventory")
    local label = inventory and inventory:GetUserConfig("INV_FILTER_LABEL_" .. key) or nil
    if label == nil or label == "" or label == "None" then
        return key
    end
    return dic.getTranslatedStr(label)
end

-- 品物 → (タグ, 小分類)。一覧に出さないもの(シルバー・クエスト品)は nil。
-- タグが付かないものは g.AWH_OTHER_GROUP へ寄せる。
function Another_warehouse_classify(item_cls)
    if item_cls == nil then
        return nil
    end
    if item_cls.ClassName == MONEY_NAME or TryGetProp(item_cls, "GroupName", "None") == "Money" then
        return nil
    end
    if type(INV_GET_ITEM_TAG) ~= "function" then
        if not g.awh_no_tag_warned then
            g.awh_no_tag_warned = true
            g.vlog("{#FF6347}another_warehouse: INV_GET_ITEM_TAG が無いので分類せずに並べます{/}")
        end
        return g.AWH_OTHER_GROUP, nil
    end
    local tag, detail = INV_GET_ITEM_TAG(item_cls)
    if tag == "Quest" then
        return nil
    end
    if tag == nil then
        return g.AWH_OTHER_GROUP, nil
    end
    return tag, Another_warehouse_premium_detail(item_cls, tag, detail)
end

-- 小分類が何番目か(見つからなければ末尾)。
function Another_warehouse_detail_order(tag, detail)
    local list = g.AWH_TAG_DETAILS[tag] or {}
    for i, known in ipairs(list) do
        if known == detail then
            return i
        end
    end
    return #list + 1
end

-- 小分類ごとのスロットセットの名前。**タグを必ず含めること**(Craft と Archeology の両方に
-- 'Material' があり、Growth の 'Gem' / 'Card' はタグ名とも重なる)。
function Another_warehouse_slotset_name(tag, detail)
    return "sset_" .. tag .. "_" .. (detail or "None")
end

function Another_warehouse_tab_change(awh, ctrl, search_text, index)
    local tab_index = awh:GetUserIValue("TAB_INDEX")
    -- タブを切り替えたときは検索欄を空へ戻す。ただし **検索から来たときは戻さない**。
    -- ここへは Another_warehouse_search からも来る(タブ 1 固定で呼ぶ)ので、無条件に
    -- 空にすると、打鍵のたびに検索し直すインクリメンタル検索で入力が 1 文字目で消える。
    -- タブのクリック経由では search_text は常に空(SetEventScriptArgString を付けていない)、
    -- 検索経由では入力文字列が入るので、これで両者を見分けられる。
    if tab_index ~= index and (search_text == nil or search_text == "") then
        local accountwarehouse = ui.GetFrame("accountwarehouse")
        local search_edit = GET_CHILD_RECURSIVELY(accountwarehouse, "awh_search_edit")
        search_edit:SetText("")
        g.search_clear_sync(search_edit)
    end
    if index == 0 then
        -- 0 は「まだ何も選んでいない」の印。「すべて」(1 番)へ落とす。
        index = 1
    end
    awh:SetUserValue("TAB_INDEX", index)
    -- **タブは旧来のインベントリのタブ絵。** 分類はタグ方式(素のフィルタと同じ)で、絵とは 1 対 1 に
    -- 対応しないので、タグごとに近い絵を当てている(core の g.INV_TAG_ICONS。2026-12-25 の刷新直後は
    -- 素のフィルタと同じ文字ボタンにしていたが、旧来の見た目に戻してほしいという要望で絵に戻した)。
    --
    -- お気に入りのタブは一番上(番号は g.AWH_FAVORITE_TAB)。タグのタブは 1 番から。
    -- 枠の高さ(560)は倉庫の窓に合わせた固定値なので、13 段(お気に入り + 12)が収まる送りにする。
    local tab_step = 43
    local tab_w = g.AWH_TAB_WIDTH
    -- 絵は 40x55 で送りは 43 なので、下の 12 ずつが次のタブの下に重なる(重なるのは絵の下の余白)。
    -- 名前はツールチップで出す。部品の名前は文字のボタン(tab_*)と分ける(型の違う同名の部品を作らない)。
    local x = 5 + math.floor((tab_w - g.INV_TAG_ICON_W) / 2)
    local fav_tab = g.inv_tag_icon_tab(awh, "itab_awh_favorite", x, 0, "Favorite", index == g.AWH_FAVORITE_TAB,
        g.lang == "Japanese" and "お気に入りだけ表示" or "Show favorites only")
    fav_tab:SetEventScript(ui.LBUTTONDOWN, "Another_warehouse_tab_change")
    fav_tab:SetEventScriptArgNumber(ui.LBUTTONDOWN, g.AWH_FAVORITE_TAB)
    for i, key in ipairs(Another_warehouse_tab_keys()) do
        local tab = g.inv_tag_icon_tab(awh, "itab_" .. key, x, i * tab_step, key, i == index,
            Another_warehouse_tag_label(key))
        tab:SetEventScript(ui.LBUTTONDOWN, "Another_warehouse_tab_change")
        tab:SetEventScriptArgNumber(ui.LBUTTONDOWN, i)
    end
    local gb = GET_CHILD(awh, "gb")
    AUTO_CAST(gb)
    gb:RemoveAllChild()
    Another_warehouse_frame_update(awh, gb, search_text, index)
end

function Another_warehouse_frame_update(awh, gb, search_text, index)
    local tree = gb:CreateOrGetControl("tree", "inventory_tree", 5, 10, 0, 0)
    AUTO_CAST(tree)
    tree:Clear()
    tree:InvalidateTree()
    tree:EnableDrawFrame(false)
    tree:EnableDrawTreeLine(false)
    tree:SetFitToChild(true, 20) -- 下の余白
    tree:SetFontName("white_20_ol")
    tree:SetTabWidth("15")
    tree:Resize(g.AWH_TREE_WIDTH, 0)
    local item_list = session.GetEtcItemList(IT_ACCOUNT_WAREHOUSE)
    local sorted_guid_list = item_list:GetSortedGuidList()
    local tab_keys = Another_warehouse_tab_keys()
    if index == 0 then
        index = 1
    end
    -- 絞り込むタグ。nil = 全部(「すべて」のタブ)。
    local current_tag = nil
    if index ~= g.AWH_FAVORITE_TAB and index > 1 then
        current_tag = tab_keys[index]
    end
    -- お気に入り。**一覧を 1 回舐める間に使い回す**(1 件ごとに作り直すと、
    -- 倉庫の中身が多い人ほど遅くなる)。
    local fav_index = Another_warehouse_favorite_index()
    local fav_only = (index == g.AWH_FAVORITE_TAB)
    -- お気に入りの帯を出すのは「すべて」のタブと、お気に入りのタブだけ。
    -- 種類ごとのタブにも出すと、そのタブに関係ないものが先頭に並ぶことになる。
    local show_fav_group = fav_only or index == 1
    local fav_items = {}
    -- 見えるもの: { item, cls, tag, detail }
    local entries = {}
    local group_counts = {}
    local slotset_counts = {}
    local total_seen = 0
    for i = 0, sorted_guid_list:Count() - 1 do
        local warehouse_item = item_list:GetItemByGuid(sorted_guid_list:Get(i))
        if warehouse_item then
            local item_cls = GetIES(warehouse_item:GetObject())
            local tag, detail = Another_warehouse_classify(item_cls)
            if tag then
                total_seen = total_seen + 1
                local make_slot = Another_warehouse_check_search_and_filter(warehouse_item, item_cls, search_text)
                if make_slot and warehouse_item.count > 0 then
                    local fav_rank = fav_index[item_cls.ClassID]
                    if show_fav_group and fav_rank then
                        table.insert(fav_items, {
                            item = warehouse_item,
                            rank = fav_rank,
                            tag = tag,
                            detail = detail
                        })
                    end
                    -- お気に入りのタブでは、お気に入り以外は 1 件も出さない。
                    -- 「その他」は「すべて」のタブにだけ出す(どのタグのタブにも当たらない)。
                    local is_visible = not fav_only and (current_tag == nil or current_tag == tag)
                    if is_visible then
                        table.insert(entries, {
                            item = warehouse_item,
                            cls = item_cls,
                            tag = tag,
                            detail = detail
                        })
                        group_counts[tag] = (group_counts[tag] or 0) + 1
                        local sset = Another_warehouse_slotset_name(tag, detail)
                        slotset_counts[sset] = (slotset_counts[sset] or 0) + 1
                    end
                end
            end
        end
    end
    -- 判断材料: 一覧が空に見えるとき、品物が分類で落ちたのか、そもそも 0 件なのかを分けるため。
    -- 一覧の作り直しは出し入れのたびに走るので、件数が変わったときだけ出す。
    local log_key = string.format("%d/%d/%d/%d", index, sorted_guid_list:Count(), total_seen, #entries)
    if awh:GetUserValue("AWH_LAST_LOG") ~= log_key then
        awh:SetUserValue("AWH_LAST_LOG", log_key)
        g.vlog("another_warehouse: 一覧 tab=%d tag=%s 倉庫=%d 件 分類済=%d 表示=%d お気に入り=%d", index,
            tostring(current_tag), sorted_guid_list:Count(), total_seen, #entries, #fav_items)
    end
    table.sort(entries, function(a, b)
        return Another_warehouse_INVENTORY_SORT_BY_NAME(a.item, b.item)
    end)
    -- **お気に入りの帯は他のどのグループより先に作る。** tree は Add した順に
    -- 上から並ぶので、後から足すと真ん中に埋もれる。
    local fav_slotset = nil
    if show_fav_group and #fav_items > 0 then
        table.sort(fav_items, function(a, b)
            return a.rank < b.rank
        end)
        -- **スロットセットは帯の直下へ入れること。** 同じ 3 段の作りを真似ると
        -- 「お気に入り (3)」が 2 段続けて出る(実機で確認)。
        local caption = g.lang == "Japanese" and "お気に入り" or "Favorites"
        local fav_group = tree:Add(string.format("%s (%d)", caption, #fav_items), "awh_favorite_group")
        fav_slotset = Another_warehouse_make_inven_slotset(tree, g.AWH_FAVORITE_SLOTSET)
        tree:Add(fav_group, fav_slotset, g.AWH_FAVORITE_SLOTSET)
    end
    -- 大見出しの並び = タブの並び(素の INV_QUICK_FILTERS と同じ)。「その他」は末尾。
    local group_order = {}
    for i = 2, #tab_keys do
        table.insert(group_order, tab_keys[i])
    end
    table.insert(group_order, g.AWH_OTHER_GROUP)
    -- 小見出しの並び: タグの中で素の INV_FILTER_DETAILS の順。
    local details_in_group = {}
    for _, e in ipairs(entries) do
        local list = details_in_group[e.tag]
        if not list then
            list = {}
            details_in_group[e.tag] = list
        end
        local key = e.detail or false
        if not list[key] then
            list[key] = true
            table.insert(list, e.detail or false)
        end
    end
    local created_groups = {}
    local created_slotsets = {}
    for _, tag in ipairs(group_order) do
        local count = group_counts[tag]
        if count and count > 0 then
            local title_with_count = string.format("%s (%d)", Another_warehouse_tag_label(tag), count)
            local tree_group = tree:Add(title_with_count, "awh_group_" .. tag)
            created_groups[tag] = tree_group
            local details = details_in_group[tag] or {}
            table.sort(details, function(a, b)
                local oa = a and Another_warehouse_detail_order(tag, a) or 0
                local ob = b and Another_warehouse_detail_order(tag, b) or 0
                if oa ~= ob then
                    return oa < ob
                end
                return tostring(a) < tostring(b)
            end)
            for _, detail in ipairs(details) do
                local real_detail = detail or nil
                local slotset_name = Another_warehouse_slotset_name(tag, real_detail)
                local margin_height = 5
                local margin_name = "margin_top_" .. slotset_name
                local margin = tree:CreateOrGetControl('richtext', margin_name, 0, 0, 400, margin_height)
                AUTO_CAST(margin)
                margin:EnableResizeByText(0)
                margin:SetText("")
                tree:Add(tree_group, margin, margin_name)
                local new_slot_set = Another_warehouse_make_inven_slotset(tree, slotset_name)
                if real_detail then
                    local title = string.format("{s18}%s (%d)", Another_warehouse_tag_label(real_detail),
                        slotset_counts[slotset_name] or 0)
                    local slotset_node = tree:Add(tree_group, title, slotset_name .. "_title")
                    tree:Add(slotset_node, new_slot_set, slotset_name)
                else
                    -- 小分類の無いタグ(Entry / Coin など)は、大見出しの直下へ入れる
                    -- (同じ名前の小見出しを 2 段続けて出さない。お気に入りの帯と同じ理由)。
                    tree:Add(tree_group, new_slot_set, slotset_name)
                end
                created_slotsets[slotset_name] = new_slot_set
            end
        end
    end
    if fav_slotset then
        AUTO_CAST(fav_slotset)
        for _, entry in ipairs(fav_items) do
            local inv_item = entry.item
            local item_cls = GetIES(inv_item:GetObject())
            local slot_count = fav_slotset:GetSlotCount()
            local count = fav_slotset:GetUserIValue("SLOT_ITEM_COUNT")
            while slot_count <= count do
                fav_slotset:ExpandRow()
                slot_count = fav_slotset:GetSlotCount()
            end
            local slot = fav_slotset:GetSlotByIndex(count)
            fav_slotset:SetUserValue("SLOT_ITEM_COUNT", count + 1)
            slot:ShowWindow(1)
            Another_warehouse_insert_item_to_tree(gb, tree, slot, inv_item, item_cls, g.AWH_FAVORITE_SLOTSET,
                entry.tag, entry.detail)
        end
        local row = math.ceil(fav_slotset:GetSlotCount() / fav_slotset:GetCol())
        fav_slotset:Resize(fav_slotset:GetWidth(), row * 54)
    end
    for _, entry in ipairs(entries) do
        local inv_item = entry.item
        local item_cls = entry.cls
        local slotset_name = Another_warehouse_slotset_name(entry.tag, entry.detail)
        local new_slot_set = created_slotsets[slotset_name]
        if new_slot_set then
            AUTO_CAST(new_slot_set)
            local slot_count = new_slot_set:GetSlotCount()
            local count = new_slot_set:GetUserIValue("SLOT_ITEM_COUNT")
            while slot_count <= count do
                new_slot_set:ExpandRow()
                slot_count = new_slot_set:GetSlotCount()
            end
            local slot = new_slot_set:GetSlotByIndex(count)
            count = count + 1
            new_slot_set:SetUserValue("SLOT_ITEM_COUNT", count)
            slot:ShowWindow(1)
            Another_warehouse_insert_item_to_tree(gb, tree, slot, inv_item, item_cls, slotset_name, entry.tag,
                entry.detail)
        end
    end
    for _, slotset in pairs(created_slotsets) do
        local row = math.ceil(slotset:GetSlotCount() / slotset:GetCol())
        local height = row * 54
        slotset:Resize(slotset:GetWidth(), height)
    end
    local bottom_margin = 10 -- 隙間の高
    for _, tag in ipairs(group_order) do
        local tree_group = created_groups[tag]
        if tree_group and tree:GetChildCount(tree_group) > 0 then
            local margin_name = 'margin_' .. tag
            local margin = tree:CreateOrGetControl('richtext', margin_name, 0, 0, 400, bottom_margin)
            AUTO_CAST(margin)
            margin:EnableResizeByText(0)
            margin:SetText("")
            tree:Add(tree_group, margin, margin_name)
        end
    end
    tree:OpenNodeAll()
    local max_count = Another_warehouse_get_maxcount()
    local item_count = Another_warehouse_item_count()
    local accountwarehouse = ui.GetFrame("accountwarehouse")
    local count_text = GET_CHILD_RECURSIVELY(accountwarehouse, "awh_count_text")
    AUTO_CAST(count_text)
    count_text:SetText("{@st42}" .. item_count .. "/" .. max_count .. "{/}")
    count_text:SetFontName("white_16_ol")
    awh:RunUpdateScript("Another_warehouse_set_scroll_pos")
end

function Another_warehouse_INVENTORY_SORT_BY_NAME(a, b)
    local item_cls_a = GetIES(a:GetObject())
    local item_cls_b = GetIES(b:GetObject())
    local item_name_a = dic.getTranslatedStr(item_cls_a.Name)
    local item_name_b = dic.getTranslatedStr(item_cls_b.Name)
    return item_name_a < item_name_b
end

function Another_warehouse_set_scroll_pos(awh)
    awh:StopUpdateScript("Another_warehouse_set_scroll_pos")
    local saved_pos = awh:GetUserIValue("SCROLL_POS")
    local gb = GET_CHILD(awh, "gb")
    AUTO_CAST(gb)
    gb:SetScrollPos(saved_pos)
    gb:InvalidateScrollBar()
    return 0
end

function Another_warehouse_make_inven_slotset(tree, name)
    local slotset = tree:CreateOrGetControl('slotset', name, 0, 0, 0, 0)
    AUTO_CAST(slotset)
    slotset:EnablePop(0)
    slotset:EnableDrag(0)
    slotset:EnableDrop(0)
    slotset:SetMaxSelectionCount(999)
    slotset:SetSlotSize(54, 54)
    slotset:SetColRow(10, 1)
    slotset:SetSpc(0, 0)
    slotset:SetSkinName('invenslot')
    slotset:EnableSelection(0)
    slotset:CreateSlots()
    return slotset
end

-- tag / detail は Another_warehouse_classify の戻り値。
-- 表示切替(display_change)の判定は、以前は inven_baseid の ClassName / TreeGroup で見ていた。
-- inven_baseid の ClassName は品物の MarketCategory と同じ名前(Gem_GemSkill / OPTMisc_GoddessIcor /
-- Misc_Special など)だったので、**今は MarketCategory を直接見る**。TreeGroup の Recipe はタグの
-- Craft / Recipe、Card はタグの Card(成長材料の Card_CardAddExp はタグが Growth なので外れる)。
function Another_warehouse_insert_item_to_tree(gb, tree, slot, inv_item, item_cls, slotset_name, tag, detail)
    local slot_set = GET_CHILD_RECURSIVELY(gb, slotset_name)
    UPDATE_INVENTORY_SLOT(slot, inv_item, item_cls)
    slot:SetSkinName('invenslot2')
    local item_cls = GetIES(inv_item:GetObject())
    local iconImg = GET_ITEM_ICON_IMAGE(item_cls)
    if geItemTable.IsStack(item_cls.ClassID) == 1 and Another_warehouse_is_stack_new_item(item_cls.ClassID) then
        slot:SetHeaderImage('new_inventory_icon')
    elseif geItemTable.IsStack(item_cls.ClassID) == 0 and
        Another_warehouse_is_stack_new_item(item_cls.ClassID .. "_" .. inv_item:GetIESID()) then
        slot:SetHeaderImage('new_inventory_icon')
    else
        slot:SetHeaderImage('None')
    end
    SET_SLOT_IMG(slot, iconImg)
    SET_SLOT_COUNT(slot, inv_item.count)
    SET_SLOT_STYLESET(slot, item_cls)
    SET_SLOT_IESID(slot, inv_item:GetIESID())
    SET_SLOT_ITEM_TEXT_USE_INVCOUNT(slot, inv_item, item_cls, nil)
    slot:SetMaxSelectCount(inv_item.count);
    local icon = slot:GetIcon()
    icon:SetTooltipArg("accountwarehouse", inv_item.type, inv_item:GetIESID())
    SET_ITEM_TOOLTIP_TYPE(icon, item_cls.ClassID, item_cls, "accountwarehouse")
    SET_SLOT_ICOR_CATEGORY(slot, item_cls)
    if inv_item.hasLifeTime == true or TryGetProp(item_cls, 'ExpireDateTime', 'None') ~= 'None' then
        ICON_SET_ITEM_REMAIN_LIFETIME(icon, IT_ACCOUNT_WAREHOUSE)
        slot:SetFrontImage('clock_inven')
    else
        CLEAR_ICON_REMAIN_LIFETIME(slot, icon)
    end
    if string.find(item_cls.ClassName, "GoddessIcor") and string.find(item_cls.ClassName, "high") then
        local item_obj = GetIES(inv_item:GetObject())
        SET_SLOT_STAR_TEXT(slot, item_obj)
    end
    slot:SetEventScript(ui.LBUTTONUP, "Another_warehouse_on_lbutton") -- inv_item:GetIESID()
    slot:SetEventScriptArgString(ui.LBUTTONUP, inv_item:GetIESID())
    slot:SetEventScript(ui.RBUTTONUP, "Another_warehouse_on_rbutton")
    slot:SetEventScriptArgString(ui.RBUTTONUP, inv_item:GetIESID())
    local category = TryGetProp(item_cls, "MarketCategory", "None")
    if g.awh_settings.etc.display_change == 1 then
        if category == "Misc_Special" then
            -- **段は g.ICOR_TOP_EP(core/00_header.lua)で見ること。** "EP17" 決め打ちだったので、
            -- Lv560(EP18)のイコルのかけらが「格下」の枠で出ていた。
            -- **かけら(piece_*)は UseLv が 1 なので、EP 名でしか段を判別できない**
            if string.find(item_cls.ClassName, "GoddessIcor") and
                not string.find(item_cls.ClassName, g.ICOR_TOP_EP) then
                slot:SetSkinName("invenslot_rare")
            end
        end
        if tag == "Craft" and detail == "Recipe" then
            local recipe_cls = GetClass('Recipe', item_cls.ClassName);
            if recipe_cls ~= nil then
                local taget_item = GetClass("Item", recipe_cls.TargetItem);
                if taget_item then
                    local image = GET_ITEM_ICON_IMAGE(taget_item)
                    local recipe_pic = slot:CreateOrGetControl('picture', 'recipe_pic' .. inv_item:GetIESID(), 0, 0, 25,
                        25)
                    AUTO_CAST(recipe_pic)
                    recipe_pic:SetEnableStretch(1)
                    recipe_pic:SetGravity(ui.LEFT, ui.TOP)
                    recipe_pic:SetImage(image)
                    recipe_pic:SetTooltipArg("accountwarehouse", inv_item.type, inv_item:GetIESID())
                    SET_ITEM_TOOLTIP_TYPE(recipe_pic, taget_item.ClassID, taget_item, "accountwarehouse")
                end
            end
        end
        if tag == "Card" and not string.find(category, "Summon") then
            local image = TryGetProp(item_cls, "TooltipImage", "None")
            if image ~= "None" then
                icon:Set(image, 'Item', inv_item.type, inv_item.invIndex, inv_item:GetIESID(), inv_item.count)
            end
        end
        if category == "Gem_GemSkill" then
            for i = 1, 4 do
                if TryGetProp(item_cls, 'RandomOption_' .. i, 'None') ~= 'None' and
                    TryGetProp(item_cls, 'RandomOptionValue_' .. i, 0) > 0 then
                    local star_pic =
                        slot:CreateOrGetControl('richtext', 'star_pic' .. inv_item:GetIESID(), 0, 0, 18, 18)
                    star_pic:SetText("{img star_mark 18 18}")
                    star_pic:SetGravity(ui.RIGHT, ui.TOP)
                end
            end
            local skill_cls = GetClass("Skill", TryGetProp(item_cls, 'SkillName', 'None'))
            if skill_cls then
                local image = "icon_" .. GET_ITEM_ICON_IMAGE(skill_cls)
                icon:Set(image, 'Item', inv_item.type, inv_item.invIndex, inv_item:GetIESID(), inv_item.count)
                local skill_pic = slot:CreateOrGetControl('picture', 'skill_pic' .. inv_item:GetIESID(), 0, 0, 25, 25)
                AUTO_CAST(skill_pic)
                local image = GET_ITEM_ICON_IMAGE(item_cls)
                skill_pic:SetEnableStretch(1)
                skill_pic:SetGravity(ui.LEFT, ui.TOP)
                skill_pic:SetImage(image)
                SET_ITEM_TOOLTIP_TYPE(skill_pic, item_cls.ClassID, item_cls, "accountwarehouse")
            end
        elseif category == "Gem_High_Color" then
            local cls_name = item_cls.ClassName
            -- 最上位の段のエーテルジェムも女神等級(これ以上の枠は無いので 540 と同じ)。
            -- **ここも数字を決め打ちしないこと**(docs/LEVEL_CAP_UPDATE.md の罠)
            if string.find(cls_name, tostring(g.ICOR_TOP_LV)) or string.find(cls_name, "540") then
                slot:SetSkinName("invenslot_pic_goddess")
            elseif string.find(cls_name, "520") then
                slot:SetSkinName("invenslot_legend")
            elseif string.find(cls_name, "500") then
                slot:SetSkinName("invenslot_unique")
            elseif string.find(cls_name, "480") then
                slot:SetSkinName("invenslot_rare")
            else
                slot:SetSkinName("invenslot_nomal")
            end
        end
        if string.find(category, "OPTMisc_GoddessIcor") then
            local cls_name = item_cls.ClassName
            -- 最上位の段(g.ICOR_TOP_EP)を足す。**古い段を外さないこと**
            -- (外すと今まで格下扱いでなかったものが急に格下の枠になる)
            local is_special = string.find(cls_name, g.ICOR_TOP_EP) or string.find(cls_name, "EP17") or
                                   string.find(cls_name, "Weapon2") or string.find(cls_name, "Armor2")
            if not is_special then
                slot:SetSkinName("invenslot_rare")
            end
        elseif string.find(category, "Armor") then
            local cls_name = item_cls.ClassName
            local is_special = string.find(cls_name, g.ICOR_TOP_EP) or string.find(cls_name, "EP17") or
                                   (string.find(cls_name, "EP16") and string.find(cls_name, "high")) or
                                   (string.find(cls_name, "EP13") and string.find(cls_name, "high2"))
            if not is_special and (string.find(cls_name, "belt") or string.find(cls_name, "shoulder")) then
                slot:SetSkinName("invenslot_rare")
            end
        end
    end
end

function Another_warehouse_is_stack_new_item(class_id)
    for k, v in pairs(g.awh_new_stack_add_item) do
        if v == class_id then
            return true
        end
    end
    return false
end

function Another_warehouse_check_search_and_filter(inv_item, item_cls, search_text)
    if search_text == "" then
        return true
    end
    local temp_cap = string.lower(search_text)
    local item_name = string.lower(dictionary.ReplaceDicIDInCompStr(item_cls.Name))
    if string.find(item_name, temp_cap) then
        return true
    end
    local prefix_class_name = TryGetProp(item_cls, "LegendPrefix")
    if prefix_class_name and prefix_class_name ~= "None" then
        local prefix_cls = GetClass('LegendSetItem', prefix_class_name)
        if prefix_cls then
            local prefix_name = string.lower(dictionary.ReplaceDicIDInCompStr(prefix_cls.Name))
            if string.find(prefix_name .. " " .. item_name, temp_cap) then
                return true
            end
        end
    end
    if TryGetProp(item_cls, 'GroupName', 'None') == 'Earring' then
        local max_option_count = shared_item_earring.get_max_special_option_count(TryGetProp(item_cls, 'UseLv', 1))
        for i = 1, max_option_count do
            local option_name = 'EarringSpecialOption_' .. i
            local job_id = TryGetProp(item_cls, option_name, 'None')
            if job_id ~= 'None' then
                local job_cls = GetClass('Job', job_id)
                if job_cls and string.find(string.lower(dictionary.ReplaceDicIDInCompStr(job_cls.Name)), temp_cap) then
                    return true
                end
            end
        end
    end
    if TryGetProp(item_cls, 'GroupName', 'None') == 'Icor' then
        local item = GetIES(inv_item:GetObject())
        for i = 1, 5 do
            local option = TryGetProp(item, 'RandomOption_' .. i, 'None')
            if option and option ~= "None" and
                string.find(string.lower(dictionary.ReplaceDicIDInCompStr(ClMsg(option))), temp_cap) then
                return true
            end
        end
    end
    return false
end

function Another_warehouse_get_maxcount()
    local acc_obj = GetMyAccountObj()
    local token_bonus = 0
    local my_handle = session.GetMyHandle()
    local buff = info.GetBuff(my_handle, 70002)
    if buff then
        token_bonus = ADDITIONAL_SLOT_COUNT_BY_TOKEN + 280
    end
    local max_cnt = acc_obj.BasicAccountWarehouseSlotCount + acc_obj.MaxAccountWarehouseCount +
                        acc_obj.AccountWareHouseExtend + acc_obj.AccountWareHouseExtendByItem + token_bonus
    return max_cnt
end
-- 900011
function Another_warehouse_item_count()
    local item_list = session.GetEtcItemList(IT_ACCOUNT_WAREHOUSE)
    local guid_list = item_list:GetSortedGuidList()
    local cnt = item_list:Count()
    local return_cnt = 0
    for i = 0, cnt - 1 do
        local guid = guid_list:Get(i);
        local inv_item = item_list:GetItemByGuid(guid)
        if inv_item then
            local item_obj = GetIES(inv_item:GetObject())
            if item_obj.ClassID ~= 900011 then -- 900011 Vis シルバー
                return_cnt = return_cnt + 1
            end
        end
    end
    return return_cnt
end

-- 倉庫へ入れる先は g.warehouse_goal_index(core/00_header.lua)で決める。
-- 以前はタブの件数 + 1 番目を goal にしていたが、2026-11-10 の JP パッチで倉庫がスロット位置を持つようになり、
-- 途中に空きがあるとアイテムのあるスロットを指してサーバーに断られるようになった。
-- 倉庫の空きはここでは見ない(g.warehouse_goal_index が実際のスロットで判定し、無ければ打ち切る)。
-- 以前は倉庫の件数と枠の数を比べていたが、トークンが切れて追加タブにアイテムが残っていると
-- 件数が枠を超え、0 番タブに空きがあっても「満杯」と判定していた。
function Another_warehouse_check_valid(inv_item)
    if true == inv_item.isLockState then
        ui.SysMsg(ClMsg("MaterialItemIsLock"))
        return false
    end
    local obj = GetIES(inv_item:GetObject())
    local item_cls = GetClassByType("Item", obj.ClassID)
    if item_cls.ItemType == 'Quest' then
        ui.MsgBox(ScpArgMsg("IT_ISNT_REINFORCEABLE_ITEM"))
        return false
    end
    local enable_team_trade = TryGetProp(item_cls, "TeamTrade")
    if enable_team_trade and enable_team_trade == "NO" then
        ui.SysMsg(ClMsg("ItemIsNotTradable"))
        return false
    end
    if TryGetProp(obj, 'CharacterBelonging', 0) == 1 then
        ui.SysMsg(ClMsg("ItemIsNotTradable"))
        return false
    end
    return true
end

function Another_warehouse_search(frame, ctrl, str, num)
    local awh = ui.GetFrame(addon_name_lower .. "awh")
    local gb = GET_CHILD(awh, "gb")
    AUTO_CAST(gb)
    -- **ctrl:GetText() で読まないこと。** ここへは検索欄の Enter だけでなく虫眼鏡ボタンの
    -- クリックからも来る(どちらも同じ関数を割り当てている)ので、ctrl がボタンのときは
    -- ボタンの文字列(画像だけなので空)を検索語にしてしまい、押すたびに検索が解除される。
    local accountwarehouse = ui.GetFrame("accountwarehouse")
    local search_edit = GET_CHILD_RECURSIVELY(accountwarehouse, "awh_search_edit")
    if not search_edit then
        return
    end
    AUTO_CAST(search_edit)
    local search_text = search_edit:GetText()
    local tab = GET_CHILD(awh, "tab_All")
    Another_warehouse_tab_change(awh, tab, search_text, 1)
end

function Another_warehouse_inv_lbtn(frame, inv_item, dumm)
    if not Another_warehouse_check_valid(inv_item) then
        return
    end
    local iesid = inv_item:GetIESID()
    if keyboard.IsKeyPressed("LSHIFT") == 1 then
        local count = math.min(10, inv_item.count)
        Another_warehouse_putitem(inv_item, iesid, count)
    else
        Another_warehouse_putitem(inv_item, iesid, 1)
    end
end

function Another_warehouse_inv_rbtn(item_obj, slot)
    if g.settings.cc_helper.use == 1 then
        local cch_setting = ui.GetFrame(addon_name_lower .. "cch_setting")
        if cch_setting and cch_setting:IsVisible() == 1 then
            INVENTORY_SET_CUSTOM_RBTNDOWN("Cc_helper_inv_rbtn")
            return
        end
    end
    local icon = slot:GetIcon()
    local icon_info = icon:GetInfo()
    local iesid = icon_info:GetIESID()
    local inv_item = GET_PC_ITEM_BY_GUID(iesid)
    if not inv_item then
        return
    end
    -- お気に入りの編集窓が開いている間は「お気に入りに足す」。**倉庫へ入れない。**
    -- ここを通さないと、足すつもりの右クリックで倉庫へ預けてしまう。
    if Another_warehouse_favorite_open() then
        Another_warehouse_favorite_add_from_click(GetIES(inv_item:GetObject()).ClassID)
        return
    end
    -- ui.AlarmMsg(TryGetProp(GetIES(inv_item:GetObject()), 'BelongingCount', 0))
    if not Another_warehouse_check_valid(inv_item) then
        return
    end
    if keyboard.IsKeyPressed("LSHIFT") == 1 then
        local accountwarehouse = ui.GetFrame("accountwarehouse")
        local obj = GetIES(inv_item:GetObject())
        local max_cnt = inv_item.count
        local belonging_count = TryGetProp(obj, 'BelongingCount', 0)
        if belonging_count > 0 then
            max_cnt = inv_item.count - obj.BelongingCount
            if max_cnt <= 0 then
                max_cnt = 0
            end
        end
        if inv_item.count > 1 or geItemTable.IsStack(obj.ClassID) == 1 then
            -- 素の EXEC_PUT_ITEM_TO_ACCOUNT_WAREHOUSE は、11/10 の JP パッチから PUT_DROP_INDEX を
            -- 「ドロップしたスロット」として読む(-1 = スロットを選ばない格納)。素は倉庫へのドロップと右クリックの
            -- ときにしかこれを書かないので、こちらで -1 にしておかないと 0 番や前回ドロップしたスロットを指す。
            accountwarehouse:SetUserValue("PUT_DROP_INDEX", -1)
            INPUT_NUMBER_BOX(accountwarehouse, ScpArgMsg("InputCount"), "EXEC_PUT_ITEM_TO_ACCOUNT_WAREHOUSE", max_cnt,
                1, max_cnt, nil, iesid)
        else
            Another_warehouse_putitem(inv_item, iesid, inv_item.count)
        end
    else
        Another_warehouse_putitem(inv_item, iesid, inv_item.count)
    end
end

function Another_warehouse_on_lbutton(parent, slot, iesid, num)
    local accountwarehouse = ui.GetFrame("accountwarehouse")
    local inv_item = session.GetEtcItemByGuid(IT_ACCOUNT_WAREHOUSE, iesid)
    local obj = GetIES(inv_item:GetObject())
    if keyboard.IsKeyPressed("LSHIFT") == 1 then
        local count = math.min(10, inv_item.count)
        Another_warehouse_takeitem(accountwarehouse, iesid, count)
    else
        Another_warehouse_takeitem(accountwarehouse, iesid, 1)
    end
end

function Another_warehouse_on_rbutton(frame, slot, iesid, argnum)
    if g.settings.cc_helper.use == 1 then
        local cch_setting = ui.GetFrame(addon_name_lower .. "cch_setting")
        if cch_setting and cch_setting:IsVisible() == 1 then
            -- こちらも同じ理由で型を見る(上の Another_warehouse_remove_recurse_guid 参照)
            local slot = ui.GetFocusObject()
            if not slot or slot:GetClassName() ~= "slot" then
                return
            end
            AUTO_CAST(slot)
            local icon = slot:GetIcon()
            if icon then
                local icon_info = icon:GetInfo()
                if not icon_info then
                    return
                end
                local iesid = icon_info:GetIESID()
                local awh_item = session.GetEtcItemByGuid(IT_ACCOUNT_WAREHOUSE, iesid)
                if not awh_item then
                    return
                end
                local item_obj = GetIES(awh_item:GetObject())
                Cc_helper_inv_rbtn(item_obj, slot, iesid, awh_item)
            end
            return
        end
    end
    -- **お気に入りの編集窓を先に見る。** 開いている間は右クリックが
    -- 「お気に入りに足す」になる。TAKE SET の設定窓(awh_setting)より前に置くのは、
    -- 両方開いているときにどちらが効くのかを決めておかないと、押すたびに
    -- 結果が変わるように見えるため。
    if Another_warehouse_favorite_open() then
        local inv_item = session.GetEtcItemByGuid(IT_ACCOUNT_WAREHOUSE, iesid)
        if inv_item then
            Another_warehouse_favorite_add_from_click(GetIES(inv_item:GetObject()).ClassID)
        end
        return
    end
    local awh_setting = ui.GetFrame(addon_name_lower .. "awh_setting")
    if awh_setting and awh_setting:IsVisible() == 1 then
        AUTO_CAST(awh_setting)
        local inv_item = session.GetEtcItemByGuid(IT_ACCOUNT_WAREHOUSE, iesid)
        if not inv_item then
            return
        end
        local obj = GetIES(inv_item:GetObject())
        local cls_id = obj.ClassID
        local item_cls = GetClassByType("Item", cls_id)
        if inv_item.isLockState then
            ui.SysMsg(ClMsg("MaterialItemIsLock"))
            return
        end
        if item_cls.ItemType == 'Quest' then
            ui.MsgBox(ScpArgMsg("IT_ISNT_REINFORCEABLE_ITEM"));
            return
        end
        local enable_team_trade = TryGetProp(item_cls, "TeamTrade")
        if enable_team_trade and enable_team_trade == "NO" then
            ui.SysMsg(ClMsg("ItemIsNotTradable"))
            return
        end
        local belonging_count = TryGetProp(obj, 'BelongingCount', 0)
        if belonging_count > 0 and belonging_count >= inv_item.count then
            ui.SysMsg(ClMsg("ItemIsNotTradable"))
            return
        end
        if TryGetProp(obj, 'CharacterBelonging', 0) == 1 then
            ui.SysMsg(ClMsg("ItemIsNotTradable"))
            return
        end
        local items = {}
        local slotset_name = ""
        if keyboard.IsKeyPressed("LSHIFT") == 1 then
            items = g.awh_settings.chars[g.cid].items
            slotset_name = "char_slotset"
        else
            items = g.awh_settings.items
            slotset_name = "team_slotset"
        end
        for key, value in pairs(items) do
            if value.clsid == cls_id then
                ui.SysMsg(g.lang == "Japanese" and "既に登録済です" or "Already registered")
                return
            end
        end
        local awh_setting = ui.GetFrame(addon_name_lower .. "awh_setting")
        local target_slotset = GET_CHILD_RECURSIVELY(awh_setting, slotset_name)
        local slotcount = target_slotset:GetSlotCount()
        local index = 1
        for i = 1, slotcount do
            local awslot = GET_CHILD_RECURSIVELY(target_slotset, "slot" .. i)
            local slot_icon = awslot:GetIcon()
            if slot_icon == nil then
                index = i
                break
            end
        end
        local ctrl = GET_CHILD_RECURSIVELY(target_slotset, "slot" .. index)
        if tonumber(item_cls.MaxStack) > 1 then
            awh_setting:SetUserValue("SLOT_NAME", ctrl:GetParent():GetName())
            local msg = g.lang == "Japanese" and "インベントリに残す数を入力" or
                            "Enter the number to be left in the inventory"
            INPUT_NUMBER_BOX(awh_setting, msg, "Another_warehouse_setting_item_count", 0, 0,
                tonumber(item_cls.MaxStack), cls_id, tostring(index), nil)
        else
            items[tostring(index)] = {
                clsid = cls_id,
                count = 0
            }
            SET_SLOT_ITEM_CLS(ctrl, item_cls)
            Another_warehouse_save_settings()
        end
        return
    end
    local awh_set_items = ui.GetFrame(addon_name_lower .. "awh_set_items")
    if awh_set_items and awh_set_items:IsVisible() == 1 then
        AUTO_CAST(awh_set_items)
        local name_edit = GET_CHILD(awh_set_items, "name_edit")
        local name_text = string.gsub(name_edit:GetText(), "{ol}", "")
        local index = 0
        for i, data in ipairs(g.awh_settings.take_list) do
            local name = data.name
            if name == name_text then
                index = i
            end
        end
        local set_slotset = GET_CHILD_RECURSIVELY(awh_set_items, 'set_slotset')
        AUTO_CAST(set_slotset)
        local slotcount = set_slotset:GetSlotCount()
        for i = 1, slotcount do
            local slot = GET_CHILD(set_slotset, "slot" .. i)
            AUTO_CAST(slot)
            local slot_index = string.gsub(slot:GetName(), "slot", "")
            local icon = slot:GetIcon()
            if not icon then
                local inv_item = session.GetEtcItemByGuid(IT_ACCOUNT_WAREHOUSE, iesid)
                local obj = GetIES(inv_item:GetObject())
                g.awh_settings.take_list[index].items[slot_index] = obj.ClassID
                break
            end
        end
        Another_warehouse_save_settings()
        Another_warehouse_set_items_setting(index, name_text)
        return
    end
    local accountwarehouse = ui.GetFrame("accountwarehouse")
    local inv_item = session.GetEtcItemByGuid(IT_ACCOUNT_WAREHOUSE, iesid)
    local obj = GetIES(inv_item:GetObject())
    local count = inv_item.count
    if keyboard.IsKeyPressed("LSHIFT") == 1 then
        local belonging_count = TryGetProp(obj, 'BelongingCount', 0)
        local max_cnt = inv_item.count
        if belonging_count > 0 then
            max_cnt = count - obj.BelongingCount
            if max_cnt <= 0 then
                max_cnt = 0
            end
        end
        if count > 1 or geItemTable.IsStack(obj.ClassID) == 1 then
            INPUT_NUMBER_BOX(accountwarehouse, ScpArgMsg("InputCount"), "Another_warehouse_take_item_from_warehouse",
                max_cnt, 1, max_cnt, nil, iesid)
        else
            Another_warehouse_takeitem(accountwarehouse, iesid, 1)
        end
    else
        if count > 1 or geItemTable.IsStack(obj.ClassID) == 1 then
            if g.awh_settings.etc.leave_item == 1 then
                count = count - 1
            end
            Another_warehouse_takeitem(accountwarehouse, iesid, count)
        else
            Another_warehouse_takeitem(accountwarehouse, iesid, 1)
        end
    end
end

function Another_warehouse_take_item_from_warehouse(accountwarehouse, count, input_frame)
    input_frame:ShowWindow(0)
    local iesid = input_frame:GetUserValue("ArgString")
    session.ResetItemList()
    session.AddItemID(iesid, count)
    local handle = accountwarehouse:GetUserIValue("HANDLE")
    item.TakeItemFromWarehouse_List(IT_ACCOUNT_WAREHOUSE, session.GetItemIDList(), handle)
end

function Another_warehouse_putitem(inv_item, iesid, count)
    local item_obj = GetIES(inv_item:GetObject())
    if Another_warehouse_check_valid(inv_item) then
        local goal_index = g.warehouse_goal_index(item_obj)
        if goal_index == nil then
            return 1
        end
        local accountwarehouse = ui.GetFrame("accountwarehouse")
        local handle = accountwarehouse:GetUserIValue("HANDLE")
        item.PutItemToWarehouse(IT_ACCOUNT_WAREHOUSE, iesid, tostring(count), handle, goal_index)
        local awh = ui.GetFrame(addon_name_lower .. "awh")
        AUTO_CAST(awh)
        awh:SetUserValue("TOOLTIP_COUNT", 0)
        Another_warehouse_item_put_to(awh, iesid, count, item_obj.ClassID)
        if geItemTable.IsStack(item_obj.ClassID) == 1 then
            table.insert(g.awh_new_stack_add_item, item_obj.ClassID)
        elseif geItemTable.IsStack(item_obj.ClassID) == 0 then
            table.insert(g.awh_new_stack_add_item, item_obj.ClassID .. "_" .. iesid)
        end
        local gbox_warehouse = GET_CHILD_RECURSIVELY(accountwarehouse, "gbox_warehouse")
        if gbox_warehouse then
            gbox_warehouse:UpdateData()
            accountwarehouse:Invalidate()
        end
    end
end

function Another_warehouse_takeitem(accountwarehouse, iesid, count)
    session.ResetItemList()
    session.AddItemID(iesid, count)
    local handle = accountwarehouse:GetUserIValue("HANDLE")
    item.TakeItemFromWarehouse_List(IT_ACCOUNT_WAREHOUSE, session.GetItemIDList(), handle)
end

function Another_warehouse_auto_func_start(awh)
    local auto_money = g.awh_settings.chars[g.cid].money_check
    local my_handle = session.GetMyHandle()
    local buff = info.GetBuff(my_handle, 70002)
    if not buff then
        if auto_money == 1 then
            Another_warehouse_silver(awh)
        end
        ui.SysMsg(g.lang == "Japanese" and "[AWH]トークンがないため自動処理を停止します" or
                      "[AWH]Auto function stopped due to no token")
        return
    end
    local auto_item = g.awh_settings.chars[g.cid].item_check
    if auto_item == 0 and auto_money == 0 then
        return
    end
    g.another_warehouse_func = true
    if auto_item == 1 then
        Another_warehouse_auto_item_start(awh)
        return
    end
    if auto_money == 1 then
        Another_warehouse_silver(awh)
        return
    end
    Another_warehouse_end(awh)
end

function Another_warehouse_retry(frame)
    Another_warehouse_auto_item_start(frame, true)
    return 0
end

function Another_warehouse_auto_item_start(awh, is_retry)
    local status, err = pcall(Another_warehouse_auto_item_start_logic, awh, is_retry)
    if not status then
        local msg = "{#FF0000}[AWH Error] " .. tostring(err)
        ui.SysMsg(msg)
    end
end

function Another_warehouse_auto_item_start_logic(awh, is_retry)
    if not is_retry then
        g.awh_retry_count = 0
    end
    local accountwarehouse = ui.GetFrame('accountwarehouse')
    local item_list = session.GetEtcItemList(IT_ACCOUNT_WAREHOUSE)
    local sorted_guid_list = item_list:GetSortedGuidList()
    local sorted_cnt = sorted_guid_list:Count()

    if sorted_cnt == 0 then
        if accountwarehouse:IsVisible() == 1 then
            if g.awh_retry_count < 5 then
                g.awh_retry_count = g.awh_retry_count + 1
                accountwarehouse:StopUpdateScript("Another_warehouse_retry")
                accountwarehouse:RunUpdateScript("Another_warehouse_retry", 0.1)
                return
            else
                local msg = g.lang == "Japanese" and
                                "倉庫情報の取得に失敗しました{nl}アイテム自動取得をスキップします" or
                                "Failed to retrieve warehouse info{nl}Auto-take skipped"
                ui.SysMsg(msg)
            end
        end
    end
    g.awh_take_items = {}
    g.awh_put_items = {}
    g.awh_put_tries = {}
    local function get_target_count(cls_id)
        local target_count = 0
        local is_target = false
        if g.awh_settings.chars[g.cid] and g.awh_settings.chars[g.cid].items then
            for _, item in pairs(g.awh_settings.chars[g.cid].items) do
                if item.clsid == cls_id then
                    target_count = item.count
                    is_target = true
                    break
                end
            end
        end
        if not is_target and g.awh_settings.items then
            for _, item in pairs(g.awh_settings.items) do
                if item.clsid == cls_id then
                    target_count = item.count
                    is_target = true
                    break
                end
            end
        end
        return target_count, is_target
    end
    local current_inv_counts = {}
    local inv_item_list = session.GetInvItemList()
    local inv_guid_list = inv_item_list:GetGuidList()
    local inv_cnt = inv_guid_list:Count()
    for i = 0, inv_cnt - 1 do
        local guid = inv_guid_list:Get(i)
        local inv_item = inv_item_list:GetItemByGuid(guid)
        if inv_item then
            local inv_obj = GetIES(inv_item:GetObject())
            local cls_id = inv_obj.ClassID
            if cls_id ~= 900011 then
                current_inv_counts[cls_id] = (current_inv_counts[cls_id] or 0) + inv_item.count
            end
        end
    end
    for i = 0, sorted_cnt - 1 do
        local guid = sorted_guid_list:Get(i)
        local wh_item = item_list:GetItemByGuid(guid)
        local cls_id = wh_item.type
        if cls_id ~= 900011 then
            local target_count, is_target = get_target_count(cls_id)
            if is_target then
                local wh_available = g.awh_settings.etc.leave_item == 1 and wh_item.count - 1 or wh_item.count
                if wh_available > 0 then
                    local current_count = current_inv_counts[cls_id] or 0
                    local need_count = target_count - current_count
                    if need_count > 0 then
                        local take_amount = math.min(wh_available, need_count)
                        g.awh_take_items[guid] = {
                            iesid = guid,
                            count = take_amount,
                            clsid = cls_id
                        }
                        current_inv_counts[cls_id] = current_count + take_amount
                    end
                end
            end
        end
    end
    current_inv_counts = {}
    for i = 0, inv_cnt - 1 do
        local guid = inv_guid_list:Get(i)
        local inv_item = inv_item_list:GetItemByGuid(guid)
        if inv_item then
            local inv_obj = GetIES(inv_item:GetObject())
            local cls_id = inv_obj.ClassID
            if cls_id ~= 900011 then
                current_inv_counts[cls_id] = (current_inv_counts[cls_id] or 0) + inv_item.count
            end
        end
    end
    for i = 0, inv_cnt - 1 do
        local guid = inv_guid_list:Get(i)
        local inv_item = inv_item_list:GetItemByGuid(guid)
        if inv_item then
            local inv_obj = GetIES(inv_item:GetObject())
            local cls_id = inv_obj.ClassID
            if cls_id ~= 900011 then
                local target_count, is_target = get_target_count(cls_id)
                if is_target then
                    local current_total = current_inv_counts[cls_id] or 0
                    local surplus = current_total - target_count -- 過剰分
                    if surplus > 0 then
                        local put_amount = math.min(inv_item.count, surplus)
                        g.awh_put_items[guid] = {
                            iesid = guid,
                            count = put_amount,
                            clsid = cls_id,
                            invcount = inv_item.count,
                            initial_count = inv_item.count
                        }
                        current_inv_counts[cls_id] = current_total - put_amount
                    end
                end
            end
        end
    end
    local take_clsids = {}
    for _, data in pairs(g.awh_take_items) do
        take_clsids[data.clsid] = true
    end
    for guid, data in pairs(g.awh_put_items) do
        if take_clsids[data.clsid] then
            g.awh_put_items[guid] = nil
        end
    end
    Another_warehouse_item_take(awh)
end

function Another_warehouse_item_take(awh)
    if awh:GetUserIValue("IS_TAKING") == 0 then
        local item_list = session.GetEtcItemList(IT_ACCOUNT_WAREHOUSE)
        session.ResetItemList()
        local take_count_total = 0
        for guid, items in pairs(g.awh_take_items) do
            local wh_item = item_list:GetItemByGuid(guid)
            if wh_item then
                local count = math.min(items.count, wh_item.count)
                if count > 0 then
                    session.AddItemID(guid, count)
                    take_count_total = take_count_total + 1
                end
            end
        end
        if take_count_total == 0 then
            awh:RunUpdateScript("Another_warehouse_item_put", 0.1)
            return 0
        end
        local accountwarehouse = ui.GetFrame('accountwarehouse')
        local handle = accountwarehouse:GetUserIValue('HANDLE')
        item.TakeItemFromWarehouse_List(IT_ACCOUNT_WAREHOUSE, session.GetItemIDList(), handle)
        awh:SetUserValue("IS_TAKING", 1)
        awh:SetUserValue("TAKE_START_TIME", imcTime.GetAppTimeMS())
        awh:StopUpdateScript("Another_warehouse_item_take")
        awh:RunUpdateScript("Another_warehouse_item_take", 0.1)
        return 1
    end
    local all_arrived = true
    for guid, items in pairs(g.awh_take_items) do
        local inv_item = session.GetInvItemByGuid(guid)
        if not inv_item then
            all_arrived = false
            break
        end
    end
    local start_time = awh:GetUserIValue("TAKE_START_TIME")
    local now = imcTime.GetAppTimeMS()
    if all_arrived or (now - start_time > 1000) then
        awh:SetUserValue("IS_TAKING", 0)
        awh:SetUserValue("TOOLTIP_COUNT", 0)
        awh:RunUpdateScript("Another_warehouse_item_put", 0.1)
        return 0
    end
    return 1
end

-- 諦めた後に手元から消えたアイテム(通信が重かっただけで、実は入っていた)の格納ログを出し直す。
-- 普通に入ったものは Another_warehouse_item_put の側でログを出し、logged を立てている。
function Another_warehouse_put_confirm(awh)
    g.warehouse_put_confirm(g.awh_put_tries, function(iesid, t)
        local d = t.info
        if t.given_up and d then
            Another_warehouse_item_put_to(awh, d.iesid, d.real_put_count or d.count, d.clsid)
        end
    end)
end

-- 一括格納の後始末。シルバーの格納(money_check)はスロットを使わないので、倉庫が満杯で打ち切ったときも行う。
function Another_warehouse_put_finish(awh)
    Another_warehouse_put_confirm(awh)
    awh:StopUpdateScript("Another_warehouse_item_put")
    g.awh_put_items = {}
    if g.awh_settings.chars[g.cid].money_check == 1 then
        Another_warehouse_silver(awh)
    else
        Another_warehouse_end(awh)
    end
end

function Another_warehouse_item_put(awh)
    local accountwarehouse = ui.GetFrame('accountwarehouse')
    if accountwarehouse:IsVisible() == 0 then
        awh:StopUpdateScript("Another_warehouse_item_put")
        g.another_warehouse_func = false
        return 0
    end
    local next_guid, item_data = next(g.awh_put_items)
    if not next_guid then
        Another_warehouse_put_finish(awh)
        return 0
    end
    g.awh_put_tries = g.awh_put_tries or {}
    Another_warehouse_put_confirm(awh)
    local inv_item = session.GetInvItemByGuid(item_data.iesid)
    -- 送った後に手元から消えた / 減ったら入った
    if not inv_item or (item_data.initial_count and inv_item.count < item_data.initial_count) then
        local count = item_data.real_put_count or item_data.count
        Another_warehouse_item_put_to(awh, item_data.iesid, count, item_data.clsid)
        if geItemTable.IsStack(item_data.clsid) == 1 then
            table.insert(g.awh_new_stack_add_item, item_data.clsid)
        elseif geItemTable.IsStack(item_data.clsid) == 0 then
            table.insert(g.awh_new_stack_add_item, item_data.clsid .. "_" .. item_data.iesid)
        end
        g.awh_put_items[next_guid] = nil
        local t = g.awh_put_tries[item_data.iesid]
        if t then
            t.logged = true
        end
        if not next(g.awh_put_items) then
            Another_warehouse_put_finish(awh)
            return 0
        end
        return 1
    end
    if not Another_warehouse_check_valid(inv_item) then
        -- 満杯・ロック中など(メッセージは check_valid が出している)。動作中の印を戻して終える
        g.vlog("[AWH] 格納できないアイテムがあるので一括格納を打ち切り: clsid=%s", tostring(item_data.clsid))
        Another_warehouse_put_finish(awh)
        return 0
    end
    local cls = GetClassByType("Item", item_data.clsid)
    local name = cls and cls.Name or tostring(item_data.clsid)
    local attempt = g.warehouse_put_attempt(g.awh_put_tries, item_data.iesid, name, "AWH", item_data)
    if attempt == "wait" then
        return 1
    elseif attempt == "give_up" then
        g.awh_put_items[next_guid] = nil
        return 1
    end
    local handle = accountwarehouse:GetUserIValue("HANDLE")
    local goal_index = g.warehouse_goal_index(GetIES(inv_item:GetObject()))
    if goal_index == nil then
        Another_warehouse_put_finish(awh)
        return 0
    end
    local put_count = item_data.count
    if put_count > inv_item.count then
        put_count = inv_item.count
    end
    -- 再送のときは最初に送ったときの個数と比べる(減ったかどうかの基準を動かさない)
    item_data.initial_count = item_data.initial_count or inv_item.count
    item.PutItemToWarehouse(IT_ACCOUNT_WAREHOUSE, item_data.iesid, tostring(put_count), handle, goal_index)
    item_data.real_put_count = put_count
    return 1
end

function Another_warehouse_item_put_to(awh, guid, count, cls_id)
    local item_cls = GetClassByType('Item', cls_id)
    local icon_name = GET_ITEM_ICON_IMAGE(item_cls)
    local item_name = item_cls.Name
    local tooltip_count = awh:GetUserIValue("TOOLTIP_COUNT")
    if tooltip_count >= 4 then
        awh:SetUserValue("TOOLTIP_COUNT", 0)
    else
        awh:SetUserValue("TOOLTIP_COUNT", tooltip_count + 1)
    end
    Another_warehouse_item_tooltip(item_name, icon_name, count, tooltip_count)
    local msg = g.lang == "Japanese" and "倉庫に格納しました" .. "：[" .. "{#EE82EE}" .. item_name ..
                    "{#FFFF00}]×" .. "{#EE82EE}" .. count or "Item to warehousing" .. "：[" .. "{#EE82EE}" ..
                    item_name .. "{#FFFF00}]×" .. "{#EE82EE}" .. count
    CHAT_SYSTEM(msg)
end

function Another_warehouse_item_tooltip(item_name, icon_name, count, tooltip_count)
    local awh_tooltip =
        ui.CreateNewFrame("notice_on_pc", addon_name_lower .. "awh_tooltip" .. tooltip_count, 0, 0, 0, 0)
    AUTO_CAST(awh_tooltip)
    awh_tooltip:SetSkinName("None")
    awh_tooltip:SetPos(680, 300 + tooltip_count * 55)
    awh_tooltip:SetLayerLevel(100)
    awh_tooltip:Resize(350, 64)
    local tooltip_gb = awh_tooltip:CreateOrGetControl("groupbox", "tooltip_gb", 0, 0, 350, 64)
    AUTO_CAST(tooltip_gb)
    tooltip_gb:SetSkinName("item_show_tootip")
    tooltip_gb:Resize(350, 64)
    local tooltip_slot = tooltip_gb:CreateOrGetControl("slot", "tooltip_slot", 20, 10, 45, 45)
    AUTO_CAST(tooltip_slot)
    local tooltip_text = tooltip_gb:CreateOrGetControl("richtext", "tooltip_text", 75, 15, 265, 22)
    AUTO_CAST(tooltip_text)
    tooltip_text:Resize(265, 22)
    tooltip_text:SetText("{ol}" .. item_name)
    local tooltip_count = tooltip_gb:CreateOrGetControl("richtext", "tooltip_count", 75, 37, 265, 22)
    AUTO_CAST(tooltip_count)
    tooltip_count:Resize(265, 22)
    local msg = g.lang == "Japanese" and count .. " 個搬入しました" or count .. " Pieces in warehouse"
    tooltip_count:SetText("{ol}" .. msg)
    SET_SLOT_ICON(tooltip_slot, icon_name)
    awh_tooltip:ShowWindow(1)
    awh_tooltip:RunUpdateScript("Another_warehouse_item_tooltip_close", 2.0)
end

function Another_warehouse_item_tooltip_close(awh_tooltip)
    ui.DestroyFrame(awh_tooltip:GetName())
end

function Another_warehouse_silver(awh)
    local silver = session.GetInvItemByType(900011)
    local accountwarehouse = ui.GetFrame('accountwarehouse')
    local handle = accountwarehouse:GetUserIValue('HANDLE')
    local char_silver = 0
    if silver then
        char_silver = tonumber(silver:GetAmountStr())
    end
    char_silver = char_silver - g.awh_settings.etc.auto_silver
    if char_silver > 0 then
        item.PutItemToWarehouse(IT_ACCOUNT_WAREHOUSE, silver:GetIESID(), tostring(char_silver), handle)
    elseif char_silver <= 0 then
        session.ResetItemList()
        session.AddItemIDWithAmount("0", tostring(-char_silver))
        item.TakeItemFromWarehouse_List(IT_ACCOUNT_WAREHOUSE, session.GetItemIDList(), handle)
    end
    Another_warehouse_end(awh)
end

function Another_warehouse_end(awh)
    g.another_warehouse_func = false
    ui.SysMsg("[AWH]End of Operation")
    imcSound.PlaySoundEvent('sys_cube_open_normal')
    local awh = ui.GetFrame(addon_name_lower .. "awh")
    local gb = GET_CHILD(awh, "gb")
    AUTO_CAST(gb)
    local index = awh:GetUserIValue("TAB_INDEX")
    Another_warehouse_frame_update(awh, gb, "", index)
end

function Another_warehouse_setting_frame_init(frame, ctrl, str, num)
    local inventory = ui.GetFrame('inventory')
    inventory:ShowWindow(1)
    INVENTORY_SET_CUSTOM_RBTNDOWN("None")
    INVENTORY_SET_CUSTOM_RBTNDOWN("Another_warehouse_setting_rbtn")
    local setting = ui.CreateNewFrame("notice_on_pc", addon_name_lower .. "awh_setting", 0, 0, 0, 0)
    AUTO_CAST(setting)
    g.block_click_through(setting)
    setting:RemoveAllChild()
    -- 幅はインベントリの左端までに収める。2026-12-25 の刷新でインベントリが広がり、固定の 740 だと
    -- 右側がインベントリに重なって、右クリックで登録する品物が隠れていた。列数を減らし、そのぶん
    -- 段を増やして枠の数(= 保存してある番号)は変えない(番号は 1 から順に左上から詰めて並ぶだけ)。
    local cols = Another_warehouse_setting_cols(inventory)
    local width = cols * 40 + 65
    -- インベントリを「広く」にしていると、列を下限まで減らしても収まらない。そのぶん左(倉庫の窓の上)へ寄せる
    setting:SetPos(math.max(0, math.min(670, g.inventory_left() - width - 10)), 10)
    setting:Resize(width, 1060)
    setting:SetUserValue("SETTING_COLS", cols)
    setting:SetLayerLevel(96)
    setting:SetSkinName("test_frame_low")
    local title_gb = setting:CreateOrGetControl("groupbox", "title_gb", 0, 0, setting:GetWidth(), 55)
    title_gb:SetSkinName("test_frame_top")
    AUTO_CAST(title_gb)
    local title_text = title_gb:CreateOrGetControl("richtext", "title_text", 0, 0, ui.CENTER_HORZ, ui.TOP, 0, 15, 0, 0)
    AUTO_CAST(title_text)
    -- 幅が狭いと s26 のタイトル（約 405px）が右端の ? と × にかかるので一段小さくする
    title_text:SetText(width < 640 and '{ol}{s22}Another Warehouse Setting' or '{ol}{s26}Another Warehouse Setting')
    local close = setting:CreateOrGetControl("button", "close", 0, 0, 25, 25)
    AUTO_CAST(close)
    close:SetImage("testclose_button")
    close:SetOffset(width - 60, 15)
    close:SetEventScript(ui.LBUTTONUP, "Another_warehouse_setting_close")
    local money_check = setting:CreateOrGetControl('checkbox', 'money_check', 25, 65, 25, 25)
    AUTO_CAST(money_check)
    money_check:SetEventScript(ui.LBUTTONUP, "Another_warehouse_setting_check")
    money_check:SetCheck(g.awh_settings.chars[g.cid].money_check)
    money_check:SetText(g.lang == "Japanese" and "{ol}自動入出金" or "{ol}automatic deposit and withdrawal")
    money_check:SetTextTooltip(g.lang == "Japanese" and
                                   "{ol}チェックをすると、自動入出金有効化 各キャラクター毎に設定" or
                                   "{ol}If checked, activate silver auto-deposit/withdrawal{nl}configured per character")
    local item_check = setting:CreateOrGetControl('checkbox', 'item_check', 25, 95, 25, 25)
    AUTO_CAST(item_check)
    item_check:SetEventScript(ui.LBUTTONUP, "Another_warehouse_setting_check")
    item_check:SetCheck(g.awh_settings.chars[g.cid].item_check)
    item_check:SetText(g.lang == "Japanese" and "{ol}自動搬出入" or "{ol}Automatic item receipt and dispatch")
    item_check:SetTextTooltip(g.lang == "Japanese" and
                                  "{ol}チェックをすると、自動搬出入有効化 各キャラクター毎に設定" or
                                  "{ol}If checked, activate item auto-deposit/withdrawal{nl}configured per character")
    -- 素の倉庫・インベントリと揃えて × の左隣に丸い「?」を置く（絵は素の inventory.xml の question と同じ）。
    -- 金額設定の見出しの右に置くと、幅がインベントリに合わせて縮んだときに重なる
    local help = setting:CreateOrGetControl('button', "awh_help", width - 95, 15, 30, 30)
    AUTO_CAST(help)
    help:SetImage("bgld1_control_question")
    help:SetTextTooltip("HELP")
    help:SetEventScript(ui.LBUTTONUP, "Another_warehouse_setting_help")
    local amount_x = math.min(400, width - 180)
    local amount_text = setting:CreateOrGetControl("richtext", "amount_text", amount_x, 65, 0, 30)
    AUTO_CAST(amount_text)
    amount_text:SetText(g.lang == "Japanese" and "{ol}自動入出金 金額設定" or "{ol}Auto Transfer Amount Config")
    local amount_edit = setting:CreateOrGetControl('edit', 'amount_edit', amount_x, 90, 150, 35)
    AUTO_CAST(amount_edit)
    amount_edit:SetFontName("white_18_ol")
    amount_edit:SetTextAlign("center", "center")
    amount_edit:SetText(GET_COMMAED_STRING(g.awh_settings.etc.auto_silver or 0))
    amount_edit:SetNumberMode(1)
    amount_edit:SetEventScript(ui.ENTERKEY, 'Another_warehouse_setting_edit')
    local team_text = setting:CreateOrGetControl("richtext", "team_text", 25, 125, 0, 0)
    AUTO_CAST(team_text);
    team_text:SetText(g.lang == "Japanese" and "{ol}チーム倉庫の共通設定" or
                          "{ol}Team Storage Common Settings")
    local char_text = setting:CreateOrGetControl("richtext", "char_text", 25, 695, 0, 0)
    AUTO_CAST(char_text)
    char_text:SetText(g.lang == "Japanese" and "{ol}チーム倉庫のキャラクター個別設定" or
                          "{ol}Team Storage Character Settings")
    local team_gb = setting:CreateOrGetControl("groupbox", "team_gb", 20, 145, setting:GetWidth() - 25, 540)
    team_gb:SetSkinName("test_frame_low")
    AUTO_CAST(team_gb)
    Another_warehouse_setting_slot_set(team_gb, 'team_slotset')
    local char_gb = setting:CreateOrGetControl("groupbox", "char_gb", 20, 715, setting:GetWidth() - 25, 330)
    char_gb:SetSkinName("test_frame_low")
    AUTO_CAST(char_gb)
    Another_warehouse_setting_slot_set(char_gb, 'char_slotset')
    setting:ShowWindow(1)
    -- ESC は × ボタンと同じ閉じ方にする(右クリック割り当ての戻しまで含めて同じ関数を通す)。
    local setting_name = addon_name_lower .. "awh_setting"
    g.esc_register(setting_name, function()
        local frame = ui.GetFrame(setting_name)
        if frame then
            Another_warehouse_setting_close(frame)
        end
    end)
end

-- **倉庫まで閉じないこと。** 以前はここで素の ACCOUNTWAREHOUSE_CLOSE を呼んでいたので、
-- 設定を閉じただけで TRADE_DIALOG_CLOSE と ui.CloseFrame("inventory") まで走り、
-- チーム倉庫ごと畳まれていた(本家から引き継いだ不具合)。
--
-- 代わりにここでするのは、**自分が奪ったインベントリの右クリック割り当てを戻すこと**
-- だけ。Another_warehouse_setting_frame_init が "Another_warehouse_setting_rbtn" へ
-- 差し替えているので、戻さないと設定を閉じた後もインベントリの右クリックが
-- 「セットへ登録」のまま残る(cc_helper で踏んだのと同じ話。
--  CLAUDE.md「ESC は × ボタンと同じ挙動にする」)。
--
-- 戻す先は**倉庫がまだ開いているかどうか**で変わる。開いていれば倉庫の搬入へ、
-- 閉じていれば素へ返す。
function Another_warehouse_setting_close(setting)
    ui.DestroyFrame(setting:GetName())
    local awh = ui.GetFrame(addon_name_lower .. "awh")
    local open = awh ~= nil and awh:IsVisible() == 1
    INVENTORY_SET_CUSTOM_RBTNDOWN(open and "Another_warehouse_inv_rbtn" or "None")
    g.vlog("another_warehouse: 設定を閉じた(倉庫は%s / 右クリックを%sへ戻した)",
        open and "開いたまま" or "閉じている", open and "搬入" or "素")
end

function Another_warehouse_setting_check(frame, ctrl)
    local ischeck = ctrl:IsChecked()
    local ctrl_name = ctrl:GetName()
    if ctrl_name == "awh_leave" then -- 
        g.awh_settings.etc.leave_item = ischeck
    elseif ctrl_name == "awh_display_change" then
        g.awh_settings.etc.display_change = ischeck
    elseif ctrl_name == "money_check" then
        g.awh_settings.chars[g.cid].money_check = ischeck
    elseif ctrl_name == "item_check" then
        g.awh_settings.chars[g.cid].item_check = ischeck
    end
    Another_warehouse_save_settings()
    local awh = ui.GetFrame(addon_name_lower .. "awh")
    local gb = GET_CHILD(awh, "gb")
    AUTO_CAST(gb)
    local tab_index = awh:GetUserIValue("TAB_INDEX")
    Another_warehouse_frame_update(awh, gb, "", tab_index)
end

function Another_warehouse_setting_edit(frame, ctrl)
    local text = ctrl:GetText()
    local clean_text = string.gsub(text, ",", "") -- カンマを空文字に置換
    local ctrl_num = tonumber(clean_text) or 0
    if ctrl:GetName() == "amount_edit" then
        g.awh_settings.etc.auto_silver = ctrl_num
        ctrl:SetText(GET_COMMAED_STRING(g.awh_settings.etc.auto_silver))
    end
    Another_warehouse_save_settings()
end

function Another_warehouse_setting_help()
    local context = ui.CreateContextMenu("awh_setting_help_context", "{ol}[AWH] HELP", 30, 0, 100, 100)
    local msg =
        g.lang == "Japanese" and "インベントリ:マウス右クリックでチームのアイテム設定" or
            "Inventory: right mouse click to set team items"
    ui.AddContextMenuItem(context, "{ol}" .. msg, "None")
    msg = g.lang == "Japanese" and
              "インベントリ:左SHIFT+マウス右クリックで各キャラのアイテム設定" or
              "Inventory: left SHIFT+mouse right click to set items for each character"
    ui.AddContextMenuItem(context, "{ol}" .. msg, "None")
    msg = g.lang == "Japanese" and "設定スロット:左SHIFT+マウス右クリックで設定個数変更" or
              "Setting slot: left SHIFT+right mouse click to change the number of setting pieces"
    ui.AddContextMenuItem(context, "{ol}" .. msg, "None")
    msg = g.lang == "Japanese" and "設定スロット:マウス右クリックで設定消去" or
              "Setting slot: right mouse click to clear settings"
    ui.AddContextMenuItem(context, "{ol}" .. msg, "None")
    ui.OpenContextMenu(context)
end

-- 設定スロットの持ち主(team / char)のテーブルを引く。**スロット名から引き直すこと。**
-- 設定画面は team_slotset と char_slotset の 2 つがあり、どちらのスロットを押したかは
-- スロットの親の名前でしか分からない
local function another_warehouse_setting_items(slotset_name)
    if slotset_name == "char_slotset" then
        return g.awh_settings.chars[g.cid].items
    end
    return g.awh_settings.items
end

-- 設定スロットへアイテムを載せる。**ITEM_CLSID を必ず一緒に入れること。**
-- 左SHIFT+右クリックの個数変更はこの控えから ClassID を読むので、入れ忘れると
-- GetClassByType が nil を返し、その先の itemcls.MaxStack で落ちて**何も起きない**。
-- 窓を開き直すと組み直しで入るため、「登録した直後のスロットだけ効かない」という
-- 分かりにくい形で出ていた(利用者から報告)
local function another_warehouse_setting_slot_fill(slot, item_cls, count)
    if slot == nil or item_cls == nil then
        return
    end
    slot:SetUserValue("ITEM_CLSID", item_cls.ClassID)
    SET_SLOT_ITEM_CLS(slot, item_cls)
    -- **0 のときは消すこと。** SET_SLOT_ITEM_CLS は数字を消さないので、
    -- 5 → 0 に変えても古い「5」が残り、「個数を変えられない」ように見える
    if count ~= nil and tonumber(count) ~= 0 then
        SET_SLOT_COUNT_TEXT(slot, tonumber(count))
    else
        slot:ClearText()
    end
end

-- 設定の枠の総数。以前の 17 列 x 58 段と同じ数にする(保存してある番号 1〜986 をすべて出すため)。
g.AWH_SETTING_SLOTS = 17 * 58
g.AWH_SETTING_MAX_COLS = 17
g.AWH_SETTING_MIN_COLS = 8

-- 設定画面の列数。窓の左端(670)からインベントリの左端までに収まるだけ並べる(最大は以前の 17)。
function Another_warehouse_setting_cols(inventory)
    local screen_w = ui.GetClientInitialWidth()
    local right = screen_w
    if inventory and inventory:IsVisible() == 1 then
        right = g.inventory_left()
    end
    local cols = math.floor((right - 670 - 10 - 65) / 40)
    cols = math.max(g.AWH_SETTING_MIN_COLS, math.min(g.AWH_SETTING_MAX_COLS, cols))
    g.vlog("another_warehouse: 設定画面 %d 列 (インベントリ左端=%d 画面幅=%d)", cols, right, screen_w)
    return cols
end

-- インベントリの幅が変わったとき(g.INV_WIDTH_FOLLOWERS)。列数が変わるので組み直す
function Another_warehouse_setting_on_width()
    local setting = ui.GetFrame(addon_name_lower .. "awh_setting")
    if setting and setting:IsVisible() == 1 then
        Another_warehouse_setting_frame_init()
    end
    local awh_set_items = ui.GetFrame(addon_name_lower .. "awh_set_items")
    if awh_set_items and awh_set_items:IsVisible() == 1 then
        Another_warehouse_set_items_place(awh_set_items)
    end
end

-- 取り出しセットの窓。倉庫(幅 670)の右隣、インベントリに被るならそのぶん左へ
function Another_warehouse_set_items_place(awh_set_items)
    awh_set_items:SetPos(math.max(0, math.min(680, g.inventory_left() - awh_set_items:GetWidth() - 5)), 170)
end

function Another_warehouse_setting_slot_set(parent, slot_set_name)
    local slotset = parent:CreateOrGetControl('slotset', slot_set_name, 10, 10, 0, 0)
    AUTO_CAST(slotset)
    slotset:SetSlotSize(40, 40)
    slotset:EnablePop(1)
    slotset:EnableDrag(1)
    slotset:EnableDrop(1)
    local cols = parent:GetTopParentFrame():GetUserIValue("SETTING_COLS")
    if cols <= 0 then
        cols = g.AWH_SETTING_MAX_COLS
    end
    slotset:SetColRow(cols, math.ceil(g.AWH_SETTING_SLOTS / cols))
    slotset:SetSpc(0, 0)
    slotset:SetSkinName('slot')
    slotset:SetEventScript(ui.DROP, "Another_warehouse_setting_swap_item")
    slotset:SetEventScript(ui.RBUTTONUP, "Another_warehouse_setting_icon_clear")
    slotset:CreateSlots()
    local slotcount = slotset:GetSlotCount()
    local items = {}
    if slot_set_name == 'team_slotset' then
        items = g.awh_settings.items
    elseif slot_set_name == 'char_slotset' then
        items = g.awh_settings.chars[g.cid].items
    end
    for i = 1, slotcount do
        local slot = GET_CHILD(slotset, "slot" .. i)
        local str_index = tostring(i)
        for key, value in pairs(items) do
            if key == str_index then
                another_warehouse_setting_slot_fill(slot, GetClassByType("Item", value.clsid), value.count)
            end
        end
    end
end

function Another_warehouse_setting_swap_item(parent, slot, str, num)
    local frame = parent:GetTopParentFrame()
    if frame:GetName() ~= addon_name_lower .. "awh_setting" then
        return
    end
    local items = {}
    local slot_set_name = parent:GetName()
    if slot_set_name == 'team_slotset' then
        items = g.awh_settings.items
    elseif slot_set_name == 'char_slotset' then
        items = g.awh_settings.chars[g.cid].items
    end
    local lift_icon = ui.GetLiftIcon()
    local from_slot = lift_icon:GetParent()
    local from_items = {}
    local from_slot_set_name = from_slot:GetParent():GetName()
    if from_slot_set_name == 'team_slotset' then
        from_items = g.awh_settings.items
    elseif from_slot_set_name == 'char_slotset' then
        from_items = g.awh_settings.chars[g.cid].items
    end
    local from_index = string.gsub(from_slot:GetName(), "slot", "")
    local from_data = from_items[from_index] -- データテーブルそのものを取得
    local to_index = string.gsub(slot:GetName(), "slot", "")
    local to_icon = slot:GetIcon()
    if not to_icon then
        from_items[from_index] = nil
        items[to_index] = from_data
    else
        local to_data = items[to_index]
        from_items[from_index] = to_data
        items[to_index] = from_data
    end
    Another_warehouse_save_settings()
    Another_warehouse_setting_frame_init(nil, nil, str, num)
end

function Another_warehouse_setting_icon_clear(parent, ctrl, str, num)
    -- 設定スロットの右クリック。左SHIFT を押していれば個数変更、押していなければ設定消去。
    -- **どちらへ入ったかを出しておくこと。** 「個数変更ができない」と報告されたとき、
    -- SHIFT を取れていないのか、その先で止まっているのかがログでしか分けられない
    if keyboard.IsKeyPressed("LSHIFT") == 1 then
        g.vlog("another_warehouse: 設定スロット %s/%s を左SHIFT+右クリック → 個数変更へ",
            tostring(parent:GetName()), tostring(ctrl:GetName()))
        Another_warehouse_setting_count_change(parent, ctrl, str, num)
        return
    end
    g.vlog("another_warehouse: 設定スロット %s/%s を右クリック → 設定消去へ", tostring(parent:GetName()),
        tostring(ctrl:GetName()))
    local items = {}
    if parent:GetName() == 'team_slotset' then
        items = g.awh_settings.items
    elseif parent:GetName() == 'char_slotset' then
        items = g.awh_settings.chars[g.cid].items
    end
    local str_index = string.gsub(ctrl:GetName(), "slot", "")
    for key, value in pairs(items) do
        if key == str_index then
            ctrl:ClearIcon()
            ctrl:ClearText()
            items[str_index] = nil
            Another_warehouse_save_settings()
            break
        end
    end
end

function Another_warehouse_setting_count_change(frame, ctrl, strr, num)
    -- **string.gsub の戻り値をそのまま tonumber へ渡さないこと。**
    -- gsub は (置換後の文字列, 置換回数) の 2 つを返すので、`tonumber(string.gsub(...))` と
    -- 書くと置換回数が**基数**として渡り、`base out of range` でその場で落ちる
    -- (1 も 0 も基数として不正。2〜36 しか通らない)。
    -- 左SHIFT+右クリックの個数変更が**必ず**無反応だったのはこれ。UI のイベントから出る
    -- エラーは debug_log にも残らないので、詳細ログが「個数変更へ」で途切れる形でしか
    -- 見えなかった。**一度変数へ受けて 1 つに切ること**(実機のログで確認済み)
    local slot_name = string.gsub(ctrl:GetName(), "slot", "")
    local slot_index = tonumber(slot_name)
    if slot_index == nil then
        g.vlog("another_warehouse: 設定スロットの名前から番号を取れない(%s)", tostring(ctrl:GetName()))
        return
    end
    local slotset_name = ctrl:GetParent():GetName()
    local cls_id = ctrl:GetUserIValue("ITEM_CLSID")
    -- **スロットに控えが無ければ設定から引き直すこと。** 登録した直後のスロットには
    -- ITEM_CLSID が入っておらず(窓を開き直すまで入らなかった)、0 のまま
    -- GetClassByType へ渡していたので nil が返り、その先で落ちて**何も起きなかった**
    if cls_id == nil or cls_id == 0 then
        local data = another_warehouse_setting_items(slotset_name)[tostring(slot_index)]
        cls_id = data ~= nil and data.clsid or 0
        if cls_id ~= 0 then
            ctrl:SetUserValue("ITEM_CLSID", cls_id)
        end
    end
    local itemcls = cls_id ~= 0 and GetClassByType("Item", cls_id) or nil
    if itemcls == nil then
        -- 空きスロットを押した / 設定にも控えが無い。黙って何も起きないのは分かりにくいので出す
        g.vlog("another_warehouse: 設定スロット %s/%d の個数変更 → アイテムの控えが無いので何もしない",
            tostring(slotset_name), slot_index)
        return
    end
    local awh_setting = ui.GetFrame(addon_name_lower .. "awh_setting")
    awh_setting:SetUserValue("SLOT_NAME", slotset_name)
    local msg = g.lang == "Japanese" and "インベントリに残す数を入力" or
                    "Enter the number to be left in the inventory"
    g.vlog("another_warehouse: 設定スロット %s/%d の個数変更を開く(ClassID=%d / MaxStack=%s)",
        tostring(slotset_name), slot_index, cls_id, tostring(itemcls.MaxStack))
    INPUT_NUMBER_BOX(awh_setting, msg, "Another_warehouse_setting_item_count", 0, 0, tonumber(itemcls.MaxStack),
        cls_id, tostring(slot_index), nil)
end

function Another_warehouse_setting_item_count(awh_setting, count, input_frame)
    local clsid = input_frame:GetValue()
    local index = input_frame:GetUserValue("ArgString")
    local item_cls = GetClassByType("Item", clsid)
    local user_value = awh_setting:GetUserValue("SLOT_NAME")
    local items = {}
    if user_value == "char_slotset" then
        items = g.awh_settings.chars[g.cid].items
    else
        items = g.awh_settings.items
    end
    local slotset = GET_CHILD_RECURSIVELY(awh_setting, user_value)
    local slot = slotset ~= nil and GET_CHILD_RECURSIVELY(slotset, "slot" .. index) or nil
    items[tostring(index)] = {
        clsid = clsid,
        count = tonumber(count) or 0
    }
    -- ITEM_CLSID を入れ直すのも、0 のときに数字を消すのもここに入っている
    another_warehouse_setting_slot_fill(slot, item_cls, count)
    g.vlog("another_warehouse: 設定スロット %s/%s に ClassID=%s / 残す数=%s を入れた", tostring(user_value),
        tostring(index), tostring(clsid), tostring(count))
    Another_warehouse_save_settings()
    input_frame:ShowWindow(0)
end

function Another_warehouse_setting_rbtn(item_obj, slot)
    local icon = slot:GetIcon()
    local icon_info = icon:GetInfo()
    local iesid = icon_info:GetIESID()
    local inv_item = GET_PC_ITEM_BY_GUID(iesid)
    if not inv_item then
        return
    end
    local cls_id = icon_info.type
    local item_cls = GetClassByType("Item", cls_id)
    local obj = GetIES(inv_item:GetObject())
    if inv_item.isLockState then
        ui.SysMsg(ClMsg("MaterialItemIsLock"))
        return
    end
    if item_cls.ItemType == 'Quest' then
        ui.MsgBox(ScpArgMsg("IT_ISNT_REINFORCEABLE_ITEM"));
        return
    end
    local enable_team_trade = TryGetProp(item_cls, "TeamTrade")
    if enable_team_trade and enable_team_trade == "NO" then
        ui.SysMsg(ClMsg("ItemIsNotTradable"))
        return
    end
    local belonging_count = TryGetProp(obj, 'BelongingCount', 0)
    if belonging_count > 0 and belonging_count >= inv_item.count then
        ui.SysMsg(ClMsg("ItemIsNotTradable"))
        return
    end
    if TryGetProp(obj, 'CharacterBelonging', 0) == 1 then
        ui.SysMsg(ClMsg("ItemIsNotTradable"))
        return
    end
    local items = {}
    local slotset_name = ""
    if keyboard.IsKeyPressed("LSHIFT") == 1 then
        items = g.awh_settings.chars[g.cid].items
        slotset_name = "char_slotset"
    else
        items = g.awh_settings.items
        slotset_name = 'team_slotset'
    end
    for key, value in pairs(items) do
        if value.clsid == cls_id then
            ui.SysMsg(g.lang == "Japanese" and "既に登録済です" or "Already registered")
            return
        end
    end
    local awh_setting = ui.GetFrame(addon_name_lower .. "awh_setting")
    local slotset = GET_CHILD_RECURSIVELY(awh_setting, slotset_name)
    local slotcount = slotset:GetSlotCount()
    local index = 1
    for i = 1, slotcount do
        local awslot = GET_CHILD_RECURSIVELY(slotset, "slot" .. i)
        local slot_icon = awslot:GetIcon()
        if slot_icon == nil then
            index = i
            break
        end
    end
    local ctrl = GET_CHILD_RECURSIVELY(slotset, "slot" .. index)
    if tonumber(item_cls.MaxStack) > 1 then
        awh_setting:SetUserValue("SLOT_NAME", ctrl:GetParent():GetName())
        local msg = g.lang == "Japanese" and "インベントリに残す数を入力" or
                        "Enter the number to be left in the inventory"
        INPUT_NUMBER_BOX(awh_setting, msg, "Another_warehouse_setting_item_count", 0, 0, tonumber(item_cls.MaxStack),
            cls_id, tostring(index), nil)
    else
        items[tostring(index)] = {
            clsid = cls_id,
            count = 0
        }
        -- **ここでも ITEM_CLSID を入れること。** 入れないと、登録した直後のスロットで
        -- 左SHIFT+右クリックの個数変更が効かない(窓を開き直すまで直らない)
        another_warehouse_setting_slot_fill(ctrl, item_cls, 0)
        Another_warehouse_save_settings()
    end
end

function Another_warehouse_setting_context(frame, ctrl, str, num)
    local context = ui.CreateContextMenu("awh_TAKE_SETTING", "{ol}{#FF0000}Slot Setting", 0, 20, 100, 100)
    for i, data in ipairs(g.awh_settings.take_list) do
        local name = data.name
        local scp = string.format("Another_warehouse_set_items_setting(%d,'%s')", i, name)
        ui.AddContextMenuItem(context, "{ol}{#FF0000}" .. name, scp)
    end
    ui.OpenContextMenu(context)
end

function Another_warehouse_set_items_setting(index, name)
    local awh_set_items = ui.CreateNewFrame("notice_on_pc", addon_name_lower .. "awh_set_items", 0, 0, 0, 0)
    AUTO_CAST(awh_set_items)
    g.block_click_through(awh_set_items)
    awh_set_items:SetSkinName("test_frame_low")
    awh_set_items:SetLayerLevel(100)
    awh_set_items:Resize(320, 608)
    Another_warehouse_set_items_place(awh_set_items)
    awh_set_items:RemoveAllChild()
    local close = awh_set_items:CreateOrGetControl("button", "close", 0, 0, 25, 25)
    AUTO_CAST(close)
    close:SetImage("testclose_button")
    close:SetGravity(ui.RIGHT, ui.TOP)
    close:SetEventScript(ui.LBUTTONUP, "Another_warehouse_set_item_close")
    local set_gb = awh_set_items:CreateOrGetControl("groupbox", "set_gb", 10, 50, 380, 380)
    AUTO_CAST(set_gb)
    set_gb:SetSkinName("test_frame_midle_light")
    set_gb:Resize(300, 500)
    awh_set_items:ShowWindow(1)
    g.esc_register(addon_name_lower .. "awh_set_items", "Another_warehouse_set_item_close")
    local name_edit = awh_set_items:CreateOrGetControl("edit", "name_edit", 10, 13, 210, 30)
    AUTO_CAST(name_edit)
    name_edit:SetFontName("white_16_ol")
    name_edit:SetTextAlign("center", "center")
    name_edit:SetText("{ol}" .. name)
    name_edit:SetEventScript(ui.ENTERKEY, "Another_warehouse_set_name_edit")
    name_edit:SetEventScriptArgString(ui.ENTERKEY, name)
    name_edit:SetEventScriptArgNumber(ui.ENTERKEY, index)
    local set_slotset = set_gb:CreateOrGetControl('slotset', 'set_slotset', 0, 0, 0, 0)
    AUTO_CAST(set_slotset)
    set_slotset:SetSlotSize(50, 50)
    set_slotset:EnablePop(1)
    set_slotset:EnableDrag(1)
    set_slotset:EnableDrop(1)
    set_slotset:SetEventScript(ui.DROP, "Another_warehouse_set_swap_item")
    set_slotset:SetEventScriptArgString(ui.DROP, name)
    set_slotset:SetEventScriptArgNumber(ui.DROP, index)
    set_slotset:SetColRow(6, 10)
    set_slotset:SetSpc(0, 0)
    set_slotset:SetSkinName('slot')
    set_slotset:CreateSlots()
    local target_set = g.awh_settings.take_list[index]
    local items_map = target_set.items
    local slotcount = set_slotset:GetSlotCount()
    for i = 1, slotcount do
        local slot = GET_CHILD(set_slotset, "slot" .. i)
        AUTO_CAST(slot)
        local icon = slot:GetIcon()
        if not icon then
            slot:SetTextTooltip(g.lang == "Japanese" and "{ol}倉庫アイテム右クリックで設定" or
                                    "{ol}Warehouse items right-click to setting")
        end
        local saved_clsid = items_map[tostring(i)]
        if saved_clsid then
            local item_cls = GetClassByType("Item", saved_clsid)
            if item_cls then
                SET_SLOT_ITEM_CLS(slot, item_cls)
                slot:SetEventScript(ui.RBUTTONUP, "Another_warehouse_set_clear_item")
                slot:SetEventScriptArgNumber(ui.RBUTTONUP, index)
                slot:SetEventScriptArgString(ui.RBUTTONUP, name)
            end
        end
    end
    local init = awh_set_items:CreateOrGetControl("button", "init", 0, 0, 100, 43)
    AUTO_CAST(init)
    init:SetText(g.lang == "Japanese" and "{@st66b}初期化" or "{@st66b}Initialize")
    init:SetMargin(210, 555, 0, 0)
    init:SetSkinName("test_pvp_btn")
    init:SetEventScript(ui.LBUTTONUP, "Another_warehouse_setslot_init")
    init:SetEventScriptArgString(ui.LBUTTONUP, name)
    init:SetEventScriptArgNumber(ui.LBUTTONUP, index)
    local take = awh_set_items:CreateOrGetControl("button", "awh_take", 0, 0, 100, 43)
    AUTO_CAST(take)
    take:SetText(g.lang == "Japanese" and "{@st66b}取出し" or "{@st66b}Withdrawal")
    take:SetMargin(10, 555, 0, 0)
    take:SetSkinName("test_pvp_btn")
    take:SetEventScript(ui.LBUTTONUP, "Another_warehouse_set_item_take_reserve")
    take:SetEventScriptArgString(ui.LBUTTONUP, name)
end

function Another_warehouse_set_item_take_reserve(frame, ctrl, name)
    Another_warehouse_set_item_take(name)
end

function Another_warehouse_set_clear_item(frame, ctrl, name, index)
    local slot_index = string.gsub(ctrl:GetName(), "slot", "")
    g.awh_settings.take_list[index].items[slot_index] = nil
    Another_warehouse_save_settings()
    Another_warehouse_set_items_setting(index, name)
end

function Another_warehouse_set_swap_item(parent, slot, name, index)
    if parent:GetTopParentFrame():GetName() ~= addon_name_lower .. "awh_set_items" then
        return
    end
    local lift_icon = ui.GetLiftIcon()
    local from_slot = lift_icon:GetParent()
    local from_index = string.gsub(from_slot:GetName(), "slot", "")
    local from_clsid = g.awh_settings.take_list[index].items[from_index]
    local to_index = string.gsub(slot:GetName(), "slot", "")
    local to_icon = slot:GetIcon()
    if not to_icon then
        g.awh_settings.take_list[index].items[from_index] = nil
        g.awh_settings.take_list[index].items[to_index] = from_clsid
    else
        local to_clsid = g.awh_settings.take_list[index].items[to_index]
        g.awh_settings.take_list[index].items[from_index] = to_clsid
        g.awh_settings.take_list[index].items[to_index] = from_clsid
    end
    Another_warehouse_save_settings()
    Another_warehouse_set_items_setting(index, name)
end

function Another_warehouse_set_name_edit(frame, ctrl, name, index)
    local new_name = string.gsub(ctrl:GetText(), "{ol}", "")
    if new_name == "" then
        ui.SysMsg(g.lang == "Japanese" and "文字を入れてください" or "Please enter the text")
        return
    end
    for i, data in ipairs(g.awh_settings.take_list) do
        if new_name == data.name then
            ui.SysMsg(g.lang == "Japanese" and "既に登録済の名前です" or "Name already registered")
            return
        end
    end
    g.awh_settings.take_list[index].name = new_name
    Another_warehouse_save_settings()
    Another_warehouse_set_items_setting(index, new_name)
end

function Another_warehouse_set_item_close(frame)
    ui.DestroyFrame(addon_name_lower .. "awh_set_items")
end

function Another_warehouse_setslot_init(frame, init, name, index)
    local yes_scp = string.format("Another_warehouse_setslot_init_ok('%s',%d)", name, index)
    local msg = g.lang == "Japanese" and "{ol}{#FFFFFF}セット初期化しますか？" or
                    "{ol}{#FFFFFF}Initialize this set?"
    local msgbox = ui.MsgBox(msg, yes_scp, 'None')
end

function Another_warehouse_setslot_init_ok(name, index)
    g.awh_settings.take_list[index] = {
        name = "Take Items " .. index,
        items = {}
    }
    ui.SysMsg(g.lang == "Japanese" and "{ol}初期化しました" or "{ol}Initialized")
    Another_warehouse_save_settings()
    local new_name = "Take Items " .. index
    Another_warehouse_set_items_setting(index, new_name)
end

function Another_warehouse_take_context(frame, ctrl, str, num)
    local context = ui.CreateContextMenu("TAKE_SETTING", "{ol}Take items", 0, 20, 100, 100)
    for i, data in ipairs(g.awh_settings.take_list) do
        local name = data.name
        local scp = string.format("Another_warehouse_set_item_take('%s')", name)
        ui.AddContextMenuItem(context, name, scp)
    end
    ui.OpenContextMenu(context)
end

function Another_warehouse_set_item_take(name)
    local accountwarehouse = ui.GetFrame('accountwarehouse')
    local handle = accountwarehouse:GetUserIValue("HANDLE")
    local item_list = session.GetEtcItemList(IT_ACCOUNT_WAREHOUSE)
    session.ResetItemList()
    local sorted_guid_list = item_list:GetSortedGuidList()
    local sorted_cnt = sorted_guid_list:Count()
    local take_count = 0
    local target_items_map = {}
    if g.awh_settings.take_list then
        for i, set_data in ipairs(g.awh_settings.take_list) do
            if set_data.name == name then
                for key, item_id in pairs(set_data.items) do
                    target_items_map[tonumber(item_id)] = true
                end
                break
            end
        end
    end
    for j = 0, sorted_cnt - 1 do
        local guid = sorted_guid_list:Get(j)
        local inv_item = item_list:GetItemByGuid(guid)
        local cls_id = inv_item.type
        if target_items_map[cls_id] then
            local count = inv_item.count
            if g.awh_settings.etc.leave_item == 1 then
                count = count - 1
            end
            if count > 0 then
                session.AddItemID(guid, count)
                take_count = take_count + 1
            end
        end
    end
    if take_count > 0 then
        item.TakeItemFromWarehouse_List(IT_ACCOUNT_WAREHOUSE, session.GetItemIDList(), handle)
    end
    local awh = ui.GetFrame(addon_name_lower .. "awh")
    local gb = GET_CHILD(awh, "gb")
    AUTO_CAST(gb)
    local index = awh:GetUserIValue("TAB_INDEX")
    Another_warehouse_frame_update(awh, gb, "", index)
end

function Another_warehouse_help()
    local context = ui.CreateContextMenu("awh_help_context", "{ol}[AWH] HELP", 30, 0, 100, 100)
    local msg = g.lang == "Japanese" and "インベントリ:アイコン右クリックで全数搬入" or
                    "Inventory: right mouse click to Carry in all items"
    ui.AddContextMenuItem(context, "{ol}" .. msg, "None")
    msg = g.lang == "Japanese" and "インベントリ:アイコン左クリックで1個搬入" or
              "Inventory: left mouse click to Carry in 1 items"
    ui.AddContextMenuItem(context, "{ol}" .. msg, "None")
    msg = g.lang == "Japanese" and "インベントリ:左SHIFT+アイコン右クリックで入力数量搬入" or
              "Inventory: left SHIFT+mouse right click to Carry in Input quantity items"
    ui.AddContextMenuItem(context, "{ol}" .. msg, "None")
    msg = g.lang == "Japanese" and "インベントリ:左SHIFT+アイコン左クリックで10個搬入" or
              "Inventory: left SHIFT+mouse left click to Carry in 10 items"
    ui.AddContextMenuItem(context, "{ol}" .. msg, "None")
    ui.AddContextMenuItem(context, "----------", "None")
    msg = g.lang == "Japanese" and "チーム倉庫:アイコン右クリックで全数搬出" or
              "Warehouse: right mouse click to Carry out all items"
    ui.AddContextMenuItem(context, "{ol}" .. msg, "None")
    msg = g.lang == "Japanese" and "チーム倉庫:アイコン左クリックで1個搬出" or
              "Warehouse: left mouse click to Carry out 1 items"
    ui.AddContextMenuItem(context, "{ol}" .. msg, "None")
    msg = g.lang == "Japanese" and "チーム倉庫:左SHIFT+アイコン右クリックで入力数量搬出" or
              "Warehouse: left SHIFT+mouse right click to Carry out Input quantity items"
    ui.AddContextMenuItem(context, "{ol}" .. msg, "None")
    msg = g.lang == "Japanese" and "チーム倉庫:左SHIFT+アイコン左クリックで10個搬出" or
              "Warehouse: left SHIFT+mouse left click to Carry out 10 items"
    ui.AddContextMenuItem(context, "{ol}" .. msg, "None")
    ui.OpenContextMenu(context)
end
-- another_warehouse ここまで

