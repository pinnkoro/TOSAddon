-- monster_card_changer ここから
-- カードスロットは 12 枠で、3 枠ずつ色(カードグループ)が決まっている。
-- 0-2=ATK(赤) / 3-5=DEF(青) / 6-8=UTIL(紫) / 9-11=STAT(緑)
-- (素の CARD_SLOT_GET_GROUP_NAME / CARD_SLOTS_CREATE と同じ並び)
g.monster_card_changer_slot_count = 12
g.monster_card_changer_slot_colors = {"red", "red", "red", "blue", "blue", "blue", "purple", "purple", "purple",
                                      "green", "green", "green"}
g.monster_card_changer_colors = {"red", "blue", "purple", "green"}
-- 色 -> 素のカードグループ名。カードスロット画面の <グループ名>cardGbox を引くのに使う
g.monster_card_changer_color_groups = {
    red = "ATK",
    blue = "DEF",
    purple = "UTIL",
    green = "STAT"
}
g.monster_card_changer_slots_per_group = 3
-- 着脱はゲーム側のプリセットを 1 枠だけ作業用に借りて行う(素に空き番号が無いため)。
-- 借りるのは EQUIP / REMOVE を押したときだけで、画面を開いただけでは書き込まない。
g.monster_card_changer_scratch_page = 0
-- 動作が終わってからカード画面を閉じるまでの秒数。
-- 元は 3.0 秒だったが、あれは**完了判定が甘かった名残**。適用の tx を送った直後に
-- 「終了」と見なしていたので、サーバーの応答と画面更新を待つ猶予が要った。
-- 今は GETMYCARD_INFO(実際に装備しているカード)が意図した内容になるまで待ってから
-- 終了処理へ入るので、その時点で完了は確定している。CC Helper が
-- MONSTERCARDSLOT_CLOSE を予約している秒数に揃えてある。
g.monster_card_changer_close_delay = 0.5

function Monster_card_changer_save_settings()
    g.save_json(g.monster_card_changer_path, g.monster_card_changer_settings)
end

function Monster_card_changer_load_settings()
    g.monster_card_changer_path = string.format("../addons/%s/%s/monster_card_changer.json", addon_name_lower,
        g.active_id)
    local settings = g.load_json(g.monster_card_changer_path)
    if not settings then
        settings = {
            presets = {}
        }
    end
    local changed = false
    for i = 1, 10 do
        if not settings.presets[i] then
            local title = ScpArgMsg('CardPresetNumber{index}', 'index', i)
            settings.presets[i] = {
                name = title,
                slots = {}
            }
            changed = true
        end
        if not settings.presets[i].slots or #settings.presets[i].slots < g.monster_card_changer_slot_count then
            local slots = settings.presets[i].slots or {}
            for j = 1, g.monster_card_changer_slot_count do
                if not slots[j] then
                    slots[j] = {
                        card_id = 0,
                        card_exp = 0,
                        card_lv = 0
                    }
                end
            end
            settings.presets[i].slots = slots
            changed = true
        end
    end
    -- 動作が終わったらカード画面を閉じるか。既定は従来どおり閉じる(1)。
    -- アカウントごとの設定なので presets と同じ階層に置く。
    if settings.auto_close == nil then
        settings.auto_close = 1
        changed = true
    end
    g.monster_card_changer_settings = settings
    if changed then
        Monster_card_changer_save_settings()
    end
end

-- 色ごとの保護設定(キャラごと)。未設定なら 0 で埋めて返す
function Monster_card_changer_get_color_settings()
    local settings = g.monster_card_changer_settings
    -- キャラ名が取れない状況(ログイン直後など)でも落ちないように、その場限りの表を返す。
    -- settings[nil] への代入は Lua ではエラーになる。
    if not settings or not g.login_name then
        return {
            red = 0,
            blue = 0,
            purple = 0,
            green = 0
        }
    end
    if not settings[g.login_name] then
        settings[g.login_name] = {}
    end
    local colors = settings[g.login_name]
    for _, color in ipairs(g.monster_card_changer_colors) do
        if colors[color] == nil then
            colors[color] = 0
        end
    end
    return colors
end

-- 保護している色の 3 枠を灰色にして鍵を出す。
-- チェックボックスだけだと、どの枠が守られているのか画面から読み取れない。
--
-- 灰色にするのは素と同じ書き方(slot:GetIcon():SetColorTone)。カードが入っていない枠には
-- アイコンが無いので、枠の色枠(card_labelset)のほうも一緒に落とす。
function Monster_card_changer_update_protect_view()
    local monstercardslot = ui.GetFrame("monstercardslot")
    if not monstercardslot then
        return
    end
    local colors = Monster_card_changer_get_color_settings()
    for _, color in ipairs(g.monster_card_changer_colors) do
        local locked = colors[color] == 1
        -- チェックボックスのラベル。保護中だけ目立つ色にする
        local checkbox = Monster_card_changer_find_checkbox(monstercardslot, color)
        if checkbox then
            AUTO_CAST(checkbox)
            local label = g.lang == "Japanese" and "保護" or "LOCK"
            checkbox:SetText("{ol}" .. (locked and "{#FFCC00}" or "{#999999}") .. label)
        end
        -- カードのほうは**灰色にするだけ**で示す。
        --
        -- 鍵の絵も足そうとしたが、実機で次のどれも描画されなかった。同じ箱に足した
        -- richtext の文字は出るので、配置ではなく画像の出し方の問題。素でも鍵の画像は
        -- {img ...} に一度も使われていない(使われているのはアイコン系だけ)。
        -- **同じ順で試し直さないこと。**
        --   1. スロットへ picture を足す
        --   2. スロットへ richtext を足して {img lock_icon_s}
        --   3. 箱へ picture を足して SetImage("locked_slot")
        -- まだ試していないのは、素の mixer.lua と同じく CreateIcon で作った
        -- **アイコン**へ SetImage する経路だけ。ただし素が画面を組み立て直すたびに
        -- 戻るので、戻し処理まで要る。
        local group = g.monster_card_changer_color_groups[color]
        local gbox = GET_CHILD_RECURSIVELY(monstercardslot, group .. "cardGbox")
        if gbox then
            -- **穴の無いテーブルにしてから回すこと。** ipairs は添字 1 が nil だと
            -- 1 回も回らないので、{nil, labelset} では labelset が処理されない
            local sets = {}
            local slotset = GET_CHILD(gbox, group .. "card_slotset")
            local labelset = GET_CHILD(gbox, group .. "card_labelset")
            if slotset then
                sets[#sets + 1] = slotset
            end
            if labelset then
                sets[#sets + 1] = labelset
            end
            local tone = locked and "FF555555" or "FFFFFFFF"
            for i = 0, g.monster_card_changer_slots_per_group - 1 do
                for _, set in ipairs(sets) do
                    local slot = set:GetSlotByIndex(i)
                    local icon = slot and slot:GetIcon()
                    if icon then
                        icon:SetColorTone(tone)
                    end
                end
            end
            AUTO_CAST(gbox)
            gbox:RemoveChild("mcc_lock") -- 旧版がカードの上へ出していた文字の後始末
        end
    end
end

-- 保護設定をログ用の文字列にする
function Monster_card_changer_color_text()
    local colors = Monster_card_changer_get_color_settings()
    local out = {}
    for _, color in ipairs(g.monster_card_changer_colors) do
        out[#out + 1] = string.format("%s=%s", color, tostring(colors[color]))
    end
    return table.concat(out, " ")
end

-- slot_no は 1〜12
function Monster_card_changer_is_protected(slot_no)
    local color = g.monster_card_changer_slot_colors[slot_no]
    if not color then
        return false
    end
    return Monster_card_changer_get_color_settings()[color] == 1
end

-- カードレベルは exp から引き直す。素も GETMYCARD_INFO の戻り値をそのまま使わず
-- prop:GetLevel(exp) で計算し直している(EQUIP_CARDSLOT_INFO_OPEN / _GETMYCARD_INFO)ので、
-- 倉庫やインベントリのアイテムの Level と突き合わせるときはこちらを使うこと。
function Monster_card_changer_card_level(cls_id, card_exp)
    if not cls_id or cls_id == 0 then
        return 0
    end
    local prop = geItemTable.GetProp(cls_id)
    if not prop then
        return 0
    end
    local ok, lv = pcall(function()
        return prop:GetLevel(card_exp or 0)
    end)
    if ok and lv then
        return tonumber(lv) or 0
    end
    return 0
end

-- 今選んでいるプリセット番号(0 起点)。
-- drop_list:GetSelItemKey() ではなくフレームの PAGE を正とする。
-- PAGE は Monster_card_changer_select_preset が押下のたびに必ず書くので、
-- ドロップリスト側の選択状態がずれていてもプリセットを取り違えない。
function Monster_card_changer_current_page()
    local presets = g.monster_card_changer_settings and g.monster_card_changer_settings.presets
    local count = presets and #presets or 0
    local monster_card_changer = ui.GetFrame(addon_name_lower .. "monster_card_changer")
    if monster_card_changer then
        local page = monster_card_changer:GetUserIValue("PAGE")
        if page and page >= 0 and page < count then
            return page
        end
    end
    local monstercardpreset = ui.GetFrame("monstercardpreset")
    local drop_list = monstercardpreset and GET_CHILD(monstercardpreset, "drop_list")
    if drop_list then
        local page = tonumber(drop_list:GetSelItemKey())
        if page then
            return page
        end
    end
    return 0
end

function monster_card_changer_on_init()
    if not g.monster_card_changer_settings then
        Monster_card_changer_load_settings()
    end
    local old_func = g.settings.monster_card_changer.old_init_func
    if _G[old_func] then
        return
    end
    if g.settings.monster_card_changer.use == 0 then
        Monster_card_changer_not_use()
        return
    end
    if g.get_map_type() == "City" then
        Monster_card_changer_inventory_frame_init()
        -- 2026-12-25 のパッチより前は、ここで CARD_PRESET_CHANGE_NAME_EXEC と CARD_PRESET_LOAD にも
        -- フックを掛けていた。**新しい素では掛けないこと。**
        --   * CARD_PRESET_CHANGE_NAME_EXEC は、カード帳(monstercardslot)の「プリセット」タブで
        --     ゲーム側のプリセットの名前を変えるときにも呼ばれる(monstercardpreset.lua の
        --     CARD_PRESET_CHANGE_NAME)。横取りすると素の名前変更が MCC のプリセットの名前変更に
        --     化ける。MCC の名前変更は、MCC の窓の nameBtn を自前の関数へ付け替えて行う。
        --   * CARD_PRESET_LOAD は monstercardslot だけを描き直すようになり、monstercardpreset を
        --     開いたり描き直したりしなくなった。描き直し返す理由が無い。
        g.setup_hook(Monster_card_changer_MONSTERCARDSLOT_FRAME_CLOSE, "MONSTERCARDSLOT_FRAME_CLOSE")
    end
end

-- 新しいカード帳(2026-12-25 のパッチ以降)かどうか。
-- 見分け方は IMC が ui.ipf/uiscp/addon_compatibility.lua(nexus116CardInit)で使っているのと同じく、
-- monstercardslot に「プリセット」タブ(f1CardPresets)があるかで見る。
-- 新しい窓では applyBtn は**素のプリセット適用ボタン**(CARD_PRESET_APPLY_PRESET)なので、
-- 書き換えると素の機能が壊れる。
function Monster_card_changer_is_new_cardslot()
    local monstercardslot = ui.GetFrame("monstercardslot")
    return monstercardslot ~= nil and monstercardslot:GetChild("f1CardPresets") ~= nil
end

-- MCC の窓(素の monstercardpreset を土台に借りている)を閉じる。
-- 素の MONSTERCARDPRESET_FRAME_CLOSE は、新しい素ではカード帳を「現在の装備」タブへ戻すだけで
-- monstercardpreset を閉じない(monstercardpreset.lua)。なので閉じるのはこちらで行う。
-- RunUpdateScript からも呼ぶので 0 を返して止める。
function Monster_card_changer_close_preset()
    local monstercardpreset = ui.GetFrame("monstercardpreset")
    if monstercardpreset and monstercardpreset:IsVisible() == 1 then
        ui.CloseFrame("monstercardpreset")
        g.vlog("[MCC] MCC の窓を閉じた")
    end
    Monster_card_changer_unhide_preset(monstercardpreset)
    return 0
end

-- CC Helper の自動処理(搬入の REMOVE / 搬出の EQUIP)の間だけ、MCC の窓を画面の外へ出しておく。
-- 窓は閉じない(IsVisible のまま)。MCC の処理は窓が開いていることを前提に動く所がある
-- (Monster_card_changer_preset_card_set は閉じていたら描かない)ので、見えない所へ動かすだけにする。
-- 元の位置は覚えておき、閉じるときに戻す(戻さないと、次に手で開いたときも画面の外に出る)。
function Monster_card_changer_hide_preset(frame)
    if not frame then
        return
    end
    if not g.monster_card_changer_hidden_pos then
        g.monster_card_changer_hidden_pos = {frame:GetX(), frame:GetY()}
    end
    -- 素の monstercardpreset.xml は layout_gravity="center center" なので、そのままだと SetOffset は
    -- 画面中央からの距離として読まれる。控えた GetX/GetY(画面左上からの座標)と基準をそろえるため、
    -- 隠すときも戻すときも先に左上基準にする(Monster_card_changer_place_preset_frame も左上基準)
    frame:SetGravity(ui.LEFT, ui.TOP)
    frame:SetOffset(ui.GetClientInitialWidth() + 200, frame:GetY())
    g.vlog("[MCC] CC Helper の自動処理なので窓を画面の外へ出した(元の位置 %d,%d)",
        g.monster_card_changer_hidden_pos[1], g.monster_card_changer_hidden_pos[2])
end

function Monster_card_changer_unhide_preset(frame)
    local pos = g.monster_card_changer_hidden_pos
    if not pos then
        return
    end
    g.monster_card_changer_hidden_pos = nil
    if frame then
        frame:SetGravity(ui.LEFT, ui.TOP)
        frame:SetOffset(pos[1], pos[2])
        g.vlog("[MCC] 窓を元の位置へ戻した %d,%d", pos[1], pos[2])
    end
end

-- カード帳が閉じられたら MCC の窓も一緒に閉じる。
-- 旧い素の MONSTERCARDSLOT_CLOSE は monstercardpreset も閉じていたが、新しい素は閉じない
-- (monstercardslot.lua の MONSTERCARDSLOT_CLOSE / MONSTERCARDSLOT_FRAME_CLOSE)。
-- MONSTERCARDSLOT_FRAME_CLOSE は monstercardslot.xml の CloseScp なので、× でも ESC でも通る。
function Monster_card_changer_MONSTERCARDSLOT_FRAME_CLOSE(...)
    local origin = g.FUNCS["MONSTERCARDSLOT_FRAME_CLOSE"]
    local result = nil
    if origin then
        result = origin(...)
    end
    if g.settings.monster_card_changer.use ~= 0 then
        Monster_card_changer_close_preset()
    end
    return result
end

-- MCC の窓のカード 12 枠を空にする。
-- 旧い素の CARD_PRESET_CLEAR_SLOT(frame) は「全部空にする」だったが、新しい素では
-- CARD_PRESET_CLEAR_SLOT(group, groupSlotIndex) = **ゲーム側プリセットの 1 枠を空にしてサーバーへ保存する**
-- 関数に変わった(monstercardpreset.lua)。呼ぶとゲームのプリセットを書き換えうるので使わない。
-- 描画だけを行う素の CARD_SLOT_RENDER(frame, group, index, ...)(monstercardslot.lua)を、
-- 枠ごとに呼んで空にする。CARD_SLOT_RENDER は frame を引数で受け取り、
-- <group>cardGbox / <group>card_slotset / <group>card_labelset を引くだけなので、
-- 同じ名前の部品を持つ monstercardpreset にもそのまま使える。
function Monster_card_changer_clear_preset_view(frame)
    if not frame then
        return
    end
    if type(CARD_SLOT_RENDER) ~= "function" then
        if not g.monster_card_changer_render_warned then
            g.monster_card_changer_render_warned = true
            g.vlog("{#FF6347}[MCC] 素の CARD_SLOT_RENDER が無いので、MCC のプリセットの中身を表示できない{/}")
        end
        return
    end
    for i = 0, g.monster_card_changer_slot_count - 1 do
        local group = CARD_SLOT_GET_GROUP_NAME(i)
        CARD_SLOT_RENDER(frame, group, CARD_SLOT_GET_GROUP_SLOT_INDEX(group, i))
    end
end

-- MCC の窓の 1 枠(slot_no は 1〜12)へカードを描く。サーバーへは何も送らない。
-- 旧い素の _CARD_PRESET_SLOT_EQUIP(slotIndex, ...) の置き換え(新しい素では消えた)。
-- 色(グループ)はカードの CardGroupName ではなく**枠の位置**から決める。
-- 書き込むプリセットの並びも枠の位置なので、表示もそれに揃える。
function Monster_card_changer_render_preset_slot(frame, slot_no, card_id, card_lv, card_exp)
    if not frame or type(CARD_SLOT_RENDER) ~= "function" then
        return
    end
    local group = CARD_SLOT_GET_GROUP_NAME(slot_no - 1)
    CARD_SLOT_RENDER(frame, group, CARD_SLOT_GET_GROUP_SLOT_INDEX(group, slot_no - 1), card_id, card_lv, card_exp)
end

-- 色の保護チェックボックスを探す。新しい窓では <group>cardGbox の子、旧い窓では窓の直下に置く。
function Monster_card_changer_find_checkbox(monstercardslot, color)
    if not monstercardslot then
        return nil
    end
    local group = g.monster_card_changer_color_groups[color]
    local gbox = group and GET_CHILD_RECURSIVELY(monstercardslot, group .. "cardGbox")
    local checkbox = gbox and GET_CHILD(gbox, color)
    if checkbox then
        return checkbox
    end
    return GET_CHILD(monstercardslot, color)
end

-- MCC の窓をカード帳と重ならない位置へ動かす。
-- 新しいカード帳はキャラクター情報(status)の右隣に、インベントリの手前まで幅を取って
-- 置かれる(monstercardslot.lua の MONSTERCARDSLOT_F1_POSITION / status.lua の STATUS_F1_POSITION_GEAR)。
-- monstercardpreset.xml は画面中央 +160 のままなので、放っておくとカード帳の上に重なる。
-- 置く先は「カード帳の左(キャラクター情報の上)」→「カード帳の右」の順に試し、
-- どちらにも収まらなければ素の位置のままにする。
function Monster_card_changer_place_preset_frame()
    -- 画面の外へ出しているときは動かさない(Monster_card_changer_hide_preset)
    if g.monster_card_changer_hidden_pos then
        return 0
    end
    local monstercardpreset = ui.GetFrame("monstercardpreset")
    local monstercardslot = ui.GetFrame("monstercardslot")
    if not monstercardpreset or monstercardpreset:IsVisible() == 0 or not monstercardslot or
        monstercardslot:IsVisible() == 0 then
        return 0
    end
    local bg = GET_CHILD(monstercardpreset, "bg")
    local width = monstercardpreset:GetWidth()
    -- 窓は 600 幅だが、見えている bg は中央寄せの 550 幅。左右の透明な余白ぶんだけ寄せてよい
    local pad = bg and math.floor((width - bg:GetWidth()) / 2) or 0
    local scale = tonumber(monstercardslot:GetUserValue("F1_CARD_SCALE")) or
                      tonumber(monstercardslot:GetUserValue("F1_GEAR_SCALE")) or 1
    local slot_x = monstercardslot:GetX()
    local slot_right = slot_x + math.floor(monstercardslot:GetWidth() * scale)
    local client_width = ui.GetClientInitialWidth()
    local gap = 8
    local x = nil
    local where = "素の位置"
    if slot_x - gap - (width - pad) >= 0 then
        x = slot_x - gap - (width - pad)
        where = "カード帳の左"
    elseif slot_right + gap - pad + width <= client_width then
        x = slot_right + gap - pad
        where = "カード帳の右"
    end
    if x then
        monstercardpreset:SetGravity(ui.LEFT, ui.TOP)
        monstercardpreset:SetOffset(x, monstercardslot:GetY())
    end
    g.vlog("[MCC] 窓の位置: %s x=%s カード帳 x=%d〜%d scale=%s 画面幅=%d", where, tostring(x), slot_x,
        slot_right, tostring(scale), client_width)
    return 0
end

function Monster_card_changer_not_use()
    local inventory = ui.GetFrame('inventory')
    local mcc = GET_CHILD(inventory, "mcc")
    if mcc then
        DESTROY_CHILD_BYNAME(inventory, "mcc")
        g.inventory_toolbar_layout()
    end
    local monster_card_changer = ui.GetFrame(addon_name_lower .. "monster_card_changer")
    if monster_card_changer then
        ui.DestroyFrame(monster_card_changer:GetName())
    end
    local monstercardslot = ui.GetFrame("monstercardslot")
    -- 新しい窓の applyBtn は素のプリセット適用ボタンなので触らない(Monster_card_changer_is_new_cardslot)
    if not Monster_card_changer_is_new_cardslot() then
        local applyBtn = GET_CHILD(monstercardslot, "applyBtn")
        if applyBtn then
            applyBtn:SetEventScript(ui.LBUTTONUP, "MONSTERCARDPRESET_FRAME_OPEN")
        end
    end
    local monstercardpreset = ui.GetFrame('monstercardpreset')
    -- MCC が付け替えた close / nameBtn を素の割り当てへ戻す(monstercardpreset.xml の LBtnUpScp)
    local close_btn = GET_CHILD(monstercardpreset, "close")
    if close_btn then
        close_btn:SetEventScript(ui.LBUTTONUP, "MONSTERCARDPRESET_FRAME_CLOSE()")
    end
    local name_btn = GET_CHILD(monstercardpreset, "nameBtn")
    if name_btn then
        name_btn:SetEventScript(ui.LBUTTONUP, "CARD_PRESET_CHANGE_NAME")
    end
    Monster_card_changer_close_preset()
    Monster_card_changer_compact_preset(monstercardpreset, false)
    local preset_list = GET_CHILD_RECURSIVELY(monstercardpreset, "preset_list")
    preset_list:ShowWindow(1)
    local saveBtn = GET_CHILD_RECURSIVELY(monstercardpreset, "saveBtn")
    saveBtn:ShowWindow(1)
    local applyBtn = GET_CHILD_RECURSIVELY(monstercardpreset, "applyBtn")
    applyBtn:ShowWindow(1)
    local drop_list = GET_CHILD(monstercardpreset, 'drop_list')
    if drop_list then
        monstercardpreset:RemoveChild("drop_list")
    end
    local save_btn = GET_CHILD(monstercardpreset, 'save_btn')
    if save_btn then
        monstercardpreset:RemoveChild("save_btn")
    end
    local unequip = GET_CHILD(monstercardpreset, 'unequip')
    if unequip then
        monstercardpreset:RemoveChild("unequip")
    end
    local equip = GET_CHILD(monstercardpreset, 'equip')
    if equip then
        monstercardpreset:RemoveChild("equip")
    end
    local auto_close = GET_CHILD(monstercardpreset, 'mcc_auto_close')
    if auto_close then
        monstercardpreset:RemoveChild("mcc_auto_close")
    end
    local monstercardslot = ui.GetFrame('monstercardslot')
    for _, color in ipairs(g.monster_card_changer_colors) do
        local check_box = GET_CHILD(monstercardslot, color)
        if check_box then
            monstercardslot:RemoveChild(color)
        end
        -- 灰色と鍵も素の見た目へ戻す
        local group = g.monster_card_changer_color_groups[color]
        local gbox = GET_CHILD_RECURSIVELY(monstercardslot, group .. "cardGbox")
        if gbox then
            -- 新しい窓ではチェックボックスを色の箱の中に置いている
            if GET_CHILD(gbox, color) then
                gbox:RemoveChild(color)
            end
            local sets = {}
            local slotset = GET_CHILD(gbox, group .. "card_slotset")
            local labelset = GET_CHILD(gbox, group .. "card_labelset")
            if slotset then
                sets[#sets + 1] = slotset
            end
            if labelset then
                sets[#sets + 1] = labelset
            end
            for i = 0, g.monster_card_changer_slots_per_group - 1 do
                for _, set in ipairs(sets) do
                    local slot = set:GetSlotByIndex(i)
                    local icon = slot and slot:GetIcon()
                    if icon then
                        icon:SetColorTone("FFFFFFFF")
                    end
                end
            end
            gbox:RemoveChild("mcc_lock")
        end
    end
end

-- MCC の窓の nameBtn(ペンのボタン)。MCC のプリセット(設定ファイル側)の名前を変える。
-- 旧版は素の CARD_PRESET_CHANGE_NAME_EXEC を横取りしていたが、新しい素ではカード帳の
-- 「プリセット」タブ(ゲーム側のプリセット)の名前変更も同じ関数を通るので、横取りすると
-- そちらが壊れる。**ボタンの割り当てを自前の関数へ付け替えて、素の関数には触らない。**
-- 入力欄の出し方は素の CARD_PRESET_CHANGE_NAME(monstercardpreset.lua)と同じ。
function Monster_card_changer_change_name()
    local page = Monster_card_changer_current_page()
    local preset = g.monster_card_changer_settings.presets[page + 1]
    local inputstring = ui.GetFrame("inputstring")
    if inputstring then
        inputstring:SetUserValue("InputType", "InputNameForChange")
    end
    INPUT_STRING_BOX(ClMsg("ChangeAncientDefenseDeckTabName"), "Monster_card_changer_change_name_exec",
        preset and preset.name or "", 0, 16)
    g.vlog("[MCC] 名前変更の入力欄を開いた プリセット %d", page + 1)
end

-- 引数の受け方は素の CARD_PRESET_CHANGE_NAME_EXEC(input, ctrl) と同じ
-- (Enter で呼ばれると ctrl が入力欄 inputstr になる)。
function Monster_card_changer_change_name_exec(input, ctrl)
    if ctrl and ctrl:GetName() == "inputstr" then
        input = ctrl
    end
    local name_str = TRIM_STRING_WITH_SPACING(GET_INPUT_STRING_TXT(input))
    if name_str == '' then
        ui.SysMsg(ClMsg('InvalidStringOrUnderMinLen'))
        return
    end
    local page = Monster_card_changer_current_page()
    g.monster_card_changer_settings.presets[page + 1].name = name_str
    Monster_card_changer_save_settings()
    input:ShowWindow(0)
    g.vlog("[MCC] プリセット %d の名前を変更: %s", page + 1, name_str)
    local monster_card_changer = ui.GetFrame(addon_name_lower .. "monster_card_changer")
    if not monster_card_changer then
        return
    end
    AUTO_CAST(monster_card_changer)
    monster_card_changer:SetUserValue("PAGE", page)
    Monster_card_changer_preset_open(monster_card_changer)
end

function Monster_card_changer_inventory_frame_init()
    local inventory = ui.GetFrame('inventory')
    -- 置き場所はタイトル帯(g.inventory_toolbar_layout が並べる)
    local mcc = inventory:CreateOrGetControl("button", "mcc", 0, 0, 30, 30)
    AUTO_CAST(mcc)
    mcc:SetSkinName("test_red_button")
    mcc:SetTextAlign("right", "center")
    mcc:SetText("{img monsterbtn_image 28 23}{/}")
    mcc:SetTextTooltip(g.lang == "Japanese" and "{ol}カード自動搬出入、自動着脱{/}" or
                           "{ol}Automatic card loading/unloading, automatic insertion/removal{nl}")
    mcc:SetEventScript(ui.LBUTTONUP, "Monster_card_changer_monstercardpreset_open")
    g.inventory_toolbar_layout()
    -- 旧い窓の applyBtn は「プリセット窓を開く」ボタンだったので MCC の窓の開閉へ付け替えていた。
    -- **新しい窓では付け替えないこと。** applyBtn は素のプリセット適用(CARD_PRESET_APPLY_PRESET)に
    -- なっており、書き換えると素の機能が壊れる(IMC も addon_compatibility.lua の nexus116CardInit で
    -- 本家向けに元へ戻している)。新しい窓では MCC の窓はインベントリの mcc ボタンからだけ開く。
    if Monster_card_changer_is_new_cardslot() then
        if not g.monster_card_changer_new_ui_logged then
            g.monster_card_changer_new_ui_logged = true
            g.vlog("[MCC] 新しいカード帳なので applyBtn は書き換えない(開くのはインベントリの mcc ボタン)")
        end
        return
    end
    local monstercardslot = ui.GetFrame("monstercardslot")
    local applyBtn = GET_CHILD(monstercardslot, "applyBtn")
    AUTO_CAST(applyBtn)
    applyBtn:SetEventScript(ui.LBUTTONUP, "Monster_card_changer_toggle_preset")
end

-- カードスロット画面の「プリセット」ボタン。
-- **開いているときは プリセットだけ 閉じること。** ここでインベントリ側のボタンと同じ
-- MONSTERCARDSLOT_CLOSE を呼ぶと、カード装着の窓ごと消えてしまう
-- (goddesscardslot も巻き込む)。素の applyBtn も MONSTERCARDPRESET_FRAME_OPEN を
-- 割り当てているだけで、カード装着の窓は閉じない。
-- **旧いカード帳でだけ使う。** 新しいカード帳の applyBtn は素のプリセット適用ボタンなので
-- ここへは付け替えない(Monster_card_changer_inventory_frame_init)。
function Monster_card_changer_toggle_preset()
    local monstercardpreset = ui.GetFrame("monstercardpreset")
    if monstercardpreset and monstercardpreset:IsVisible() == 1 then
        -- 閉じたことを覚えておく。確認のポーリング中は RequestCardPreset を投げており、
        -- 素の CARD_PRESET_LOAD が応答のたびに無条件で ui.OpenFrame を呼ぶので、
        -- 覚えておかないと勝手に開き直る
        g.monster_card_changer_closed_by_user = 1
        Monster_card_changer_close_preset()
        return
    end
    Monster_card_changer_monstercardpreset_open()
end

-- カード帳(monstercardslot)を開かずに MCC の窓だけで動くか。
-- 2026-12-25 のパッチでカード帳はキャラクター情報(status。左側の PIP 窓)の中に入り、
-- 素の MONSTERCARDSLOT_FRAME_OPEN は status を開くようになった。status とチーム倉庫は
-- どちらも左側の PIP 窓(素の xml の open="pip")で、status を開くと倉庫が閉じる。
-- MCC の EQUIP / REMOVE はサーバーへの要求(SCR_TX_APPLY_CARD_PRESET と倉庫の出し入れ)と
-- 設定ファイルの保護色だけで動き、カード帳は見た目と保護色のチェックボックスのためだけに
-- 開いていたので、倉庫が開いている間は開かない。monstercardpreset は PIP 窓ではないので開ける。
function Monster_card_changer_without_cardslot()
    local accountwarehouse = ui.GetFrame("accountwarehouse")
    return type(_G["MONSTERCARDSLOT_F1_EQUIPPED"]) == "function" and accountwarehouse ~= nil and
               accountwarehouse:IsVisible() == 1
end

-- カード帳を閉じる。**開いていないときは素を呼ばない。** 倉庫を開いたまま使っている間は
-- カード帳を開いていないので、閉じる処理(status の見た目を戻す)を走らせる理由が無い。
-- RunUpdateScript からも呼ぶので 0 を返す。
function Monster_card_changer_close_cardslot()
    local monstercardslot = ui.GetFrame("monstercardslot")
    if monstercardslot and monstercardslot:IsVisible() == 1 then
        MONSTERCARDSLOT_CLOSE()
    end
    return 0
end

-- hidden = 1: CC Helper の自動処理用。窓を画面の外で開く(Monster_card_changer_hide_preset)
function Monster_card_changer_monstercardpreset_open(is_cc_helper, hidden)
    local monstercardpreset = ui.GetFrame('monstercardpreset')
    -- 前回の自動処理で外へ出したままなら、まず戻す(手で開くときに見えなくならないように)
    if hidden ~= 1 then
        Monster_card_changer_unhide_preset(monstercardpreset)
    end
    if monstercardpreset:IsVisible() == 1 and is_cc_helper ~= 1 then
        -- 新しい素の MONSTERCARDSLOT_CLOSE は monstercardpreset を閉じないので、こちらも閉じる
        Monster_card_changer_close_cardslot()
        Monster_card_changer_close_preset()
        return
    end
    if Monster_card_changer_without_cardslot() then
        g.vlog("[MCC] 倉庫が開いているのでカード帳を開かずに MCC の窓だけ開く(保護: %s)",
            Monster_card_changer_color_text())
    else
        MONSTERCARDSLOT_FRAME_OPEN()
    end
    -- **窓を開くのはここで済ませる。** 以前は 1 秒後の描き直し(preset_card_set)の中で
    -- 開いていたので、1 秒以内に閉じると予約が後から発火して**開き直していた**。
    g.monster_card_changer_closed_by_user = nil
    ui.OpenFrame("monstercardpreset")
    monstercardpreset:ShowWindow(1)
    if hidden == 1 then
        Monster_card_changer_hide_preset(monstercardpreset)
    end
    local monster_card_changer = ui.CreateNewFrame("notice_on_pc", addon_name_lower .. "monster_card_changer", 0, 0, 0,
        0)
    AUTO_CAST(monster_card_changer)
    monster_card_changer:SetSkinName("None")
    monster_card_changer:SetVisible(1)
    Monster_card_changer_preset_open(monster_card_changer)
end

-- 素の monstercardpreset の大きさ(monstercardpreset.xml)。MCC で畳むときと戻すときに使う
g.monster_card_changer_preset_sizes = {
    frame = {600, 745},
    bg = {550, 380},
    pip4 = {550, 61},
    mainGbox = {600, 316}
}
-- MCC で使うときは、下半分の「適用効果」(optionGbox / optionBtn)を隠して窓を詰める。
-- 新しい素は適用効果をカード帳(monstercardslot)の側で出しており、monstercardpreset は
-- 素からはもう開かれない(MONSTERCARDPRESET_FRAME_OPEN の定義だけが残っている)ので、MCC では空の枠になっていた。
-- 窓は hittestframe なので、見えない下半分も裏へのクリックを塞ぐ。隠すだけでなく窓ごと縮める。
-- bg / pip4 / mainGbox は resizebyparent で窓と一緒に縮むので、縮めた後に元の大きさへ戻す。
-- compact = false で素の大きさへ戻す(Monster_card_changer_not_use)。
function Monster_card_changer_compact_preset(frame, compact)
    if not frame then
        return
    end
    for _, name in ipairs({"optionGbox", "optionBtn"}) do
        local ctrl = GET_CHILD(frame, name)
        if ctrl then
            ctrl:ShowWindow(compact and 0 or 1)
        end
    end
    local sizes = g.monster_card_changer_preset_sizes
    local height = compact and 390 or sizes.frame[2]
    if frame:GetHeight() ~= height then
        frame:Resize(sizes.frame[1], height)
        for _, name in ipairs({"bg", "pip4", "mainGbox"}) do
            local ctrl = GET_CHILD(frame, name)
            if ctrl then
                ctrl:Resize(sizes[name][1], sizes[name][2])
            end
        end
        local bg = GET_CHILD(frame, "bg")
        g.vlog("[MCC] 窓の大きさ %s: 窓=%dx%d bg=%s", compact and "詰めた" or "戻した", frame:GetWidth(),
            frame:GetHeight(), bg and (bg:GetWidth() .. "x" .. bg:GetHeight()) or "無")
    end
end

function Monster_card_changer_preset_open(monster_card_changer)
    local monstercardpreset = ui.GetFrame('monstercardpreset')
    Monster_card_changer_compact_preset(monstercardpreset, true)
    -- 前回の動作が残した ready を持ち越さない。CC Helper 連携は ready == 1 を合図に
    -- REMOVE を始めるので、古い値のまま開くと画面が整う前に動き出す。
    g.monster_card_changer_ready = nil
    Monster_card_changer_clear_preset_view(monstercardpreset)
    -- 素の close は MONSTERCARDPRESET_FRAME_CLOSE()(新しい素ではカード帳のタブを戻すだけで窓を閉じない)、
    -- nameBtn は CARD_PRESET_CHANGE_NAME(ゲーム側プリセットの名前変更)なので、どちらも付け替える
    local close_btn = GET_CHILD(monstercardpreset, "close")
    if close_btn then
        close_btn:SetEventScript(ui.LBUTTONUP, "Monster_card_changer_close_preset")
    end
    local name_btn = GET_CHILD(monstercardpreset, "nameBtn")
    if name_btn then
        name_btn:SetEventScript(ui.LBUTTONUP, "Monster_card_changer_change_name")
        name_btn:SetEnable(1)
    end
    monstercardpreset:RemoveChild("drop_list")
    local drop_list = monstercardpreset:CreateOrGetControl('droplist', 'drop_list', 45, 66, 178, 20)
    AUTO_CAST(drop_list)
    drop_list:SetSkinName('droplist_normal')
    drop_list:EnableHitTest(1)
    drop_list:SetTextAlign("center", "center")
    for i, preset_data in ipairs(g.monster_card_changer_settings.presets) do
        local preset_name = "{ol}" .. preset_data.name
        local scp = string.format("Monster_card_changer_select_preset(%d)", i - 1)
        drop_list:AddItem(i - 1, preset_name, 0, scp)
    end
    local item_num = monster_card_changer:GetUserIValue("PAGE")
    drop_list:SelectItem(item_num)
    local preset_list = GET_CHILD_RECURSIVELY(monstercardpreset, "preset_list")
    preset_list:ShowWindow(0)
    local saveBtn = GET_CHILD_RECURSIVELY(monstercardpreset, "saveBtn")
    saveBtn:ShowWindow(0)
    local save_btn = monstercardpreset:CreateOrGetControl("button", "save_btn", 340, 57, 70, 38)
    AUTO_CAST(save_btn)
    save_btn:SetText("{@st66b}SAVE")
    save_btn:SetSkinName("test_pvp_btn")
    save_btn:SetTextTooltip(g.lang == "Japanese" and
                                "{ol}現在装備中のカード情報を、現在のプリセットに呼び出します" or
                                "{ol}Load currently equipped card information{nl}into the current preset")
    save_btn:SetEventScript(ui.LBUTTONUP, "Monster_card_changer_msgbox")
    local unequip = monstercardpreset:CreateOrGetControl("button", "unequip", 480, 57, 70, 38)
    AUTO_CAST(unequip)
    unequip:SetText("{@st66b}REMOVE")
    unequip:SetSkinName("test_pvp_btn")
    local accountwarehouse = ui.GetFrame("accountwarehouse")
    if accountwarehouse:IsVisible() == 1 then
        unequip:SetTextTooltip(g.lang == "Japanese" and
                                   "{ol}現在装備中のカードを取り外し、倉庫へ搬入します{nl}保護した色はそのまま残します" or
                                   "{ol}Unequip currently equipped cards{nl}and transfer them to the warehouse{nl}Protected colors are kept")
    else
        unequip:SetTextTooltip(g.lang == "Japanese" and
                                   "{ol}現在装備中のカードを取り外します{nl}保護した色はそのまま残します" or
                                   "{ol}Unequip currently equipped cards{nl}Protected colors are kept")
    end
    unequip:SetEventScript(ui.LBUTTONUP, "Monster_card_changer_remove")
    local applyBtn = GET_CHILD_RECURSIVELY(monstercardpreset, "applyBtn")
    applyBtn:ShowWindow(0)
    local equip = monstercardpreset:CreateOrGetControl("button", "equip", 410, 57, 70, 38)
    AUTO_CAST(equip)
    equip:SetText("{@st66b}EQUIP")
    equip:SetSkinName("test_pvp_btn")
    equip:SetTextTooltip(
        g.lang == "Japanese" and
            "{ol}現在のプリセットへ、装備カードを変更します{nl}保護した色はそのまま残します" or
            "{ol}Change equipped cards to the current preset{nl}Protected colors are kept")
    equip:SetEventScript(ui.LBUTTONUP, "Monster_card_changer_equip_get_presetinfo")
    -- 動作後に画面を閉じるかどうか。元の MCC は必ず閉じていたが、処理が長くなったぶん
    -- 「何が起きたのか分からないまま閉じる」ようになったので切れるようにする。
    --
    -- 置き場所は**緑(STAT)の下、素の「適用効果」と同じ高さの右側**。
    -- 素の窓は bg が 550x380 で、上から題名の帯(〜61)・ボタンの帯(57〜95)・
    -- カード群(93〜353)と埋まっており、空いているのはこの帯しか無い。
    -- 題名の左へ置くと題名と重なる(実機で確認済み)。
    local auto_close = monstercardpreset:CreateOrGetControl("checkbox", "mcc_auto_close", 355, 348, 25, 25)
    AUTO_CAST(auto_close)
    auto_close:SetText(g.lang == "Japanese" and "{ol}終了後に閉じる" or "{ol}Close when done")
    auto_close:SetCheck(g.monster_card_changer_settings.auto_close or 0)
    auto_close:SetEventScript(ui.LBUTTONUP, "Monster_card_changer_auto_close_save")
    auto_close:SetTextTooltip(g.lang == "Japanese" and
                                  "{ol}動作が終わったらカード画面を自動で閉じます" or
                                  "{ol}Closes the card windows when the operation finishes")
    local monstercardslot = ui.GetFrame('monstercardslot')
    local color_settings = Monster_card_changer_get_color_settings()
    local card_colors = {{
        name = "red",
        x = 50,
        y = 70
    }, {
        name = "blue",
        x = 365,
        y = 70
    }, {
        name = "purple",
        x = 50,
        y = 210
    }, {
        name = "green",
        x = 365,
        y = 210
    }}
    local new_cardslot = Monster_card_changer_is_new_cardslot()
    for _, color_info in ipairs(card_colors) do
        local color_name = color_info.name
        local parent = monstercardslot
        local x, y = color_info.x, color_info.y
        if new_cardslot then
            -- 新しいカード帳は 4 色が縦に並ぶ 410x102 の箱(<group>cardGbox)で、左に色の宝石(13,42)と
            -- 「攻撃」などの見出し(40,40)、中央寄りにカード 3 枠がある(monstercardslot.xml)。
            -- 見出しの下の空きへ置く。箱の子にしておくと、強化・合成などでカード欄が隠れたときに一緒に隠れる。
            local group = g.monster_card_changer_color_groups[color_name]
            local gbox = GET_CHILD_RECURSIVELY(monstercardslot, group .. "cardGbox")
            if gbox then
                parent = gbox
                x, y = 10, 68
            end
            -- 旧い位置(窓の直下)に残っているものは消す
            if GET_CHILD(monstercardslot, color_name) then
                monstercardslot:RemoveChild(color_name)
            end
        end
        local checkbox = parent:CreateOrGetControl('checkbox', color_name, x, y, 25, 25)
        AUTO_CAST(checkbox)
        checkbox:SetEventScript(ui.LBUTTONUP, "Monster_card_changer_color_save")
        checkbox:SetEventScriptArgString(ui.LBUTTONUP, color_name)
        checkbox:SetCheck(color_settings[color_name])
        -- チェックボックスは 25x25 で何も書かれていないため、何のチェックなのかが
        -- 分からなかった。ラベルを付ける(色は保護中かどうかで変える)
        checkbox:SetText(g.lang == "Japanese" and "{ol}保護" or "{ol}LOCK")
        checkbox:SetTextTooltip(g.lang == "Japanese" and
                                    "{ol}チェックを入れると該当の色のカードを外しません{nl}EQUIP でも上書きしません" or
                                    "{ol}checked, cards of the specified color will not be unequipped{nl}EQUIP does not overwrite them either")
    end
    Monster_card_changer_update_protect_view()
    -- 動作中に開き直された場合に備えて、今の状態へ合わせる
    Monster_card_changer_set_controls_enable(g.monster_card_changer_busy_flag and 0 or 1)
    g.vlog("[MCC] 画面を開いた 保護: %s", Monster_card_changer_color_text())
    Monster_card_changer_save_settings()
    -- **開いた時点でプリセットのデータを読ませておくこと。** 素の
    -- MONSTERCARDPRESET_FRAME_OPEN も開くときに RequestCardPreset を呼んでいる。
    -- これを省くと、最初の EQUIP / REMOVE の書き込み確認だけ何秒待っても通らない
    -- (実機で 2 回とも「画面を開いてから最初の 1 回」だけ失敗していた)。
    RequestCardPreset(g.monster_card_changer_scratch_page)
    -- 窓は monstercardpreset_open の側で同期に開くようにしたので、待つ理由は無い。
    -- 新しい素の CARD_PRESET_LOAD は monstercardslot(のプリセットタブ)しか描かないので、
    -- 上の RequestCardPreset の応答で MCC の窓の中身が上書きされることはもう無い。
    monster_card_changer:RunUpdateScript("Monster_card_changer_preset_card_set", 0.1)
    -- カード帳は開いた後 0.1 秒刻みで自分の位置を決める(MONSTERCARDSLOT_F1_POSITION)ので、
    -- 決まってから MCC の窓をその隣へ動かす
    monster_card_changer:RunUpdateScript("Monster_card_changer_place_preset_frame", 0.3)
    return 0
end

-- CC Helper 連携へ「画面が整った」と伝える合図。
--
-- **終わった直後(3)を 1 へ書き戻さないこと。** 確認中に投げた RequestCardPreset の
-- 応答が終了処理の後から届くと、フックが画面を描き直しにきて合図まで戻してしまう。
-- CC Helper の待ちループは 0.1 秒周期なので、3 を見る前にこれが挟まると
-- REMOVE / EQUIP がもう一度丸ごと走りうる。
function Monster_card_changer_mark_ready()
    if g.monster_card_changer_ready == 3 then
        return
    end
    g.monster_card_changer_ready = 1
end

-- 選択中のプリセットの中身を画面へ描くだけ。**サーバーへは書き込まない。**
-- 以前はここで SetCardPreset(0, ...) を呼んでいたが、これは素の SAVE ボタンと同じ
-- サーバー保存なので、画面を開いたりプリセットを選び直すたびにゲーム標準のプリセットを
-- 潰していた。書き込むのは EQUIP / REMOVE を押したときだけにする。
function Monster_card_changer_preset_card_set(monster_card_changer)
    local monstercardpreset = ui.GetFrame("monstercardpreset")
    -- **閉じられていたら開き直さないこと。** 開くのは monstercardpreset_open の側。
    -- ここで開くと、開いた直後に閉じたとき 1 秒後のこの予約で開き直ってしまう。
    if not monstercardpreset or monstercardpreset:IsVisible() == 0 then
        -- CC Helper 連携はこの合図を待っているので、描かなくても立てる
        Monster_card_changer_mark_ready()
        return 0
    end
    Monster_card_changer_clear_preset_view(monstercardpreset)
    local page = Monster_card_changer_current_page()
    local preset = g.monster_card_changer_settings.presets[page + 1]
    if preset and preset.slots then
        for i = 1, g.monster_card_changer_slot_count do
            local slot_data = preset.slots[i]
            local card_id = slot_data and slot_data.card_id or 0
            if card_id ~= 0 then
                local card_exp = slot_data.card_exp or 0
                local card_lv = Monster_card_changer_card_level(card_id, card_exp)
                if card_lv == 0 then
                    card_lv = tonumber(slot_data.card_lv) or 1
                end
                Monster_card_changer_render_preset_slot(monstercardpreset, i, card_id, card_lv, card_exp)
            end
        end
    end
    Monster_card_changer_mark_ready()
    return 0
end

function Monster_card_changer_select_preset(page)
    local monster_card_changer = ui.GetFrame(addon_name_lower .. "monster_card_changer")
    AUTO_CAST(monster_card_changer)
    monster_card_changer:SetUserValue("PAGE", page)
    monster_card_changer:RunUpdateScript("Monster_card_changer_preset_card_set", 0.1)
end

function Monster_card_changer_msgbox()
    local msg = g.lang == "Japanese" and
                    "現在装備中のカード情報を、プリセットに登録しますか？" or
                    "Do you want to save the currently equipped cards to the preset?"
    local yes_scp = string.format("Monster_card_changer_save_preset()")
    ui.MsgBox(msg, yes_scp, "None")
end

function Monster_card_changer_save_preset()
    local page = Monster_card_changer_current_page()
    local preset = g.monster_card_changer_settings.presets[page + 1]
    if not preset then
        return
    end
    local monstercardpreset = ui.GetFrame("monstercardpreset")
    Monster_card_changer_clear_preset_view(monstercardpreset)
    local slots_settings = preset.slots
    for i = 1, g.monster_card_changer_slot_count do
        local card_id, card_lv, card_exp = GETMYCARD_INFO(i - 1)
        local level = Monster_card_changer_card_level(card_id, card_exp)
        if level == 0 then
            level = card_lv or 0
        end
        if slots_settings[i] then
            slots_settings[i].card_id = card_id
            slots_settings[i].card_exp = card_exp
            slots_settings[i].card_lv = level
        end
        if card_id ~= 0 then
            Monster_card_changer_render_preset_slot(monstercardpreset, i, card_id, level, card_exp)
        end
    end
    g.vlog("[MCC] SAVE: プリセット %d へ保存", page + 1)
    Monster_card_changer_save_settings()
end

function Monster_card_changer_auto_close_save(monstercardpreset, checkbox)
    g.monster_card_changer_settings.auto_close = checkbox:IsChecked()
    Monster_card_changer_save_settings()
    g.vlog("[MCC] 終了後に閉じる=%s", tostring(g.monster_card_changer_settings.auto_close))
end

function Monster_card_changer_color_save(monstercardslot, checkbox, check_name)
    local is_check = checkbox:IsChecked()
    Monster_card_changer_get_color_settings()[check_name] = is_check
    Monster_card_changer_save_settings()
    -- 押した直後の見た目と、保存した値の両方を出す。食い違っていれば
    -- 「外したはずなのに外れていない」の原因がどちら側かが分かる。
    Monster_card_changer_update_protect_view()
    g.vlog("[MCC] 色の保護 %s: 見た目=%s 保存後: %s", tostring(check_name),
        tostring(checkbox:IsChecked()), Monster_card_changer_color_text())
end

-- 適用するプリセットの中身を組み立てる。
--
-- **空き枠にも 0 を入れて必ず 12 要素にすること。** 素の CARD_PRESET_GET_CARD_EXP_LIST と
-- 同じで、リストの位置がそのままスロット番号になる。詰めると後ろのカードが前の色の枠へ
-- ずれ込み、紫のカードが赤の枠へ入る。
--
-- mode = "remove" … 保護色以外を空にする
-- mode = "equip"  … 保護色以外をプリセットの内容にする
--
-- どちらも保護色の枠には「今装備しているカード」を書き戻す。SCR_TX_APPLY_CARD_PRESET は
-- 12 枠を丸ごと差し替える命令で、一部の枠だけ適用する手段は素にも無いため、現状を
-- 書き戻すことでしか保護は成立しない。色チェックを外す側のリストにだけ効かせても、
-- 適用そのものは全枠を対象にするので保護色まで外れてしまう。
function Monster_card_changer_build_preset(mode, page)
    local card_list = {}
    local exp_list = {}
    local slots = nil
    -- 枠ごとに「実際に押さえたカード」を引けるようにする
    local found = {}
    if mode == "equip" then
        local preset = g.monster_card_changer_settings.presets[page + 1]
        slots = preset and preset.slots
        for _, data in ipairs(g.monster_card_changer_cardlist or {}) do
            -- 既に着いているぶん(equipped)も「押さえた」扱い。装備中のカードは
            -- 手元に無いので guid が付かないが、書き戻さないと外れてしまう
            if data.slot_no and (data.guid or data.equipped) then
                found[data.slot_no] = data
            end
        end
    end
    local missing = 0
    for i = 1, g.monster_card_changer_slot_count do
        local card_id = 0
        local card_exp = 0
        if Monster_card_changer_is_protected(i) then
            local id, lv, exp = GETMYCARD_INFO(i - 1)
            card_id = id or 0
            card_exp = exp or 0
        elseif slots and slots[i] and (slots[i].card_id or 0) ~= 0 then
            local data = found[i]
            if data then
                -- **押さえたカードの実際の経験値を書くこと。** プリセットに保存された
                -- 経験値をそのまま書くと、レベルが違うカードしか手元に無いときに
                -- 「持っていないカード」を要求することになり、その枠は空のままになる
                -- (実機で踏んだ: Lv10 を 3 枚要求したが Lv1 が 2 枚しか無く、
                --  青が 1 枚だけ着いて 2 枠が空になった)。
                card_id = data.cls_id
                card_exp = data.found_exp or 0
            else
                -- 手元に無いカードは要求しない。空のままにして数だけ数える
                missing = missing + 1
            end
        end
        card_list[i] = card_id
        exp_list[i] = card_exp
    end
    if missing > 0 then
        g.vlog("[MCC] 手元に見つからないカードが %d 枚あるので、その枠は空のまま適用する", missing)
        ui.SysMsg(g.lang == "Japanese" and
                      string.format("{#FFCC00}[MCC]カードが %d 枚見つからないため、その枠は空のままです",
                          missing) or
                      string.format("{#FFCC00}[MCC]%d card(s) not found; those slots stay empty", missing))
    end
    return card_list, exp_list
end

-- 書き込んだ内容が作業用プリセットに載ったかを見る。
-- GetCardPresetInfo が更新されるのはサーバーが CARD_PRESET_LOAD で返してきたときだけ
-- なので、**これはサーバー側の状態の確認になっている**（実機で確認）。
function Monster_card_changer_preset_matches(card_list)
    local info = equipcard.GetCardPresetInfo(g.monster_card_changer_scratch_page)
    local seen = {}
    if info ~= nil then
        local count = info:Count()
        for i = 0, count - 1 do
            local element = info:Element(i)
            local slot_no = element.slot_idx
            -- 12 枠の外は見なかったことにする。ここで false を返す作りにすると、
            -- 想定外の枠が 1 つ返るだけで**永久に一致せず機能ごと使えなくなる**。
            if slot_no and slot_no >= 1 and slot_no <= g.monster_card_changer_slot_count then
                if card_list[slot_no] ~= element.class_id then
                    return false
                end
                seen[slot_no] = true
            end
        end
    end
    for i = 1, g.monster_card_changer_slot_count do
        if card_list[i] ~= 0 and not seen[i] then
            return false
        end
    end
    return true
end

-- 作業用プリセットへ書き込み、**サーバーに載ったのを確かめてから**適用する。
--
-- 実機で確かめた事実（推測で書き換えないこと）:
--
--   * SetCardPreset は手元のキャッシュを更新しない。**送るだけ**。
--   * equipcard.GetCardPresetInfo が更新されるのは、サーバーが CARD_PRESET_LOAD で
--     返してきたときだけ。つまり RequestCardPreset を挟んだ読み戻しは、
--     **本物のサーバー確認になっている**。
--   * 保存の確定には時間がかかる。5 秒では足りないことがある（1 回目の REMOVE で
--     時間切れになった）。
--
-- **書き込みの直後に適用を送ってはいけない。** 確定前に適用が届くと、サーバーは古い
-- 作業用プリセットを適用する。空なら「1 枚も装備されない」になる（実機で踏んだ:
-- 倉庫から 9 枚出したのに 9 枠とも意図と違う状態で終わった）。元の実装が動いていたのは、
-- 書き込みから適用まで人が押す数秒ぶんの間が空いていたからにすぎない。
function Monster_card_changer_write_preset(card_list, exp_list, next_func)
    local monster_card_changer = ui.GetFrame(addon_name_lower .. "monster_card_changer")
    if not monster_card_changer then
        -- 窓を閉じられた後。書き込みも適用もせずに終わる（中途半端に適用しない）。
        -- ready を 3 にしないと CC Helper 連携の待ち合わせが終わらないので、
        -- 必ず終了処理を通す。
        g.vlog("[MCC] 作業用フレームが無いので中止")
        Monster_card_changer_end_of_operation(nil)
        return
    end
    -- 適用の結果を**実際の装備状態**で確かめるために控えておく
    g.monster_card_changer_applied = card_list
    SetCardPreset(g.monster_card_changer_scratch_page, card_list, exp_list)
    g.monster_card_changer_pending = {
        list = card_list,
        next_func = next_func,
        deadline = imcTime.GetAppTime() + 15.0,
        next_request = 0
    }
    -- 刻みを詰めても待たずに進むことはない(下の confirm_preset は一致するまで 1 を
    -- 返し続ける)。サーバーへの問い合わせ直しは pending.next_request で別に 1.5 秒へ
    -- 絞ってあるので、刻みを短くしても要求は増えない。
    monster_card_changer:RunUpdateScript("Monster_card_changer_confirm_preset", 0.1)
end

-- サーバーへ問い合わせ直しながら、書き込みが載るのを待つ。
-- 問い合わせは 1 回では足りない（保存が確定する前の内容が返ることがある）ので、
-- 一致するまで一定間隔で繰り返す。
function Monster_card_changer_confirm_preset(monster_card_changer)
    local pending = g.monster_card_changer_pending
    if not pending then
        monster_card_changer:StopUpdateScript("Monster_card_changer_confirm_preset")
        return 0
    end
    Monster_card_changer_alive()
    -- 利用者が閉じたなら閉じたままにする。旧い素の CARD_PRESET_LOAD は RequestCardPreset の
    -- 応答のたびに無条件で ui.OpenFrame を呼んでいたので、ここで畳み直していた。
    -- 新しい素は開き直さないが、残しても害は無いので保険として残す
    if g.monster_card_changer_closed_by_user then
        local monstercardpreset = ui.GetFrame("monstercardpreset")
        if monstercardpreset and monstercardpreset:IsVisible() == 1 then
            Monster_card_changer_close_preset()
        end
    end
    if Monster_card_changer_preset_matches(pending.list) then
        local next_func = pending.next_func
        g.monster_card_changer_pending = nil
        monster_card_changer:StopUpdateScript("Monster_card_changer_confirm_preset")
        g.vlog("[MCC] 作業用プリセット %d への書き込みを確認", g.monster_card_changer_scratch_page)
        _G[next_func](monster_card_changer)
        return 0
    end
    local now = imcTime.GetAppTime()
    if now > pending.deadline then
        g.monster_card_changer_pending = nil
        monster_card_changer:StopUpdateScript("Monster_card_changer_confirm_preset")
        -- **ここで適用しないこと。** 載っていないプリセットを適用すると、古い内容
        -- （多くは空）が適用されて、装備が意図せず全部外れる。
        g.vlog("[MCC] 作業用プリセットの書き込みを確認できないまま時間切れ。適用しない")
        ui.SysMsg(g.lang == "Japanese" and
                      "{#FF0000}[MCC]プリセットの保存が確認できませんでした。やり直してください" or
                      "{#FF0000}[MCC]Could not confirm the preset was saved. Please try again")
        Monster_card_changer_end_of_operation(monster_card_changer)
        return 0
    end
    if now >= pending.next_request then
        pending.next_request = now + 1.5
        RequestCardPreset(g.monster_card_changer_scratch_page)
    end
    return 1
end

-- 手元のインベントリを走査して、まだ guid が決まっていないカードに割り当てる。
-- レベルまで一致するものを先に押さえる。
--
-- allow_class_fallback を渡すと、余ったぶんを **ClassID だけで**拾う。カードレベルの
-- 取得元が食い違っていても「1 枚も拾えない」で止まらないための保険だが、**別のレベルの
-- 同じカードを掴む**ので無条件には使わない。
-- 搬入(REMOVE)では外したカードがサーバーから戻るのを待つ必要があるため、猶予を置いて
-- からしか許さない。早々に許すと、戻ってくる前に「装備していなかった同じカード」を
-- 倉庫へ入れてしまう。
function Monster_card_changer_resolve_guids(allow_class_fallback)
    local used = {}
    local rest = 0
    for _, data in ipairs(g.monster_card_changer_cardlist) do
        if data.guid then
            used[data.guid] = true
        elseif not data.equipped then
            -- 既に着いているぶんは探しに行かない(装備中のカードは手元に無い)
            rest = rest + 1
        end
    end
    if rest == 0 then
        return 0
    end
    local pool = {}
    local inv_list = session.GetInvItemList()
    local guid_list = inv_list:GetGuidList()
    local cnt = guid_list:Count()
    for i = 0, cnt - 1 do
        local guid = guid_list:Get(i)
        if not used[guid] then
            local inv_item = inv_list:GetItemByGuid(guid)
            local item_obj = inv_item and GetIES(inv_item:GetObject())
            if item_obj then
                pool[#pool + 1] = {
                    guid = guid,
                    cls_id = item_obj.ClassID,
                    lv = tonumber(TryGetProp(item_obj, "Level", 0)) or 0,
                    -- **実際の経験値まで控える。** 適用リストにはここで掴んだカードの
                    -- 経験値を書く必要がある(プリセットに保存された経験値を書くと、
                    -- 手元に無いカードを要求することになり、その枠は空のままになる)
                    exp = tonumber(TryGetProp(item_obj, "ItemExp", 0)) or 0
                }
            end
        end
    end
    -- 高いレベルから先に見る。レベルを見ない照合で「たまたま最初に見つかった Lv1」を
    -- 掴まないようにするため
    table.sort(pool, function(a, b)
        return a.lv > b.lv
    end)
    local resolved = 0
    local passes = allow_class_fallback and {"exact", "class"} or {"exact"}
    for _, pass in ipairs(passes) do
        for _, data in ipairs(g.monster_card_changer_cardlist) do
            if not data.guid and not data.equipped then
                for _, candidate in ipairs(pool) do
                    if not used[candidate.guid] and candidate.cls_id == data.cls_id and
                        (pass == "class" or candidate.lv == data.lv) then
                        data.guid = candidate.guid
                        data.found_lv = candidate.lv
                        data.found_exp = candidate.exp
                        used[candidate.guid] = true
                        resolved = resolved + 1
                        if pass == "class" then
                            g.vlog("[MCC] 希望と違うレベルのカードを使う cls=%s 希望lv=%s 実lv=%s",
                                tostring(data.cls_id), tostring(data.lv), tostring(candidate.lv))
                        end
                        break
                    end
                end
            end
        end
    end
    return resolved
end

-- CC Helper 連携の待ち合わせが「MCC が生きているか」で判断できるようにする。
-- 固定の秒数で切ると、遅い経路(保存の確認に 15 秒 + 取り出し 10 秒 + 適用 10 秒、
-- さらに搬入の預け入れ)が終わる前に CC Helper が窓を閉じてしまう。
function Monster_card_changer_alive()
    g.monster_card_changer_alive_at = imcTime.GetAppTime()
end

-- 動作中は SAVE / EQUIP / REMOVE・プリセットの選択・色の保護を触れないようにする。
-- 押しても無視するだけだと「反応がない」と見えて連打を招くので、**押せなくする**。
--
-- 素の流儀に合わせ、ボタンとチェックは SetEnable、ドロップリストは EnableHitTest。
-- (素も CARD_PRESET_APPLY_PRESET の直後に _DISABLE_CARD_PRESET_APPLY_SAVE_BTN を呼んでいる)
--
-- **画面全体を覆う類のことはしない。** 外し忘れるとゲーム内から復旧できず、
-- クライアントの再起動しかなくなる。被害が症状より重い。
function Monster_card_changer_set_controls_enable(enable)
    local monstercardpreset = ui.GetFrame("monstercardpreset")
    if monstercardpreset then
        for _, name in ipairs({"save_btn", "equip", "unequip", "mcc_auto_close"}) do
            local ctrl = GET_CHILD(monstercardpreset, name)
            if ctrl then
                AUTO_CAST(ctrl)
                ctrl:SetEnable(enable)
            end
        end
        local drop_list = GET_CHILD(monstercardpreset, "drop_list")
        if drop_list then
            AUTO_CAST(drop_list)
            drop_list:EnableHitTest(enable)
        end
    end
    local monstercardslot = ui.GetFrame("monstercardslot")
    if monstercardslot then
        for _, color in ipairs(g.monster_card_changer_colors) do
            local checkbox = Monster_card_changer_find_checkbox(monstercardslot, color)
            if checkbox then
                AUTO_CAST(checkbox)
                checkbox:SetEnable(enable)
            end
        end
    end
end

-- 動作中かどうか。EQUIP / REMOVE の多重押下を弾くのに使う。
-- 進行状態はグローバル 1 組しか無いので、重ねて押されると先の操作の後続処理
-- (外したカードの倉庫への預け入れなど)が実行されないまま失われる。
function Monster_card_changer_busy()
    if not g.monster_card_changer_busy_flag then
        return false
    end
    ui.SysMsg(g.lang == "Japanese" and "{#FFCC00}[MCC]動作中です。終わるまでお待ちください" or
                  "{#FFCC00}[MCC]Operating. Please wait until it finishes")
    return true
end

function Monster_card_changer_notice()
    local msg = g.lang == "Japanese" and
                    "{ol}{#CCCC22}[MCC]動作中。バグ防止の為他の動作は行わないでください" or
                    "{ol}{#CCCC22}[MCC]Operating. Please do not perform other operations to prevent bugs"
    imcAddOn.BroadMsg("NOTICE_Dm_Bell", msg, 2.5)
end

-- REMOVE: 保護していない色のカードだけ外し、倉庫が開いていれば預ける。
-- 引数は使わないが、ボタンの LBUTTONUP と CC Helper の Cc_helper_mcc_operation の
-- どちらからも monstercardpreset を渡して呼ばれるので受け取っておく。
function Monster_card_changer_remove(monstercardpreset)
    if Monster_card_changer_busy() then
        return
    end
    g.monster_card_changer_busy_flag = 1
    Monster_card_changer_alive()
    Monster_card_changer_set_controls_enable(0)
    g.monster_card_changer_cardlist = {}
    for i = 1, g.monster_card_changer_slot_count do
        if not Monster_card_changer_is_protected(i) then
            local cls_id, card_lv, card_exp = GETMYCARD_INFO(i - 1)
            if cls_id and cls_id ~= 0 then
                local level = Monster_card_changer_card_level(cls_id, card_exp)
                if level == 0 then
                    level = card_lv or 0
                end
                table.insert(g.monster_card_changer_cardlist, {
                    cls_id = cls_id,
                    lv = level,
                    guid = nil
                })
            end
        end
    end
    g.vlog("[MCC] REMOVE: 外す枚数=%d 保護: %s", #g.monster_card_changer_cardlist,
        Monster_card_changer_color_text())
    local card_list, exp_list = Monster_card_changer_build_preset("remove")
    Monster_card_changer_write_preset(card_list, exp_list, "Monster_card_changer_remove_apply")
end

function Monster_card_changer_remove_apply(monster_card_changer)
    Monster_card_changer_apply_and_wait(monster_card_changer, "Monster_card_changer_remove_deposit")
end

function Monster_card_changer_remove_deposit(monster_card_changer)
    local accountwarehouse = ui.GetFrame("accountwarehouse")
    if accountwarehouse:IsVisible() ~= 1 or #g.monster_card_changer_cardlist == 0 then
        Monster_card_changer_end_of_operation(monster_card_changer)
        return
    end
    Monster_card_changer_notice()
    local inventory = ui.GetFrame("inventory")
    local inventype_Tab = GET_CHILD_RECURSIVELY(inventory, "inventype_Tab")
    if inventype_Tab then
        g.inv_select_category_tab(inventype_Tab, 4)
    end
    g.monster_card_changer_deadline = imcTime.GetAppTime() + 10.0
    -- レベルを見ない照合を許すのは、外したカードが戻る猶予を置いてから
    g.monster_card_changer_fallback_at = imcTime.GetAppTime() + 3.0
    -- ここも詰めない(wait_take と同じくインベントリを全走査するため)
    monster_card_changer:RunUpdateScript("Monster_card_changer_put_inv_to_warehouse", 0.2)
end

-- 外したカードが手元へ戻るのを待ちながら、1 枚ずつ倉庫へ預ける。
-- 以前は取り外し要求の 1 秒後に 1 回だけ走査していたため、サーバーからの戻りが
-- 間に合わないと guid を拾えず、そのまま 1 枚も預けずに終わっていた。
function Monster_card_changer_put_inv_to_warehouse(monster_card_changer)
    Monster_card_changer_alive()
    local accountwarehouse = ui.GetFrame("accountwarehouse")
    local inventory = ui.GetFrame("inventory")
    if accountwarehouse:IsVisible() ~= 1 or inventory:IsVisible() ~= 1 then
        monster_card_changer:StopUpdateScript("Monster_card_changer_put_inv_to_warehouse")
        g.vlog("[MCC] 倉庫かインベントリが閉じたので搬入を中断(残り %d 枚)",
            #g.monster_card_changer_cardlist)
        Monster_card_changer_end_of_operation(monster_card_changer)
        return 0
    end
    if #g.monster_card_changer_cardlist == 0 then
        monster_card_changer:StopUpdateScript("Monster_card_changer_put_inv_to_warehouse")
        Monster_card_changer_end_of_operation(monster_card_changer)
        return 0
    end
    local now = imcTime.GetAppTime()
    -- **打ち切りの判定はどの枝より先に行うこと。** 以前は「guid が決まらない」枝でしか
    -- 見ておらず、倉庫が満杯・カードがロック中などで**預けられない**カードが 1 枚でも
    -- あると、要求を投げ続けたまま永久に終わらなかった。動作中の印(busy_flag)も
    -- 戻らないのでボタンが押せないままになり、毎回 alive を更新するので
    -- CC Helper 側の無反応判定にも掛からない。
    if now > (g.monster_card_changer_deadline or 0) then
        monster_card_changer:StopUpdateScript("Monster_card_changer_put_inv_to_warehouse")
        g.vlog("[MCC] 倉庫へ入れられないカードが %d 枚あるため搬入を打ち切り",
            #g.monster_card_changer_cardlist)
        ui.SysMsg(g.lang == "Japanese" and
                      "{#FF0000}[MCC]倉庫へ入れられなかったカードがあります" or
                      "{#FF0000}[MCC]Some cards could not be stored in the warehouse")
        Monster_card_changer_end_of_operation(monster_card_changer)
        return 0
    end
    local allow_fallback = now > (g.monster_card_changer_fallback_at or 0)
    if Monster_card_changer_resolve_guids(allow_fallback) > 0 then
        -- 手元へ戻ってきたぶんが増えたので、待ち時間を延ばす
        g.monster_card_changer_deadline = now + 10.0
    end
    local data = g.monster_card_changer_cardlist[1]
    if data.guid then
        local inv_item = session.GetInvItemByGuid(data.guid)
        if inv_item then
            -- 倉庫が満杯・アイテムがロック中などで入らないことがある。毎回投げると
            -- 打ち切りまでに何十回も要求を出すので、1 秒に 1 回までにする。
            if not data.req_at or now - data.req_at > 1.0 then
                data.req_at = now
                -- 入れる先は g.warehouse_goal_index で決める(以前は nil を渡していた)。
                -- 2026-11-10 の JP パッチからサーバーが goal を検査するので、空いているスロットを明示する。
                -- 入れる先が無ければ(満杯の通知は g.warehouse_goal_index が出す)、待たずに次の tick で打ち切る。
                local goal_index = g.warehouse_goal_index(GetIES(inv_item:GetObject()))
                if goal_index ~= nil then
                    item.PutItemToWarehouse(IT_ACCOUNT_WAREHOUSE, data.guid, 1,
                        accountwarehouse:GetUserIValue("HANDLE"), goal_index)
                else
                    g.monster_card_changer_deadline = 0
                end
            end
            return 1
        end
        -- 倉庫へ入ったので次のカードへ
        table.remove(g.monster_card_changer_cardlist, 1)
        g.monster_card_changer_deadline = imcTime.GetAppTime() + 10.0
        return 1
    end
    -- 手元へ戻るのを待つ。打ち切りは上で見ている
    return 1
end

-- EQUIP: 必要なカードを揃えてから、保護色以外をプリセットの内容へ差し替える。
-- 何を揃えるかは**設定ファイルの 12 枠から直接**決める。以前は素の _GETMYCARD_INFO を
-- 使っていたが、あれは素の preset_list の選択キーを見るので、MCC が足した drop_list の
-- 選択とずれることがあり、空のプリセットを読んで「倉庫から何も出さずに適用」になっていた。
function Monster_card_changer_equip_get_presetinfo()
    if Monster_card_changer_busy() then
        return
    end
    g.monster_card_changer_busy_flag = 1
    Monster_card_changer_alive()
    Monster_card_changer_set_controls_enable(0)
    local page = Monster_card_changer_current_page()
    local preset = g.monster_card_changer_settings.presets[page + 1]
    if not preset or not preset.slots then
        -- ここで黙って戻ると ready が 2 のまま残り、CC Helper 連携の待ち合わせが
        -- 終わらなくなる。必ず終了処理を通すこと。
        g.vlog("[MCC] プリセット %d が読めないので中止", page + 1)
        Monster_card_changer_end_of_operation(nil)
        return
    end
    g.monster_card_changer_cardlist = {}
    for i = 1, g.monster_card_changer_slot_count do
        if not Monster_card_changer_is_protected(i) then
            local slot_data = preset.slots[i]
            local cls_id = slot_data and slot_data.card_id or 0
            if cls_id ~= 0 then
                local level = Monster_card_changer_card_level(cls_id, slot_data.card_exp or 0)
                if level == 0 then
                    level = tonumber(slot_data.card_lv) or 0
                end
                -- **その枠に既に同じカードが着いているなら探しに行かないこと。**
                -- 装備したカードはインベントリから消えるので、探しに行くと「手元に無い」
                -- と判定され、空のまま適用して**黙って外れる**。同じプリセットで EQUIP を
                -- 2 回押す・共通のカードがあるプリセットへ切り替える、で踏む。
                local cur_id, cur_lv, cur_exp = GETMYCARD_INFO(i - 1)
                local equipped = (cur_id or 0) == cls_id
                table.insert(g.monster_card_changer_cardlist, {
                    slot_no = i,
                    cls_id = cls_id,
                    lv = level,
                    guid = nil,
                    -- 着いているぶんは、今の経験値をそのまま書き戻して現状維持にする
                    equipped = equipped or nil,
                    found_exp = equipped and (cur_exp or 0) or nil
                })
            end
        end
    end
    g.vlog("[MCC] EQUIP: プリセット %d / 必要枚数=%d 保護: %s", page + 1,
        #g.monster_card_changer_cardlist, Monster_card_changer_color_text())
    local monster_card_changer = ui.GetFrame(addon_name_lower .. "monster_card_changer")
    local accountwarehouse = ui.GetFrame("accountwarehouse")
    if accountwarehouse:IsVisible() == 1 and #g.monster_card_changer_cardlist > 0 then
        Monster_card_changer_take_from_warehouse(monster_card_changer, accountwarehouse)
    else
        -- 倉庫を開いていないときも、手元にあるカードは押さえておく。
        -- 適用リストは「実際に持っているカード」から組み立てるため。
        Monster_card_changer_resolve_guids(true)
        Monster_card_changer_equip_apply(monster_card_changer)
    end
end

function Monster_card_changer_take_from_warehouse(monster_card_changer, accountwarehouse)
    Monster_card_changer_notice()
    local inventory = ui.GetFrame("inventory")
    local inventype_Tab = GET_CHILD_RECURSIVELY(inventory, "inventype_Tab")
    if inventype_Tab then
        g.inv_select_category_tab(inventype_Tab, 4)
    end
    -- 手元にあるぶんを先に押さえる。
    -- こちらは倉庫の中身が動かないので、レベルを見ない照合も最初から許す。
    -- プリセットを保存した後にカードのレベルが上がっていると exp が変わり、
    -- レベルまで一致するものが見つからなくなるため（よくある状況）。
    Monster_card_changer_resolve_guids(true)
    local used = {}
    for _, data in ipairs(g.monster_card_changer_cardlist) do
        if data.guid then
            used[data.guid] = true
        end
    end
    local pool = {}
    local item_list = session.GetEtcItemList(IT_ACCOUNT_WAREHOUSE)
    local guid_list = item_list:GetGuidList()
    local cnt = guid_list:Count()
    for i = 0, cnt - 1 do
        local guid = guid_list:Get(i)
        if not used[guid] then
            local acw_item = item_list:GetItemByGuid(guid)
            local item_obj = acw_item and GetIES(acw_item:GetObject())
            if item_obj then
                pool[#pool + 1] = {
                    guid = guid,
                    cls_id = acw_item.type,
                    lv = tonumber(TryGetProp(item_obj, "Level", 0)) or 0,
                    exp = tonumber(TryGetProp(item_obj, "ItemExp", 0)) or 0
                }
            end
        end
    end
    table.sort(pool, function(a, b)
        return a.lv > b.lv
    end)
    local take_list = {}
    for _, pass in ipairs({"exact", "class"}) do
        for _, data in ipairs(g.monster_card_changer_cardlist) do
            if not data.guid and not data.equipped then
                for _, candidate in ipairs(pool) do
                    if not used[candidate.guid] and candidate.cls_id == data.cls_id and
                        (pass == "class" or candidate.lv == data.lv) then
                        data.guid = candidate.guid
                        data.found_lv = candidate.lv
                        data.found_exp = candidate.exp
                        used[candidate.guid] = true
                        take_list[candidate.guid] = 1
                        if pass == "class" then
                            g.vlog("[MCC] 倉庫から希望と違うレベルのカードを出す cls=%s 希望lv=%s 実lv=%s",
                                tostring(data.cls_id), tostring(data.lv), tostring(candidate.lv))
                        end
                        break
                    end
                end
            end
        end
    end
    local take_count = 0
    session.ResetItemList()
    for guid, count in pairs(take_list) do
        -- **tonumber を通さないこと。** guid は 64bit の識別子で、Lua の数値(double)へ
        -- 落とすと桁が落ちて別物になりうる。CC Helper の倉庫搬出は文字列のまま渡していて
        -- 実際に動いている(Cc_helper_equip_take_warehouse_item)。
        session.AddItemID(guid, count)
        take_count = take_count + 1
    end
    g.vlog("[MCC] 倉庫から取り出す枚数=%d", take_count)
    if take_count == 0 then
        Monster_card_changer_equip_apply(monster_card_changer)
        return
    end
    item.TakeItemFromWarehouse_List(IT_ACCOUNT_WAREHOUSE, session.GetItemIDList(),
        accountwarehouse:GetUserIValue("HANDLE"))
    g.monster_card_changer_deadline = imcTime.GetAppTime() + 10.0
    -- **ここは詰めないこと。** 1 回ごとに Monster_card_changer_resolve_guids が
    -- インベントリを全走査するので、刻みを半分にすると走査が倍になる。
    monster_card_changer:RunUpdateScript("Monster_card_changer_wait_take", 0.2)
end

-- 倉庫から出したカードが**本当に手元へ来るまで**待つ。
-- 素の適用ボタンの説明にもあるとおり、インベントリに無いカードは適用されない。
-- 取り出し要求と同じ瞬間に適用を送ると、サーバー側ではまだ手元に無いので
-- 1 枚も装備されないまま終わる（実機で踏んだ）。
--
-- 倉庫由来の guid をそのまま GetInvItemByGuid に通すだけでは足りないので、
-- **インベントリを走査し直して**全部揃っているかを見る。
function Monster_card_changer_wait_take(monster_card_changer)
    Monster_card_changer_alive()
    for _, data in ipairs(g.monster_card_changer_cardlist) do
        if data.guid and not session.GetInvItemByGuid(data.guid) then
            data.guid = nil -- まだ手元に無いので割り当て直す
        end
    end
    Monster_card_changer_resolve_guids(true)
    local rest = 0
    for _, data in ipairs(g.monster_card_changer_cardlist) do
        -- **既に着いているぶん(equipped)は数えないこと。** resolve_guids は装備中の
        -- カードを探しに行かないので guid が入ることはなく、数えると rest が 0 に
        -- ならず、届いた後も 10 秒待たされたうえで「取り出せなかった」と誤って出る。
        -- resolve_guids 側の数え方と揃える。
        if not data.guid and not data.equipped then
            rest = rest + 1
        end
    end
    if rest == 0 then
        monster_card_changer:StopUpdateScript("Monster_card_changer_wait_take")
        Monster_card_changer_equip_apply(monster_card_changer)
        return 0
    end
    if imcTime.GetAppTime() > g.monster_card_changer_deadline then
        monster_card_changer:StopUpdateScript("Monster_card_changer_wait_take")
        g.vlog("[MCC] 倉庫から取り出せていないカードが %d 枚あるまま装備へ進む", rest)
        ui.SysMsg(g.lang == "Japanese" and
                      "{#FF0000}[MCC]倉庫から取り出せなかったカードがあります" or
                      "{#FF0000}[MCC]Some cards could not be taken from the warehouse")
        Monster_card_changer_equip_apply(monster_card_changer)
        return 0
    end
    return 1
end

function Monster_card_changer_equip_apply(monster_card_changer)
    local page = Monster_card_changer_current_page()
    local card_list, exp_list = Monster_card_changer_build_preset("equip", page)
    Monster_card_changer_write_preset(card_list, exp_list, "Monster_card_changer_apply_card_preset")
end

function Monster_card_changer_apply_card_preset(monster_card_changer)
    Monster_card_changer_apply_and_wait(monster_card_changer, "Monster_card_changer_end_of_operation")
end

-- 適用を要求し、**実際の装備が変わるまで待ってから**次へ進む。
--
-- ここを待たずに終わらせると、CC Helper 連携が「終わった」と見なして倉庫と
-- インベントリを閉じてしまい、利用者からは「カードが入る前／着く前に窓が閉じる」
-- という形で出る。しかも本当に適用されたかどうかを誰も見ていないので、
-- **何も起きていないことに気付けない**（実機で踏んだ: 倉庫から 9 枚出したのに
-- 1 枚も装備されず、次の REMOVE が「外す枚数=0」になっていた）。
--
-- 見るのはプリセットの読み戻しではなく GETMYCARD_INFO = 実際に装備しているカード。
function Monster_card_changer_apply_and_wait(monster_card_changer, next_func)
    pc.ReqExecuteTx_NumArgs("SCR_TX_APPLY_CARD_PRESET", g.monster_card_changer_scratch_page)
    if not monster_card_changer then
        monster_card_changer = ui.GetFrame(addon_name_lower .. "monster_card_changer")
    end
    if not monster_card_changer then
        Monster_card_changer_end_of_operation(nil)
        return
    end
    g.monster_card_changer_apply_next = next_func
    g.monster_card_changer_deadline = imcTime.GetAppTime() + 10.0
    -- 1 回あたり GETMYCARD_INFO を 12 回読むだけなので、刻みを詰めても軽い
    monster_card_changer:RunUpdateScript("Monster_card_changer_wait_apply", 0.1)
end

-- 装備が意図した内容と食い違っている枠の数
function Monster_card_changer_apply_diff()
    local expect = g.monster_card_changer_applied
    if not expect then
        return 0
    end
    local diff = 0
    for i = 1, g.monster_card_changer_slot_count do
        local card_id = GETMYCARD_INFO(i - 1)
        if (card_id or 0) ~= (expect[i] or 0) then
            diff = diff + 1
        end
    end
    return diff
end

function Monster_card_changer_wait_apply(monster_card_changer)
    Monster_card_changer_alive()
    local diff = Monster_card_changer_apply_diff()
    local timeout = imcTime.GetAppTime() > (g.monster_card_changer_deadline or 0)
    if diff > 0 and not timeout then
        return 1
    end
    local next_func = g.monster_card_changer_apply_next
    g.monster_card_changer_apply_next = nil
    monster_card_changer:StopUpdateScript("Monster_card_changer_wait_apply")
    -- 適用でカードスロット画面は素が組み立て直すので、灰色と鍵を付け直す
    Monster_card_changer_update_protect_view()
    if diff == 0 then
        g.vlog("[MCC] 装備の切り替えを確認")
    else
        g.vlog("[MCC] 適用したのに %d 枠が意図と違う（インベントリにカードが無い／プリセットが" ..
                   "サーバーへ載っていない可能性）", diff)
        ui.SysMsg(g.lang == "Japanese" and
                      "{#FF0000}[MCC]カードの切り替えが反映されませんでした" or
                      "{#FF0000}[MCC]The card change was not applied")
    end
    _G[next_func](monster_card_changer)
end

function Monster_card_changer_end_of_operation(monster_card_changer)
    -- 後始末は**フレームの有無より先に**行う。ここを取りこぼすと、次の動作が
    -- 前回の残骸(cardlist / pending)を掴む。ready も CC Helper 連携の待ち合わせが
    -- 見ているので必ず 3 にする。
    g.monster_card_changer_ready = 3
    g.monster_card_changer_cardlist = nil
    g.monster_card_changer_pending = nil
    g.monster_card_changer_busy_flag = nil
    Monster_card_changer_alive()
    Monster_card_changer_set_controls_enable(1)
    if not monster_card_changer then
        monster_card_changer = ui.GetFrame(addon_name_lower .. "monster_card_changer")
    end
    if not monster_card_changer then
        return
    end
    ui.SysMsg("[MCC]End of Operation")
    local settings = g.monster_card_changer_settings
    if settings and settings.auto_close ~= 1 then
        -- 開いたまま残すなら、選んでいるプリセットの中身を描き直す。
        -- 動作中は RequestCardPreset の応答を受けた素の CARD_PRESET_LOAD が
        -- **作業用プリセットの中身**(REMOVE ならほぼ空)を描くので、放っておくと
        -- 空のまま残る。データは無事で、表示だけの問題。
        --
        -- preset_card_set は閉じられていたら何もしないので、ここから呼んで安全。
        -- **かつて ui.OpenFrame を呼んでいたころは、CC Helper 連携で窓を畳んだ後に
        -- 開き直す原因になっていた。** 開くのは monstercardpreset_open の側に移した。
        --
        -- 1 秒待つのは、確認で投げた RequestCardPreset の応答が遅れて届いて
        -- 上書きし返すのを避けるため。
        monster_card_changer:RunUpdateScript("Monster_card_changer_preset_card_set", 1.0)
    end
    if not settings or settings.auto_close == 1 then
        monster_card_changer:RunUpdateScript("Monster_card_changer_close_preset",
            g.monster_card_changer_close_delay)
        monster_card_changer:RunUpdateScript("Monster_card_changer_close_cardslot",
            g.monster_card_changer_close_delay)
    end
end
-- monster_card_changer ここまで
