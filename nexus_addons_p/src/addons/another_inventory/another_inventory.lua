-- another_inventory ここから
--
-- インベントリを「カテゴリの見出し付きの一覧」で、スクロールだけで全部見られるようにする。
-- タイトル帯のボタンで、素のバッグ表示と切り替える(Issue #301)。
--
-- 2026-12-25 のパッチでインベントリはバッグ型(バッグ 10 × 200 枠。素の inventory.lua の INV_FIXED_*)に
-- なり、品物を探すにはバッグのタブを 1 つずつ開く必要がある。素の検索も「合わない枠を薄くする」だけで、
-- 他のバッグの中は見えない。
--
-- しくみ:
--   * 素のバッグ表示はそのまま残し、その上(inventoryGbox の中、素の invFixedGboxTpl と同じ位置)に
--     自前のスクロールする groupbox を重ねる。**素の枠や並びには一切手を入れない**(切り替えで戻せる)。
--   * 分類は素のフィルタと同じ INV_GET_ITEM_TAG(shared.ipf/script/inventory_item_tags.lua)。
--     大見出し = タグ、小見出し = 小分類。並びと見出しの名前は Another Warehouse と同じもの
--     (g.AWH_TAG_DETAILS / Another_warehouse_tag_label)を使う。
--     大見出しの並びと中身は利用者が組み替えられる(another_inventory_category.lua)。
--   * 枠の中身は素のインベントリと同じ関数で作る(UPDATE_INVENTORY_SLOT / INV_ICON_SETINFO)。
--     右クリックでの使用・装備、ツールチップ、ほかの窓へのドラッグは素の枠と同じ経路を通る。
--   * 一覧の中での並べ替え(枠どうしのドラッグ)はしない。素の INVENTORY_ON_DROP は
--     「素のバッグの枠でない所から来た品物」を装備欄からのドラッグとみなして item.UnEquip を呼ぶので、
--     一覧の枠から一覧へ落としたものは自前の受け口(Another_inventory_on_drop)で止める。
--   * 素の検索(SEARCH_CAP)とフィルタ(INV_QUICK_FILTER / INV_FILTER_DETAIL)に合わない品物は、
--     一覧では薄くせずに出さない(判定は素と同じ条件。Another_inventory_match)。
--   * アーキオロジーの「遺物」は、展示スロット(1 / 2 / 3 / その他)ごとの小見出しに分け、
--     等級 → 効果 → 数値の順に並べる(2026-12-25 の刷新で Archeology Helper から外した機能。
--     バッグ表示では枠と位置がずれるので出せなかったが、一覧は品物を 1 つずつ置くのでずれない)。
--   * 一覧を出している間は、インベントリの窓の下端を画面右下のシステムメニューの上まで縮める
--     (素のインベントリは画面の高さいっぱいで、システムメニューを覆っている)。
--     縮めるのは窓と下地(bg3)だけで、下の段(検索欄・シルバー)は窓の下端に付いて一緒に上がる。
--     素のバッグ表示へ戻すときに元の高さへ戻す。
--   * 一覧の上に装備の枠を 2 段で出す(旧来のインベントリの上にあった装備欄。キャラの絵は出さない)。
--     左のボタンで「装備」と「外見」(ヘアコスなど)を切り替える。武器セットのボタンで、右クリックで
--     装備する武器をどちらのセットへ入れるかを選べる(素の ITEM_EQUIP_MSG に部位を渡す)。
--     枠は素の装備の部品(controlset の common_itemslotSet)をそのまま置き、並びだけ詰め直す。
--     描くのは素の STATUS_EQUIP_SLOT_SET(装備の窓に渡す関数を inventory に渡す)なので、
--     右クリックで外す(STATUS_SLOT_RBTNDOWN)・一覧から枠へ落として装備(STATUS_SLOT_DROP)・
--     ツールチップは素の装備欄と同じ経路を通る。枠から一覧へ落とすと外す(素の INVENTORY_ON_DROP)。

-- 一覧の窓の部品の名前。ボタンは inventory の子、一覧は inventoryGbox の子
--   ainv_root(素のバッグの枠と同じ位置・大きさ)
--     ├ ainv_equip(上。装備の枠 2 段)
--     ├ ainv_jump(左の列。カテゴリへ飛ぶボタン)
--     └ ainv_view(右。スクロールする一覧)
g.AINV_BTN = "ainv_toggle_btn"
g.AINV_ROOT = "ainv_root"
g.AINV_JUMP = "ainv_jump"
g.AINV_VIEW = "ainv_view"
g.AINV_EQUIP = "ainv_equip"
g.AINV_EQUIP_BG = "ainv_equip_bg"
g.AINV_EQUIP_BG_SKIN = "test_frame_low" -- 装備の枠の下地(Another Warehouse のお気に入りの窓と同じ暗い茶色)
g.AINV_EQUIP_SPLIT = 6 -- 装備の枠と一覧の間の隙間
-- 装備の枠の並び。文字列は部位(素の部品の名前)、"|" は区切りの隙間。
-- {box=...} は素の部品が入れ物(WEAPON_bg / SW_bg)の中にある武器で、入れ物ごと動かす。
-- {set=n} は武器セットのボタン(右クリックで装備する武器をどちらのセットへ入れるか)。
-- {from=...} はもう一方の入れ物の部位を借りて並べる(装備の段にヘアコスを出す)。借りた入れ物は
-- その部位のぶんの大きさだけにして重ね、ほかの部品は隠す(入れ物は hittestbox=false なので下の枠の邪魔をしない)。
-- 装備(gbox_Equipped の中)と外見(gbox_Dressed の中)を、左のボタンで切り替える。
-- rows は 2 段。インベントリの幅を「狭く」にすると枠が小さくなりすぎるので、3 段の compact に替える
-- (どちらの並びも、装備と外見で段の数をそろえる。切り替えても下の一覧の位置が動かないように)
g.AINV_EQUIP_VIEWS = {
    equip = {
        box = "gbox_Equipped",
        rows = {{{
            set = 1
        }, {
            box = "WEAPON_bg",
            spots = {"RH", "LH"}
        }, {
            set = 2
        }, {
            box = "SW_bg",
            spots = {"RH_SUB", "LH_SUB"}
        }, "|", "SHIRT", "PANTS", "GLOVES", "BOOTS", "|", {
            from = "gbox_Dressed",
            spots = {"HAT", "HAT_T", "HAT_L"}
        }},
                {"EARRING", "NECK", "RING1", "RING2", "SEAL", "|", "CORE", "ARK", "SHOULDER", "BELT", "RELIC"}},
        compact = {{{
            set = 1
        }, {
            box = "WEAPON_bg",
            spots = {"RH", "LH"}
        }, {
            set = 2
        }, {
            box = "SW_bg",
            spots = {"RH_SUB", "LH_SUB"}
        }, "|", {
            from = "gbox_Dressed",
            spots = {"HAT", "HAT_T", "HAT_L"}
        }}, {"SHIRT", "PANTS", "GLOVES", "BOOTS", "|", "SHOULDER", "BELT", "RELIC"},
                   {"EARRING", "NECK", "RING1", "RING2", "SEAL", "|", "CORE", "ARK"}}
    },
    look = {
        box = "gbox_Dressed",
        rows = {{"HAT", "HAT_T", "HAT_L", "|", "HAIR", "LENS"},
                {"OUTER", "ARMBAND", "|", "SPECIALCOSTUME", "WING", "EFFECTCOSTUME", "DOLL"}},
        compact = {{"HAT", "HAT_T", "HAT_L", "|", "HAIR", "LENS"}, {"OUTER", "ARMBAND"},
                   {"SPECIALCOSTUME", "WING", "EFFECTCOSTUME", "DOLL"}}
    }
}
g.AINV_EQUIP_VIEW_ORDER = {"equip", "look"}
g.AINV_EQUIP_SLOT = 54 -- 装備の枠の大きさの上限(素は 50 / 60 が混ざっているのでそろえる)
g.AINV_EQUIP_SLOT_MIN = 32 -- 窓が狭いときに縮める下限
-- 実際の枠の大きさ。いちばん長い段が窓の幅に収まるよう Another_inventory_equip_slot_size が決める
g.another_inventory_equip_s = g.AINV_EQUIP_SLOT
g.AINV_EQUIP_GAP = 4
g.AINV_EQUIP_SEP = 14 -- "|" の幅
g.AINV_EQUIP_SET_W = 22 -- 武器セットのボタンの幅
g.AINV_EQUIP_TAB_W = 46 -- 左の「装備」「外見」のボタンの幅(下の一覧の左の列とそろえる)
-- 隠す部品。帽子・かつら・サブ武器の「見た目に出す」切り替えは、状態の絵を素が装備の窓(inventory_old)の
-- 側にしか描き直さず、ここに置くと押しても絵が変わらないので出さない
g.AINV_EQUIP_HIDE = {"HAT_Visible", "HAT_T_Visible", "HAT_L_Visible", "HAIR_WIG_Visible", "LH_Visible", "HAIR_COLOR"}
g.AINV_JUMP_W = 48 -- 左の列の幅(タブ絵 40 + スクロールバーにかからない余白)
g.AINV_JUMP_STEP = 50 -- タブ絵(高さ 55)の送り。旧来の Another Warehouse と同じ
g.AINV_SCROLL_W = 22 -- 一覧の右のスクロールバーのぶん
-- 一覧を出している間に隠す、素のバッグの見出しの部品(inventory.xml の inventoryGbox の子)。
-- 一覧はバッグに関係なく並べるので、バッグのタブや「n 番目のバッグ」「200 / 200」は意味が無い。
-- 一覧の入れ物はこの段の上端まで広げる。あふれのタブ(invNamedTab<INV_TAB_COUNT>)は別に足す
g.AINV_HEADER_CTRLS = {"invTabRack", "wt_drawer_mount", "invNamedTabs", "invTabNameText", "invTabPriorityStatus",
                       "invFilterResult", "invHereResult", "invOtherBags", "invResetConditions", "invTabSlotCount",
                       "invTabDropHint"}
g.AINV_TOP = 4 -- 一覧の入れ物の上端(inventoryGbox の中の y。バッグのタブは y=6 から)
-- 見出しの高さ・字下げ
g.AINV_HEADER_H = 30
g.AINV_SUB_HEADER_H = 26
g.AINV_INDENT = 12
g.AINV_GAP = 6
-- 遺物(ClassName が Arc_ で始まる)の展示スロット。archeology_base_list の ExhibitSlotType → 番号
g.AINV_RELIC_SLOTS = {
    ForgottenGoddess = 1,
    NamelessAncestor = 2,
    Unreturned = 3
}
-- 遺物の並び。等級(ClassName の末尾)、効果の大分類、効果ごとの重み。
-- 大分類と効果の重みは素の archeology_exhibition.lua の local(ARCEX_EFFECT_CATEGORY_INFO /
-- GET_EFFECT_SORT_WEIGHT)で外から読めないので写す(以前 Archeology Helper が持っていた表と同じ)
g.AINV_RELIC_RANK = {
    _R = 3,
    _M = 2,
    _N = 1
}
g.AINV_RELIC_CATEGORY = {
    Arch = 10,
    Combat = 20,
    Special = 30
}
g.AINV_RELIC_EFFECT = {
    ARCHEOLOGY_RARE_CHANCE = 10,
    ARCHEOLOGY_DETECTING = 20,
    ARCHEOLOGY_COIN_GAIN = 30,
    ARCHEOLOGY_SPECIAL_REWARD = 40,
    ARCHEOLOGY_MON_FIND = 50,
    ARCHEOLOGY_DOUBLE_DROP = 60,
    ARCHEOLOGY_MON_DROP_RATE = 70,
    ARCHEOLOGY_HP_BONUS = 100,
    ARCHEOLOGY_DEF_BONUS = 110,
    ARCHEOLOGY_MDEF_BONUS = 120,
    ARCHEOLOGY_DODGE = 130,
    ARCHEOLOGY_CRIT_RES = 140,
    ARCHEOLOGY_BLOCK_PEN = 150,
    ARCHEOLOGY_HP_ON_KILL = 160,
    ARCHEOLOGY_MOVE_SPEED = 165,
    ARCHEOLOGY_PORTAL_MOVE_SPEED = 166,
    ARCHEOLOGY_DMG_REDUCE = 210
}
g.AINV_RELIC_DETAIL = "Artifact" -- 素の INV_GET_ITEM_TAG で遺物が入る小分類
g.AINV_RELIC_PREFIX = "Artifact_S" -- 展示スロットごとに分けた小分類のキー(Artifact_S1 … / その他は Artifact_S0)
-- 一覧の作り直しを待つ時間(秒)。品物が続けて動くときに 1 回にまとめる
g.AINV_REFRESH_DELAY = 0.2
-- システムメニューの上に空ける隙間と、縮める量の上限(測り損ねたときに窓が潰れないように)
g.AINV_SYSMENU_GAP = 4
g.AINV_SYSMENU_MAX = 300

function another_inventory_on_init()
    local inventory = ui.GetFrame("inventory")
    if not inventory then
        return
    end
    g.another_inventory_touched = true
    local btn = inventory:CreateOrGetControl("button", g.AINV_BTN, 0, 0, 30, 30)
    AUTO_CAST(btn)
    btn:SetSkinName("test_pvp_btn")
    btn:SetEventScript(ui.LBUTTONUP, "Another_inventory_toggle")
    btn:SetEventScript(ui.RBUTTONUP, "Another_inventory_cat_open")
    Another_inventory_update_button()
    g.inventory_toolbar_layout()
    -- 品物が動いたら一覧を作り直す(一覧を出しているときだけ)
    for _, msg in ipairs({"INV_ITEM_ADD", "INV_ITEM_REMOVE", "INV_ITEM_POST_REMOVE", "INV_ITEM_CHANGE_COUNT",
                          "INV_ITEM_LIST_GET", "ITEM_PROP_UPDATE", "UPDATE_LOCK_STATE", "EQUIP_ITEM_LIST_GET",
                          "EQUIP_ITEM_LIST_UPDATE"}) do
        g.register_msg(msg, "Another_inventory_on_item_msg")
    end
    -- 素の検索・フィルタを掛け直したら、一覧も絞り直す
    g.setup_hook_and_event(g.addon, "INV_FIXED_APPLY_FILTER", "Another_inventory_INV_FIXED_APPLY_FILTER", true)
    -- バッグのタブを押したら、素のバッグ表示へ戻す(一覧の下に隠れたバッグが切り替わるだけに見えないように)
    g.setup_hook_and_event(g.addon, "INV_FIXED_NAMED_TAB_SELECT", "Another_inventory_INV_FIXED_NAMED_TAB_SELECT",
        true)
    g.setup_hook_and_event(g.addon, "INVENTORY_OPEN", "Another_inventory_INVENTORY_OPEN", true)
    g.setup_hook(Another_inventory_ITEM_EQUIP_MSG, "ITEM_EQUIP_MSG")
    g.setup_hook_and_event(g.addon, "INV_FIXED_FIT_ALL", "Another_inventory_INV_FIXED_FIT_ALL", true)
    -- 素がバッグを選び直すと(検索で当たったバッグへ移る など)、タブがそのバッグの枠をまた出す。
    -- 一覧は窓を縮めたぶん素の枠より短いので、出た枠の下の端が一覧と下の段の間から覗く
    g.setup_hook_and_event(g.addon, "INV_FIXED_ON_TAB_CHANGED", "Another_inventory_INV_FIXED_ON_TAB_CHANGED", true)
    -- 武器セットのボタンを素の F1 の武器セット(選択中)とそろえる
    if type(DO_WEAPON_SLOT_CHANGE) == "function" then
        g.setup_hook_and_event(g.addon, "DO_WEAPON_SLOT_CHANGE", "Another_inventory_DO_WEAPON_SLOT_CHANGE", true)
    end
    if g.settings.another_inventory.list_mode == 1 and inventory:IsVisible() == 1 then
        Another_inventory_show(true)
    end
end

-- OFF のとき。**一度も ON にしていない利用者にも 1 回呼ばれる**ので、自分で作った印が無ければ何もしない
function another_inventory_on_teardown()
    if not g.another_inventory_touched then
        return
    end
    g.another_inventory_touched = nil
    local inventory = ui.GetFrame("inventory")
    if not inventory then
        return
    end
    DESTROY_CHILD_BYNAME(inventory, g.AINV_BTN)
    local group = inventory:GetChild("inventoryGbox")
    if group then
        DESTROY_CHILD_BYNAME(group, g.AINV_ROOT)
    end
    Another_inventory_fit_height(inventory, false)
    Another_inventory_vanilla_bags(inventory, true)
    g.inventory_toolbar_layout()
    g.vlog("another_inventory: OFF にしたので一覧とボタンを外した")
end

function Another_inventory_active()
    return g.settings.another_inventory and g.settings.another_inventory.use == 1
end

function Another_inventory_update_button()
    local inventory = ui.GetFrame("inventory")
    local btn = inventory and inventory:GetChild(g.AINV_BTN)
    if not btn then
        return
    end
    local on = g.settings.another_inventory.list_mode == 1
    btn:SetText(on and "{img js_icon_list 24 24}" or "{img js_icon_list 22 22}")
    btn:SetColorTone(on and "FFFFFFFF" or "FFAAAAAA")
    btn:SetTextTooltip(g.lang == "Japanese" and
                           ("{ol}[Another Inventory]{nl}" ..
                               (on and "クリック: バッグ表示に戻す" or "クリック: カテゴリ別の一覧で表示") ..
                               "{nl}右クリック: カテゴリの設定") or
                           ("{ol}[Another Inventory]{nl}" ..
                               (on and "Click: back to the bag view" or "Click: show as a category list") ..
                               "{nl}Right-click: category settings"))
end

function Another_inventory_toggle()
    if not Another_inventory_active() then
        return
    end
    Another_inventory_show(g.settings.another_inventory.list_mode ~= 1)
end

-- 一覧を出す / 消す。出し入れの状態は設定に残す(次に開いたときも同じ表示にする)
function Another_inventory_show(on)
    local inventory = ui.GetFrame("inventory")
    if not inventory then
        return
    end
    local mode = on and 1 or 0
    if g.settings.another_inventory.list_mode ~= mode then
        g.settings.another_inventory.list_mode = mode
        _nexus_addons_p_save_settings()
    end
    Another_inventory_update_button()
    local group = inventory:GetChild("inventoryGbox")
    if not group then
        return
    end
    if not on then
        local root = group:GetChild(g.AINV_ROOT)
        if root then
            root:ShowWindow(0)
            -- 装備の枠は素の部位の名前(RH など)を持つので、隠すだけでなく外す
            -- (素が inventory の中を名前で探したときに、隠れた枠が見つからないように)
            DESTROY_CHILD_BYNAME(root, g.AINV_EQUIP)
        end
        Another_inventory_fit_height(inventory, false)
        Another_inventory_vanilla_bags(inventory, true)
        g.vlog("another_inventory: バッグ表示に戻した")
        return
    end
    Another_inventory_fit_height(inventory, true)
    local view = Another_inventory_view(inventory)
    if not view then
        Another_inventory_fit_height(inventory, false)
        return
    end
    Another_inventory_vanilla_bags(inventory, false)
    group:GetChild(g.AINV_ROOT):ShowWindow(1)
    Another_inventory_build(view, true)
    Another_inventory_equip_redraw(inventory)
end

-- 素のバッグの枠(invFixedGbox_0〜N-1 と、あふれの invFixedGbox_over)を隠す / 戻す。
-- 一覧を重ねるだけだと、素の枠が透けて重なって見える(実機で確認)。
-- 戻すときは**今選んでいるバッグの枠だけ**を出す(素のタブは選んだバッグの枠だけを出している)
function Another_inventory_vanilla_bags(inventory, show, quiet)
    local group = inventory:GetChild("inventoryGbox")
    local tab = GET_CHILD_RECURSIVELY(inventory, "inventype_Tab")
    if not group or not tab then
        return
    end
    AUTO_CAST(tab)
    local count = tonumber(INV_TAB_COUNT) or 10
    local selected = tab:GetSelectItemIndex()
    local touched = 0
    for t = 0, count do
        local key = t < count and tostring(t) or "over"
        local gbox = group:GetChild("invFixedGbox_" .. key)
        if gbox then
            gbox:ShowWindow((show and t == selected) and 1 or 0)
            touched = touched + 1
        end
    end
    local headers = Another_inventory_vanilla_headers(group, show, count)
    if quiet then
        return
    end
    g.vlog("another_inventory: 素のバッグの枠を%s (%d 個 / 選択中 %d / 見出しの部品 %d)", show and "戻した" or "隠した",
        touched, selected, headers)
end

-- バッグの見出しの段(タブ・バッグ名・枠の数など)を隠す / 戻す。
-- 戻すのは**隠したときに見えていたものだけ**(検索の件数などは素が条件次第で出し入れしている)。
-- 戻した後は素に見出しの段を描き直させる(隠している間にバッグの中身や検索が変わっていることがある)
function Another_inventory_vanilla_headers(group, show, count)
    local names = {}
    for _, name in ipairs(g.AINV_HEADER_CTRLS) do
        names[#names + 1] = name
    end
    names[#names + 1] = "invNamedTab" .. count
    local hidden = g.another_inventory_hidden_headers or {}
    local n = 0
    if show then
        for name, _ in pairs(hidden) do
            local ctrl = group:GetChild(name)
            if ctrl then
                ctrl:ShowWindow(1)
                n = n + 1
            end
        end
        g.another_inventory_hidden_headers = nil
        local inventory = group:GetTopParentFrame()
        for _, fn in ipairs({"INV_FIXED_APPLY_TAB_NAMES", "INV_FIXED_UPDATE_TAB_COUNT"}) do
            if type(_G[fn]) == "function" then
                local ok, err = pcall(_G[fn], inventory)
                if not ok then
                    g.vlog("{#FF6347}another_inventory: 素の %s で失敗 %s{/}", fn, tostring(err))
                end
            end
        end
        return n
    end
    for _, name in ipairs(names) do
        local ctrl = group:GetChild(name)
        if ctrl and ctrl:IsVisible() == 1 then
            hidden[name] = true
            ctrl:ShowWindow(0)
            n = n + 1
        end
    end
    g.another_inventory_hidden_headers = hidden
    return n
end

-- インベントリの窓をシステムメニューの上まで縮める(on) / 元の高さへ戻す(off)。
-- 素は開くたび・解像度が変わるたびに INV_FIXED_FIT_ALL で窓を画面の高さいっぱいに戻すので、
-- 「最後に自分が縮めた高さ」と今の高さが違えば、素が戻したものとみなして測り直す
function Another_inventory_fit_height(inventory, on)
    local shrunk, shrunk_h = g.another_inventory_shrunk or 0, g.another_inventory_shrunk_h
    local h = inventory:GetHeight()
    local full = (shrunk > 0 and h == shrunk_h) and (h + shrunk) or h
    local cut = on and Another_inventory_sysmenu_overlap(inventory, full) or 0
    local target = full - cut
    if h ~= target then
        inventory:Resize(inventory:GetWidth(), target)
        local bg = inventory:GetChild("bg3")
        if bg then
            bg:Resize(inventory:GetWidth(), target)
        end
    end
    -- 素の一覧の白い下地(inventoryitemGbox)は縮めても高さが変わらず、下の段の隙間から見えるので隠す
    local group = inventory:GetChild("inventoryGbox")
    local inset = group and group:GetChild("inventoryitemGbox")
    if inset then
        if cut > 0 then
            if inset:IsVisible() == 1 then
                g.another_inventory_inset_hidden = true
                inset:ShowWindow(0)
            end
        elseif g.another_inventory_inset_hidden then
            g.another_inventory_inset_hidden = nil
            inset:ShowWindow(1)
        end
    end
    g.another_inventory_shrunk = cut > 0 and cut or nil
    g.another_inventory_shrunk_h = cut > 0 and target or nil
    if cut ~= shrunk then
        g.vlog("another_inventory: 窓の高さ %d → %d(システムメニューのぶん %d 縮める)", h, target, cut)
    end
end

-- 窓の下端(高さ full のとき)が、システムメニューのボタンにどれだけ重なっているか。
-- ボタンはシステムメニューの窓(右下・幅いっぱい)の子で、窓と横に重なるものの上端を見る
function Another_inventory_sysmenu_overlap(inventory, full)
    local menu = ui.GetFrame("sysmenu")
    if not menu or menu:IsVisible() == 0 then
        if g.another_inventory_sysmenu_logged ~= "hidden" and
            g.vlog("another_inventory: システムメニューが出ていないので縮めない") then
            g.another_inventory_sysmenu_logged = "hidden"
        end
        return 0
    end
    -- 横の範囲は、インベントリの今の位置ではなくシステムメニューの右端から測る。インベントリは開くときに
    -- 右から滑り込んでくる(inventory.xml の open="pip")ので、開いた直後の位置は画面の外にあり、
    -- それで測ると重なるボタンが 1 つも無いことになって縮まなかった(実機で、開き直したときに発生)
    local right = menu:GetGlobalX() + menu:GetWidth()
    local left = right - inventory:GetWidth()
    local top, top_name
    for i = 0, menu:GetChildCount() - 1 do
        local child = menu:GetChildByIndex(i)
        if child and child:IsVisible() == 1 and child:GetHeight() > 0 and child:GetHeight() < menu:GetHeight() then
            local x = child:GetGlobalX()
            if x + child:GetWidth() > left and x < right then
                local y = child:GetGlobalY()
                if not top or y < top then
                    top, top_name = y, child:GetName()
                end
            end
        end
    end
    if not top then
        if g.another_inventory_sysmenu_logged ~= "none" and
            g.vlog("another_inventory: システムメニューのボタンが窓の下に見つからない(x=%d〜%d)ので縮めない", left, right) then
            g.another_inventory_sysmenu_logged = "none"
        end
        return 0
    end
    local bottom = inventory:GetGlobalY() + full
    local cut = math.max(0, math.min(g.AINV_SYSMENU_MAX, bottom - top + g.AINV_SYSMENU_GAP))
    local sig = string.format("%d/%d/%s", bottom, top, tostring(top_name))
    if g.another_inventory_sysmenu_logged ~= sig and
        g.vlog("another_inventory: システムメニューの上端 y=%d(%s) 窓の下端 y=%d → %d 縮める", top, tostring(top_name),
            bottom, cut) then
        g.another_inventory_sysmenu_logged = sig
    end
    return cut
end

-- インベントリの幅が変わったとき(g.INV_WIDTH_FOLLOWERS)。一覧を新しい幅で並べ直す
function Another_inventory_on_width()
    if Another_inventory_active() and g.settings.another_inventory.list_mode == 1 and
        Another_inventory_view_visible() then
        Another_inventory_show(true)
    end
end

-- 解像度やシステムメニューの位置が変わったとき、素が窓の高さを決め直すので、一覧を出していれば合わせ直す
function Another_inventory_INV_FIXED_FIT_ALL(frame, msg)
    local _, fit_msg = g.get_event_args(msg)
    if (fit_msg ~= "CHANGE_RESOLUTION" and fit_msg ~= "HUD_MENU_MOVED") or not Another_inventory_active() or
        g.settings.another_inventory.list_mode ~= 1 or not Another_inventory_view_visible() then
        return
    end
    Another_inventory_show(true)
end

-- 一覧の入れ物を作り、スクロールする一覧(ainv_view)を返す。
-- 入れ物は素のバッグの枠(invFixedGboxTpl)と同じ幅で、上はバッグのタブの段まで広げる
function Another_inventory_view(inventory)
    local group = inventory:GetChild("inventoryGbox")
    local tpl = group and GET_CHILD_RECURSIVELY(group, "invFixedGboxTpl")
    if not tpl then
        g.vlog("{#FF6347}another_inventory: 素の invFixedGboxTpl が無いので一覧を出せない(インベントリの作りが変わった?){/}")
        return nil
    end
    local top = math.min(g.AINV_TOP, tpl:GetY())
    local w, h = tpl:GetWidth(), tpl:GetY() + tpl:GetHeight() - top - (g.another_inventory_shrunk or 0)
    local root = group:CreateOrGetControl("groupbox", g.AINV_ROOT, tpl:GetX(), top, w, h)
    AUTO_CAST(root)
    root:SetOffset(tpl:GetX(), top)
    root:Resize(w, h)
    -- 下地は Another Warehouse の一覧(gb)と同じ茶色にそろえる。素の一覧の白い下地
    -- (inventoryitemGbox, y=108 から)は、この窓が上の段から下端まで覆うので見えない
    root:SetSkinName("test_frame_midle")
    root:EnableHitTest(1)
    root:EnableScrollBar(0)
    root:SetEventScript(ui.DROP, "Another_inventory_on_drop")
    local equip_h = Another_inventory_equip_panel(root, w)
    -- 一覧は装備の枠の下に隙間を空けて置く(装備の枠は下地の色を変えて、一覧と分けて見せる)
    local top_h = equip_h > 0 and (equip_h + g.AINV_EQUIP_SPLIT) or 0
    local list_h = h - top_h
    local jump = root:CreateOrGetControl("groupbox", g.AINV_JUMP, 0, top_h, g.AINV_JUMP_W, list_h)
    AUTO_CAST(jump)
    jump:SetOffset(0, top_h)
    jump:Resize(g.AINV_JUMP_W, list_h)
    jump:SetSkinName("None")
    jump:EnableScrollBar(1)
    jump:SetScrollBarSkinName("tos_renewal_vscroll")
    local view = root:CreateOrGetControl("groupbox", g.AINV_VIEW, g.AINV_JUMP_W + 2, top_h,
        w - g.AINV_JUMP_W - 2, list_h)
    AUTO_CAST(view)
    view:SetOffset(g.AINV_JUMP_W + 2, top_h)
    view:Resize(w - g.AINV_JUMP_W - 2, list_h)
    view:SetSkinName("None")
    view:EnableHitTest(1)
    view:EnableScrollBar(1)
    view:SetScrollBarSkinName("tos_renewal_vscroll")
    view:SetEventScript(ui.DROP, "Another_inventory_on_drop")
    return view
end

-- 一覧の上の装備の枠を作り、その高さを返す。作れなければ 0(一覧だけ出す)。
-- 素の部品(common_itemslotSet)を置き、使う部位だけを g.AINV_EQUIP_VIEWS の並びへ詰め直して、
-- 残り(キャラの絵・武器の入れ替えボタン・装備したときの光など)は隠す。
-- 左に「装備」「外見」のボタンを置き、選んだほうの入れ物(gbox_Equipped / gbox_Dressed)だけを出す
function Another_inventory_equip_panel(root, w)
    local x0 = g.AINV_EQUIP_TAB_W + 4
    local s, layout = Another_inventory_equip_slot_size(w - x0)
    local gap = g.AINV_EQUIP_GAP
    local h = gap + #g.AINV_EQUIP_VIEWS.equip[layout] * (s + gap) + gap
    -- 装備の枠の下地。一覧(茶色)より暗い色にして分ける。素の部品より先に作って下に敷く
    -- (バッグ表示へ戻すと素の部品だけ外すので、作り直したときも素の部品が上に来る)
    local bg = root:CreateOrGetControl("groupbox", g.AINV_EQUIP_BG, 0, 0, w, h)
    AUTO_CAST(bg)
    bg:Resize(w, h)
    bg:SetSkinName(g.AINV_EQUIP_BG_SKIN)
    bg:EnableHitTest(0)
    bg:EnableScrollBar(0)
    local panel = root:CreateOrGetControlSet("common_itemslotSet", g.AINV_EQUIP, 0, 0)
    if not panel then
        g.vlog("{#FF6347}another_inventory: 素の common_itemslotSet が作れないので装備の枠は出さない{/}")
        DESTROY_CHILD_BYNAME(root, g.AINV_EQUIP_BG)
        return 0
    end
    AUTO_CAST(panel)
    panel:SetGravity(ui.LEFT, ui.TOP)
    panel:SetOffset(0, 0)
    panel:Resize(w, h)
    local current = g.settings.another_inventory.equip_view
    if not g.AINV_EQUIP_VIEWS[current] then
        current = "equip"
    end
    local keep = {}
    local placed, hidden = 0, 0
    local borrowed = {}
    for i, key in ipairs(g.AINV_EQUIP_VIEW_ORDER) do
        local def = g.AINV_EQUIP_VIEWS[key]
        local box = panel:GetChild(def.box)
        if box then
            AUTO_CAST(box)
            keep[def.box] = keep[def.box] or key == current
            Another_inventory_equip_place(box, x0, 0, w - x0, h)
            -- 素の入れ物はスクロールバー付き。詰め直すと隠した部品のぶん中身が大きくなりスクロールが出る
            box:EnableScrollBar(0)
            box:SetScrollPos(0)
            local n, borrow = Another_inventory_equip_layout(box, def[layout], w - x0)
            placed = placed + (key == current and n or 0)
            if key == current then
                borrowed = borrow
            end
        end
        Another_inventory_equip_tab(panel, key, 2, gap + (i - 1) * (s + gap), key == current)
        keep["ainv_equip_tab_" .. key] = true
    end
    -- 借りた部位(装備の段のヘアコス)。入れ物の配置はどちらの段でも一度作り直しているので、全部並べた後に
    -- 借りた部位のぶんだけへ縮めて重ねる(先に縮めると、外見の段の並べ直しで元の大きさへ戻される)
    for _, b in ipairs(borrowed) do
        local other = panel:GetChild(b.from)
        if other then
            AUTO_CAST(other)
            keep[b.from] = true
            Another_inventory_equip_place(other, x0 + b.x, b.y, #b.spots * (s + gap) - gap, s)
            local inner = {}
            for i, spot in ipairs(b.spots) do
                placed = placed + Another_inventory_equip_spot(other, spot, (i - 1) * (s + gap), 0, inner)
            end
            for i = 0, other:GetChildCount() - 1 do
                local child = other:GetChildByIndex(i)
                if child then
                    child:ShowWindow(inner[child:GetName()] and 1 or 0)
                end
            end
        end
    end
    -- panel の直下は、選んだほうの入れ物と左のボタンだけを出す(キャラの絵・素のタブなどは隠す)。
    -- 入れ物の中の部品の出し入れは Another_inventory_equip_layout が決める
    for i = 0, panel:GetChildCount() - 1 do
        local child = panel:GetChildByIndex(i)
        if child then
            if keep[child:GetName()] == true then
                child:ShowWindow(1)
            else
                child:ShowWindow(0)
                hidden = hidden + 1
            end
        end
    end
    for _, name in ipairs(g.AINV_EQUIP_HIDE) do
        local ctrl = GET_CHILD_RECURSIVELY(panel, name)
        if ctrl then
            ctrl:ShowWindow(0)
        end
    end
    local sig = current .. placed .. "/" .. s
    if g.another_inventory_equip_logged ~= sig and
        g.vlog("another_inventory: 装備の枠(%s) %d 部位を並べた(隠した部品 %d 高さ %d 枠 %d 幅 %d 武器セット %d)",
            current, placed, hidden, h, s, w - x0, Another_inventory_weapon_set_current()) then
        g.another_inventory_equip_logged = sig
    end
    return h
end

-- 1 段の幅のうち、枠の数と、枠以外(区切り・武器セットのボタン)の幅
function Another_inventory_equip_row_measure(row)
    local gap, sep, set_w = g.AINV_EQUIP_GAP, g.AINV_EQUIP_SEP, g.AINV_EQUIP_SET_W
    local slots, fixed = 0, 0
    for _, entry in ipairs(row) do
        if entry == "|" then
            fixed = fixed + sep
        elseif type(entry) == "table" and entry.set then
            fixed = fixed + set_w + gap
        else
            slots = slots + (type(entry) == "table" and #entry.spots or 1)
        end
    end
    return slots, fixed
end

-- 枠の大きさ。どの段も幅 w に収まる大きさ(上限 g.AINV_EQUIP_SLOT)にそろえる。
-- 装備の段にヘアコスを足すと、上限の大きさでは 1 段に収まらない。
-- 2 段(rows)で下限より小さくなるなら 3 段(compact)で測り直す。使う並びの名前も返す
function Another_inventory_equip_slot_size(w)
    local s, layout
    for _, name in ipairs({"rows", "compact"}) do
        s, layout = g.AINV_EQUIP_SLOT, name
        for _, def in pairs(g.AINV_EQUIP_VIEWS) do
            for _, row in ipairs(def[name]) do
                local slots, fixed = Another_inventory_equip_row_measure(row)
                if slots > 0 then
                    s = math.min(s, math.floor((w - fixed) / slots) - g.AINV_EQUIP_GAP)
                end
            end
        end
        if s >= g.AINV_EQUIP_SLOT_MIN then
            break
        end
    end
    s = math.max(g.AINV_EQUIP_SLOT_MIN, s)
    g.another_inventory_equip_s = s
    return s, layout
end

-- 1 つの入れ物の中を、rows の並びへ詰め直す。置いた部位の数と、借りる部位({from=...})の置き場所を返す。
-- 置かなかった部品(装備したときの光・武器の入れ替えボタンなど)は隠す
function Another_inventory_equip_layout(box, rows, w)
    local s, gap, sep, set_w = g.another_inventory_equip_s, g.AINV_EQUIP_GAP, g.AINV_EQUIP_SEP, g.AINV_EQUIP_SET_W
    local keep = {}
    local placed = 0
    local borrowed = {}
    for r, row in ipairs(rows) do
        local slots, fixed = Another_inventory_equip_row_measure(row)
        local row_w = fixed + slots * (s + gap)
        local x = math.max(0, math.floor((w - row_w) / 2))
        local y = gap + (r - 1) * (s + gap)
        for _, entry in ipairs(row) do
            if entry == "|" then
                x = x + sep
            elseif type(entry) == "table" and entry.set then
                Another_inventory_weapon_set_button(box, entry.set, x, y, set_w, s)
                keep["ainv_wset_" .. entry.set] = true
                x = x + set_w + gap
            elseif type(entry) == "table" and entry.from then
                borrowed[#borrowed + 1] = {
                    from = entry.from,
                    spots = entry.spots,
                    x = x,
                    y = y
                }
                x = x + #entry.spots * (s + gap)
            elseif type(entry) == "table" then
                -- 武器: 入れ物(WEAPON_bg / SW_bg)を枠 2 つぶんの大きさにして、中に並べる
                local holder = GET_CHILD_RECURSIVELY(box, entry.box)
                if holder then
                    AUTO_CAST(holder)
                    keep[entry.box] = true
                    Another_inventory_equip_place(holder, x, y, #entry.spots * (s + gap) - gap, s)
                    holder:EnableScrollBar(0)
                    holder:SetScrollPos(0)
                    holder:ShowWindow(1)
                    for i, spot in ipairs(entry.spots) do
                        placed = placed + Another_inventory_equip_spot(holder, spot, (i - 1) * (s + gap), 0, keep)
                    end
                end
                x = x + #entry.spots * (s + gap)
            else
                placed = placed + Another_inventory_equip_spot(box, entry, x, y, keep)
                -- 遺物・コアの管理を開く小さなボタンは枠の下の角へ
                local manager = (entry == "RELIC" and "relic_manager") or (entry == "CORE" and "core_manager")
                local pic = manager and box:GetChild(manager)
                if pic then
                    keep[manager] = true
                    Another_inventory_equip_place(pic, entry == "RELIC" and (x + s - 22) or (x - 4), y + s - 22, 26, 26)
                end
                x = x + s + gap
            end
        end
    end
    -- 入れ物の中で、置かなかった部品を隠す(武器の入れ物の中も)
    local parents = {box}
    for _, name in ipairs({"WEAPON_bg", "SW_bg"}) do
        local holder = box:GetChild(name)
        if holder then
            parents[#parents + 1] = holder
        end
    end
    for _, parent in ipairs(parents) do
        AUTO_CAST(parent)
        for i = 0, parent:GetChildCount() - 1 do
            local child = parent:GetChildByIndex(i)
            if child then
                child:ShowWindow(keep[child:GetName()] and 1 or 0)
            end
        end
    end
    return placed, borrowed
end

-- 左の「装備」「外見」のボタン
function Another_inventory_equip_tab(panel, key, x, y, selected)
    local labels = g.lang == "Japanese" and {
        equip = "装備",
        look = "外見"
    } or {
        equip = "Equip",
        look = "Look"
    }
    local btn = panel:CreateOrGetControl("button", "ainv_equip_tab_" .. key, x, y, g.AINV_EQUIP_TAB_W,
        g.another_inventory_equip_s)
    AUTO_CAST(btn)
    btn:SetGravity(ui.LEFT, ui.TOP)
    btn:SetOffset(x, y)
    btn:Resize(g.AINV_EQUIP_TAB_W, g.another_inventory_equip_s)
    btn:SetSkinName("test_pvp_btn")
    btn:SetText(string.format("{ol}{s15}%s%s{/}{/}", selected and "{#FFD800}" or "{#AAAAAA}", labels[key]))
    btn:SetColorTone(selected and "FFFFFFFF" or "FF888888")
    btn:SetEventScript(ui.LBUTTONUP, "Another_inventory_equip_tab_click")
    btn:SetEventScriptArgString(ui.LBUTTONUP, key)
    btn:ShowWindow(1)
end

function Another_inventory_equip_tab_click(frame, ctrl, key, num)
    if not g.AINV_EQUIP_VIEWS[key] or g.settings.another_inventory.equip_view == key then
        return
    end
    g.settings.another_inventory.equip_view = key
    _nexus_addons_p_save_settings()
    g.vlog("another_inventory: 装備の枠を %s に切り替えた", key)
    local view = Another_inventory_view_visible()
    local root = view and view:GetParent()
    if root then
        Another_inventory_equip_panel(root, root:GetWidth())
        Another_inventory_equip_redraw(root:GetTopParentFrame())
    end
end

-- 武器セットのボタン。押したセットへ、右クリックで装備する武器を入れる(Another_inventory_ITEM_EQUIP_MSG)
function Another_inventory_weapon_set_button(box, set, x, y, w, h)
    local btn = box:CreateOrGetControl("button", "ainv_wset_" .. set, x, y, w, h)
    AUTO_CAST(btn)
    btn:SetGravity(ui.LEFT, ui.TOP)
    btn:SetOffset(x, y)
    btn:Resize(w, h)
    btn:SetSkinName("test_pvp_btn")
    local selected = Another_inventory_weapon_set_current() == set
    btn:SetText(string.format("{ol}{s16}%s%d{/}{/}", selected and "{#FFD800}" or "{#AAAAAA}", set))
    btn:SetColorTone(selected and "FFFFFFFF" or "FF888888")
    btn:SetTextTooltip(g.lang == "Japanese" and
                           string.format("{ol}武器セット %d{nl}選ぶと、一覧で右クリックした武器をこのセットに装備します", set) or
                           string.format("{ol}Weapon set %d{nl}Right-clicked weapons in the list are equipped to this set", set))
    btn:SetEventScript(ui.LBUTTONUP, "Another_inventory_weapon_set_click")
    btn:SetEventScriptArgNumber(ui.LBUTTONUP, set)
    btn:ShowWindow(1)
end

-- 押したセットを素の「選択中の武器セット」にする。素のキャラクター情報(F1)の武器セットと同じ値
-- (装備の窓 INV_EQUIP_FRAME_NAME の CURRENT_WEAPON_INDEX)を素の DO_WEAPON_SLOT_CHANGE で書くので、
-- F1 の「選択中」も一緒に動く。ボタンの描き直しは DO_WEAPON_SLOT_CHANGE の後ろのフックで行う
function Another_inventory_weapon_set_click(frame, ctrl, str, set)
    if type(DO_WEAPON_SLOT_CHANGE) ~= "function" then
        g.vlog("{#FF6347}another_inventory: 素の DO_WEAPON_SLOT_CHANGE が無いので武器セットを選べない{/}")
        return
    end
    local ok, err = pcall(DO_WEAPON_SLOT_CHANGE, Another_inventory_equip_frame(), set)
    g.vlog("another_inventory: 武器セットを %d にした(素の選択中 %s)%s", set, tostring(Another_inventory_weapon_set_selected()),
        ok and "" or (" 失敗 " .. tostring(err)))
    Another_inventory_weapon_set_repaint(ui.GetFrame("inventory"))
end

function Another_inventory_equip_frame()
    return type(INV_EQUIP_FRAME_NAME) == "string" and ui.GetFrame(INV_EQUIP_FRAME_NAME) or nil
end

-- 素の「選択中の武器セット」(1 / 2)。素がまだ決めていなければ nil
function Another_inventory_weapon_set_selected()
    local frame = Another_inventory_equip_frame()
    local index = frame and frame:GetUserIValue("CURRENT_WEAPON_INDEX") or 0
    if index == 1 or index == 2 then
        return index
    end
    return nil
end

-- ボタンに出すセット。素の F1 と同じ読み方(素の STATUS_F1_ACTION_WEAPON_SET):
-- 選択中の武器セットがあればそれ、無ければ手に持っているセット(GetActiveWeaponLine が 1 ならサブ側 = 2)
function Another_inventory_weapon_set_current()
    local selected = Another_inventory_weapon_set_selected()
    if selected then
        return selected
    end
    return Another_inventory_weapon_set_held() or 1
end

-- 手に持っている武器セット(1 / 2)。分からなければ nil
function Another_inventory_weapon_set_held()
    local line = quickslot and quickslot.GetActiveWeaponLine and quickslot.GetActiveWeaponLine()
    if line == nil then
        return nil
    end
    return line == 1 and 2 or 1
end

-- F1 の武器セット・武器の持ち替えのキーなどで素が選択中のセットを変えたら、ボタンも描き直す
function Another_inventory_DO_WEAPON_SLOT_CHANGE()
    if not Another_inventory_active() then
        return
    end
    local inventory = ui.GetFrame("inventory")
    if inventory and inventory:IsVisible() == 1 then
        Another_inventory_weapon_set_repaint(inventory)
    end
end

-- 武器セットのボタンを描き直す(持ち替えたとき、押していなければ表示も持っている側へ移す)
function Another_inventory_weapon_set_repaint(inventory)
    for _, n in ipairs({1, 2}) do
        local btn = GET_CHILD_RECURSIVELY(inventory, "ainv_wset_" .. n)
        local box = btn and btn:GetParent()
        if box then
            Another_inventory_weapon_set_button(box, n, btn:GetX(), btn:GetY(), btn:GetWidth(), btn:GetHeight())
        end
    end
end

-- 右クリックでの装備(素の ITEM_EQUIP_MSG。装備先を決めずに呼ばれる)のうち、一覧を出している間の武器だけ、
-- **手に持っていない側の武器セットを選んでいるとき**に、そのセットの部位を渡す。
-- 部位は素のドラッグ(STATUS_SLOT_DROP)と同じく枠の名前(RH / RH_SUB …)。
-- それ以外はそのまま素へ渡す
function Another_inventory_ITEM_EQUIP_MSG(inv_item, slot_name, from_right_click, ...)
    if slot_name == nil and from_right_click and inv_item then
        local spot = Another_inventory_weapon_spot(inv_item)
        if spot then
            g.vlog("another_inventory: 右クリックの武器を武器セット %s(%s)へ装備する",
                tostring(Another_inventory_weapon_set_selected()), spot)
            slot_name = spot
        end
        Another_inventory_weapon_report(inv_item, spot)
    end
    return g.FUNCS["ITEM_EQUIP_MSG"](inv_item, slot_name, from_right_click, ...)
end

-- 右クリックした武器が結局どの部位に入ったかをログに残す(バッグ表示のときも出す)。
-- 素の item.Equip がどのセットのどちらの手へ入れるかは Lua から読めないので、前後の中身で見分ける
function Another_inventory_weapon_report(inv_item, spot)
    local default = TryGetProp(GetIES(inv_item:GetObject()), "DefaultEqpSlot", "None")
    if type(default) ~= "string" or not string.match(default, "^[RL]H") then
        return
    end
    g.vlog("another_inventory: 右クリックの武器 前 %s#%s DefaultEqpSlot=%s 指定=%s 選択中=%s 手に持っている=%s 中身 %s",
        tostring(TryGetProp(GetIES(inv_item:GetObject()), "ClassName", "None")),
        string.sub(tostring(inv_item:GetIESID()), -5), default, tostring(spot),
tostring(Another_inventory_weapon_set_selected()), tostring(Another_inventory_weapon_set_held()),
        Another_inventory_weapon_spots_text())
    ReserveScript(string.format("Another_inventory_weapon_report_after(%q)", inv_item:GetIESID()), 1)
end

function Another_inventory_weapon_report_after(guid)
    local landed = nil
    for _, spot in ipairs({"RH", "LH", "RH_SUB", "LH_SUB"}) do
        local equipped = session.GetEquipItemBySpot(item.GetEquipSpotNum(spot))
        if equipped and equipped:GetIESID() == guid then
            landed = spot
        end
    end
    g.vlog("another_inventory: 右クリックの武器 後 #%s 入った部位=%s 中身 %s", string.sub(guid, -5),
        tostring(landed or "なし"), Another_inventory_weapon_spots_text())
end

function Another_inventory_weapon_spots_text()
    local texts = {}
    for _, spot in ipairs({"RH", "LH", "RH_SUB", "LH_SUB"}) do
        local equipped = session.GetEquipItemBySpot(item.GetEquipSpotNum(spot))
        texts[#texts + 1] = string.format("%s=[%s#%s]", spot, tostring(Another_inventory_weapon_spot_default(spot)),
            equipped and string.sub(tostring(equipped:GetIESID()), -5) or "-")
    end
    return table.concat(texts, " ")
end

function Another_inventory_weapon_spot(inv_item)
    -- 素が選択中の武器セットを決めていなければ素に任せる(素は部位を渡さず、手に持っている側へ入れる)
    local set = Another_inventory_weapon_set_selected()
    if not Another_inventory_active() or not set or not Another_inventory_view_visible() then
        return nil
    end
    local obj = GetIES(inv_item:GetObject())
    -- DefaultEqpSlot は「本来の手 + 持てるもう一方の手」の並び(item_Equip.ies を数えた 2026-12-26 時点):
    --   "RH" … 両手武器・槍・杖など / "RH LH" … 片手剣(左手にも持てる)
    --   "LH" … 盾・トリンケット / "LH RH" … ダガー・ピストル・アーティファクト(右手にも持てる)
    -- **先頭の手で決める。** 以前は "LH RH" を拾っておらず、ダガーは部位を渡さずに素へ回っていた
    -- (素は手に持っている側のセットへ入れるので、選んだセットと違う側へ行き、
    -- 「主装備を先に着用する必要があります」で弾かれていた)。
    local default = TryGetProp(obj, "DefaultEqpSlot", "None")
    -- **選んだセットを手に持っているなら素に任せる。** 素は手に持っている側のセットへ入れるので行き先は合い、
    -- メインか補助かは職や武器の組み合わせを知っているゲーム側が決める(こちらで決めると職ごとの違いで弾かれる)。
    -- 素に「セットだけ」を指定する渡し方は無いので、持っていない側へ入れるときだけ下で手まで決める
    local held = Another_inventory_weapon_set_held()
    if held == set then
        local main, off = set == 2 and "RH_SUB" or "RH", set == 2 and "LH_SUB" or "LH"
        g.vlog("another_inventory: 右クリックの武器は素に任せる DefaultEqpSlot=%s 今の %s=%s %s=%s (セット %d を手に持っている)",
            tostring(default), main, tostring(Another_inventory_weapon_spot_default(main)), off,
            tostring(Another_inventory_weapon_spot_default(off)), set)
        return nil
    end
    local hand = type(default) == "string" and string.match(default, "^(%u%u)") or nil
    local sub = set == 2
    -- ただし "RH LH"(片手剣)は、**選んだセットのメインがダガー・ピストルなら左手へ入れる**。
    -- スカウト系はメインがダガー / ピストル、補助が片手剣か盾の組み合わせで、片手剣をメインへ送ると
    -- 「装備をこの位置に着用できません」で弾かれる(利用者のログから)。メインが剣なら今までどおり入れ替える
    local main = sub and "RH_SUB" or "RH"
    local main_default = Another_inventory_weapon_spot_default(main)
    -- 逆に "LH RH"(ダガー・ピストルなど)は、**メインが空なら右手へ入れる**。メインが空のまま左手を指定すると
    -- 弾かれ、片手剣もメインに入らない職では、そのセットに 1 本も入れられなくなる(実機のログで確認)。
    -- **メインも "LH RH" なら右手の入れ替えにする。** メインにダガーを持つ職は補助にダガーを持てず、
    -- 補助が空でも「装備をこの位置に着用できません」で弾かれる(実機のログで確認)
    if default == "RH LH" and main_default == "LH RH" then
        hand = "LH"
    elseif default == "LH RH" and (main_default == nil or main_default == "LH RH") then
        hand = "RH"
    end
    g.vlog("another_inventory: 右クリックの部位 DefaultEqpSlot=%s メイン(%s)=%s -> %s (セット %d / 手に持っているのは %s)",
        tostring(default), main, tostring(main_default), tostring(hand), set, tostring(held))
    if hand == "RH" then
        return sub and "RH_SUB" or "RH"
    elseif hand == "LH" then
        return sub and "LH_SUB" or "LH"
    end
    return nil
end

-- 武器の部位に入っている品物の DefaultEqpSlot。空なら nil
-- (素は空の部位にも NoWeapon などの品物を入れているので、nil だけでは見分けられない)
function Another_inventory_weapon_spot_default(spot)
    local equipped = session.GetEquipItemBySpot(item.GetEquipSpotNum(spot))
    local object = equipped and equipped:GetObject()
    local obj = object and GetIES(object)
    if obj == nil or IS_NO_EQUIPITEM(obj) == 1 then
        return nil
    end
    return TryGetProp(obj, "DefaultEqpSlot", "None")
end

-- 部位 1 つ(枠と、空のときの下絵 <部位>_bg)を置く。置けたら 1
function Another_inventory_equip_spot(parent, spot, x, y, keep)
    local slot = parent:GetChild(spot)
    if not slot then
        return 0
    end
    keep[spot] = true
    Another_inventory_equip_place(slot, x, y, g.another_inventory_equip_s, g.another_inventory_equip_s)
    slot:ShowWindow(1)
    -- 落とし先は自前の受け口へ(Another_inventory_equip_drop)
    slot:SetEventScript(ui.DROP, "Another_inventory_equip_drop")
    local bg = parent:GetChild(spot .. "_bg")
    if bg then
        keep[spot .. "_bg"] = true
        Another_inventory_equip_place(bg, x, y, g.another_inventory_equip_s, g.another_inventory_equip_s)
    end
    return 1
end

function Another_inventory_equip_place(ctrl, x, y, w, h)
    ctrl:SetGravity(ui.LEFT, ui.TOP)
    ctrl:SetMargin(x, y, 0, 0)
    ctrl:SetOffset(x, y)
    ctrl:Resize(w, h)
end

-- 装備の枠を素の関数で描き直す(枠が無ければ何もしない)
function Another_inventory_equip_redraw(inventory)
    if not inventory or not GET_CHILD_RECURSIVELY(inventory, g.AINV_EQUIP) then
        return
    end
    local ok, err = pcall(STATUS_EQUIP_SLOT_SET, inventory)
    if not ok then
        g.vlog("{#FF6347}another_inventory: 素の STATUS_EQUIP_SLOT_SET で失敗 %s{/}", tostring(err))
    end
    Another_inventory_weapon_set_repaint(inventory)
end

-- 装備の枠への落とし先。素の STATUS_SLOT_DROP は「inventory の窓から来たもの」を
-- session.GetInvItem(<持ち上げた品物の ext>) として装備する。素の装備の部品を inventory の中に置いたので、
-- 装備の枠から持ち上げたもの(ext は部位の番号)も inventory から来たことになり、その番号の位置にある
-- 関係ない品物を装備しにいってしまう。装備の枠から来たものは何もしない(素の装備欄でも部位どうしの移動はない)
function Another_inventory_equip_drop(frame, ctrl, str, num)
    if Another_inventory_from_equip(ui.GetLiftIcon()) then
        g.vlog("another_inventory: 装備の枠どうしのドラッグは何もしない")
        return
    end
    return STATUS_SLOT_DROP(frame, ctrl, str, num)
end

-- 持ち上げた品物が一覧の上の装備の枠から来たか
function Another_inventory_from_equip(lift)
    local ctrl = lift and lift:GetParent()
    for _ = 1, 8 do
        if not ctrl then
            return false
        end
        if ctrl:GetName() == g.AINV_EQUIP then
            return true
        end
        ctrl = ctrl:GetParent()
    end
    return false
end

function Another_inventory_view_visible()
    local inventory = ui.GetFrame("inventory")
    if not inventory or inventory:IsVisible() == 0 then
        return nil
    end
    local group = inventory:GetChild("inventoryGbox")
    local root = group and group:GetChild(g.AINV_ROOT)
    if root and root:IsVisible() == 1 then
        local view = root:GetChild(g.AINV_VIEW)
        if view then
            AUTO_CAST(view)
            return view
        end
    end
    return nil
end

-- 左の列のボタン。押すと、そのカテゴリの見出しが一覧の一番上へ来るようにスクロールする
-- (AWH の左のタブと違い、絞り込まずに飛ぶだけ。一覧はスクロールで全部見られるのが目的なので)
function Another_inventory_build_jump(view, tags, header_y)
    local root = view:GetParent()
    local jump = root and root:GetChild(g.AINV_JUMP)
    if not jump then
        return
    end
    AUTO_CAST(jump)
    jump:RemoveAllChild()
    g.another_inventory_header_y = header_y
    g.another_inventory_jump_tags = tags
    Another_inventory_paint_jump(jump)
end

-- 左の列の絵を(作り直さずに)描き直す。選択中のカテゴリだけ _clicked の絵にする。
-- 押したときもこれを通す。以前は押したときだけ GetChildByIndex で子を辿って描き直していたが、
-- 選択中の絵が変わらず、開き直したときだけ光る形で出ていた。作るときと同じ並び(tags)で
-- 名前から引き直せば、作った直後と押した後で必ず同じ見た目になる
function Another_inventory_paint_jump(jump)
    -- 絵は旧来のインベントリのタブ絵(g.INV_TAG_ICONS。Another Warehouse の左のタブと同じ)
    for i, entry in ipairs(g.another_inventory_jump_tags or {}) do
        local pic = g.inv_tag_icon_tab(jump, "ainv_jump_" .. entry.tag, 2, (i - 1) * g.AINV_JUMP_STEP,
            Another_inventory_cat_icon(entry.tag),
            g.another_inventory_jumped == entry.tag, string.format("%s (%d)", entry.label, entry.count))
        pic:SetEventScript(ui.LBUTTONUP, "Another_inventory_jump_click")
        pic:SetEventScriptArgString(ui.LBUTTONUP, entry.tag)
    end
    jump:Invalidate()
end

function Another_inventory_jump_click(frame, ctrl, tag, num)
    local view = Another_inventory_view_visible()
    local y = g.another_inventory_header_y and g.another_inventory_header_y[tag]
    if not view or not y then
        g.vlog("another_inventory: %s へ飛べない(一覧=%s 見出しの位置=%s)", tostring(tag), tostring(view ~= nil),
            tostring(y))
        return
    end
    g.another_inventory_jumped = tag
    g.vlog("another_inventory: %s へ飛んだ(y=%d)", tag, y)
    -- 畳んであっても見出しの位置へは飛べる(畳みは見出しのクリックで開く)
    view:SetScrollPos(y)
    view:InvalidateScrollBar()
    local root = view:GetParent()
    local jump = root and root:GetChild(g.AINV_JUMP)
    if jump then
        AUTO_CAST(jump)
        Another_inventory_paint_jump(jump)
    end
end

-- 品物 → (タグ, 小分類)。素のインベントリで描かない品物(シルバー・隠し品)は nil
function Another_inventory_classify(item_cls)
    if item_cls == nil then
        return nil
    end
    if type(INV_IS_HIDDEN_ITEM) == "function" and INV_IS_HIDDEN_ITEM(item_cls) then
        return nil
    end
    if type(INV_GET_ITEM_TAG) ~= "function" then
        return "Other", nil
    end
    local tag, detail = INV_GET_ITEM_TAG(item_cls)
    return tag or "Other", detail
end

function Another_inventory_label(key)
    if type(Another_warehouse_tag_label) == "function" then
        return Another_warehouse_tag_label(key)
    end
    return tostring(key)
end

function Another_inventory_detail_order(tag, detail)
    -- 展示スロットごとの遺物は、素の「遺物」の位置に 1 → 2 → 3 → その他 の順で並べる
    local slot = Another_inventory_relic_detail_slot(detail)
    if slot then
        return Another_inventory_detail_order(tag, g.AINV_RELIC_DETAIL) + (slot == 0 and 4 or slot) / 10
    end
    local list = (g.AWH_TAG_DETAILS or {})[tag] or {}
    for i, known in ipairs(list) do
        if known == detail then
            return i
        end
    end
    return #list + 1
end

-- 小見出しの名前。展示スロットごとの遺物は「遺物 1スロット」など(以前の Archeology Helper と同じ名前)
function Another_inventory_detail_label(detail)
    local slot = Another_inventory_relic_detail_slot(detail)
    if not slot then
        return Another_inventory_label(detail)
    end
    local is_jp = g.lang == "Japanese"
    if slot == 0 then
        return is_jp and "遺物 その他" or "Relics - Other"
    end
    return is_jp and string.format("遺物 %dスロット", slot) or string.format("Relics - Slot %d", slot)
end

-- 小分類のキーが展示スロットごとの遺物なら、その番号(その他は 0)
function Another_inventory_relic_detail_slot(detail)
    if type(detail) ~= "string" or string.sub(detail, 1, #g.AINV_RELIC_PREFIX) ~= g.AINV_RELIC_PREFIX then
        return nil
    end
    return tonumber(string.sub(detail, #g.AINV_RELIC_PREFIX + 1))
end

-- 遺物の展示スロット(1 / 2 / 3、展示に入らない遺物は 0)。遺物でなければ nil。
-- ClassName は「系統名 + 等級(_N / _M / _R)」で、系統名から archeology_base_list の行を引く
-- (素の GET_ARCEX_SLOT_INFO_BY_ITEM_CLASS と同じ引き方。Archeology Helper の番号の印とも同じ)
function Another_inventory_relic_slot(item_cls)
    local class_name = TryGetProp(item_cls, "ClassName", "None")
    if type(class_name) ~= "string" or string.sub(class_name, 1, 4) ~= "Arc_" then
        return nil
    end
    if not (shared_archeology and shared_archeology.get_base_profile and GET_ARCHEOLOGY_RELIC_FAMILY_CLASS_NAME) then
        return 0
    end
    local profile = shared_archeology.get_base_profile(GET_ARCHEOLOGY_RELIC_FAMILY_CLASS_NAME(class_name))
    return profile and g.AINV_RELIC_SLOTS[profile.exhibitSlotType or "None"] or 0
end

-- 遺物 1 つの並びの鍵。rank = 等級(高いほど前)、opts = 効果の並び(接頭 → 接尾。素のツールチップと同じ)
function Another_inventory_relic_key(item_cls)
    local class_name = TryGetProp(item_cls, "ClassName", "None")
    local key = {
        rank = g.AINV_RELIC_RANK[string.sub(class_name, -2)] or 0,
        opts = {},
        class_name = class_name
    }
    local metas = {}
    for _, prop in ipairs({"Arc_Prefix", "Arc_Suffix"}) do
        local meta = TryGetProp(item_cls, prop, "None")
        if meta ~= nil and meta ~= "" and meta ~= "None" then
            metas[#metas + 1] = meta
        end
    end
    if #metas == 0 or type(GET_ARCHEOLOGY_OPTION_INFO) ~= "function" then
        return key
    end
    for _, opt in ipairs(GET_ARCHEOLOGY_OPTION_INFO(table.concat(metas, ",")) or {}) do
        local category = type(GET_ARCHEOLOGY_EXHIBITION_EFFECT_CATEGORY_KEY) == "function" and
                             GET_ARCHEOLOGY_EXHIBITION_EFFECT_CATEGORY_KEY(opt.tag) or "Combat"
        key.opts[#key.opts + 1] = {
            category = g.AINV_RELIC_CATEGORY[category] or 99,
            weight = g.AINV_RELIC_EFFECT[opt.tag] or 999,
            tag = tostring(opt.tag),
            value = tonumber(opt.value) or 0
        }
    end
    return key
end

-- 遺物の並び: 等級の高い順 → 効果(1 つ目から順に、大分類 → 効果の種類 → 数値の高い順)→ 通常の並び
function Another_inventory_relic_before(a, b)
    local x, y = a.relic, b.relic
    if not x or not y then
        return Another_inventory_before(a, b)
    end
    if x.rank ~= y.rank then
        return x.rank > y.rank
    end
    for i = 1, math.max(#x.opts, #y.opts) do
        local p, q = x.opts[i], y.opts[i]
        if not p or not q then
            return p ~= nil -- 効果の多いほうを前へ
        end
        if p.category ~= q.category then
            return p.category < q.category
        elseif p.weight ~= q.weight then
            return p.weight < q.weight
        elseif p.tag ~= q.tag then
            return p.tag < q.tag
        elseif p.value ~= q.value then
            return p.value > q.value
        end
    end
    if x.class_name ~= y.class_name then
        return x.class_name < y.class_name
    end
    return Another_inventory_before(a, b)
end

-- 大見出しの並び = 素のフィルタの並び(INV_GET_ITEM_TAGS)。どれにも当たらないものは末尾の「その他」
function Another_inventory_tag_order()
    local order = {}
    if type(INV_GET_ITEM_TAGS) == "function" then
        for _, tag in ipairs(INV_GET_ITEM_TAGS()) do
            order[#order + 1] = tag
        end
    end
    order[#order + 1] = "Other"
    return order
end

function Another_inventory_search_cap(inventory)
    local cap = inventory:GetUserValue("SEARCH_CAP")
    if cap == nil or cap == "None" then
        return ""
    end
    return string.lower(cap)
end

-- 素のフィルタ(インベントリ下の「フィルター」。未設定は All)
function Another_inventory_filter(inventory)
    local filter = inventory:GetUserValue("INV_QUICK_FILTER")
    if filter == nil or filter == "" or filter == "None" then
        filter = "All"
    end
    local detail = inventory:GetUserValue("INV_FILTER_DETAIL")
    if detail == nil or detail == "" then
        detail = "None"
    end
    return filter, detail
end

-- 素のフィルタと検索に合うか。素の判定(inventory.lua の _INV_FILTER_PASS / _INV_SEARCH_MATCH)は
-- local で外から呼べないので、同じ条件をここに持つ。一覧は合わない品物を出さないので、
-- 条件が素より狭いと、バッグ表示では見える品物が一覧から消える
function Another_inventory_match(item_cls, tag, detail, cap, filter, filter_detail)
    if filter ~= "All" then
        if tag ~= filter or (filter_detail ~= "None" and filter_detail ~= "All" and detail ~= filter_detail) then
            return false
        end
    end
    if cap == "" then
        return true
    end
    -- 名前(レジェンドの接頭があれば前に付ける)
    local name = Another_inventory_item_name(item_cls)
    local prefix = TryGetProp(item_cls, "LegendPrefix")
    if prefix ~= nil and prefix ~= "None" then
        local prefix_cls = GetClass("LegendSetItem", prefix)
        if prefix_cls ~= nil then
            name = Another_inventory_item_name(prefix_cls) .. " " .. name
        end
    end
    if string.find(name, cap, 1, true) then
        return true
    end
    -- イヤリングは付いている職業の名前でも当てる
    if TryGetProp(item_cls, "GroupName", "None") == "Earring" and shared_item_earring and
        shared_item_earring.get_max_special_option_count then
        for i = 1, shared_item_earring.get_max_special_option_count(TryGetProp(item_cls, "UseLv", 1)) do
            local job = TryGetProp(item_cls, "EarringSpecialOption_" .. i, "None")
            local job_cls = job ~= "None" and GetClass("Job", job) or nil
            if job_cls ~= nil and string.find(Another_inventory_item_name(job_cls), cap, 1, true) then
                return true
            end
        end
    end
    return false
end

function Another_inventory_item_name(item_cls)
    local name = item_cls.Name
    if dictionary and dictionary.ReplaceDicIDInCompStr then
        name = dictionary.ReplaceDicIDInCompStr(name)
    end
    return string.lower(tostring(name))
end

-- 並び: 等級の高い順 → レベルの高い順 → 名前 → ClassID → 枠の番号(素の整理の並びに近い形)
function Another_inventory_before(a, b)
    if a.grade ~= b.grade then
        return a.grade > b.grade
    elseif a.level ~= b.level then
        return a.level > b.level
    elseif a.name ~= b.name then
        return a.name < b.name
    elseif a.class_id ~= b.class_id then
        return a.class_id < b.class_id
    end
    return a.index < b.index
end

-- 見出しの行。押すと畳む / 開く(key は設定の collapsed のキー)
function Another_inventory_header(view, name, y, x, w, h, text, key, collapsed, font_size)
    local btn = view:CreateOrGetControl("button", name, x, y, w, h)
    AUTO_CAST(btn)
    btn:SetSkinName("None")
    btn:SetTextAlign("left", "center")
    btn:SetText(string.format("{#100D10}{s%d}{b}%s %s{/}{/}{/}", font_size, collapsed and "+" or "-", text))
    btn:SetEventScript(ui.LBUTTONUP, "Another_inventory_header_click")
    btn:SetEventScriptArgString(ui.LBUTTONUP, key)
    btn:SetTextTooltip(g.lang == "Japanese" and "{ol}クリックで畳む / 開く" or "{ol}Click to collapse / expand")
    return btn
end

function Another_inventory_header_click(frame, ctrl, key, num)
    local collapsed = g.settings.another_inventory.collapsed
    if type(collapsed) ~= "table" then
        collapsed = {}
        g.settings.another_inventory.collapsed = collapsed
    end
    collapsed[key] = (not collapsed[key]) or nil
    _nexus_addons_p_save_settings()
    local view = Another_inventory_view_visible()
    if view then
        Another_inventory_build(view, false)
    end
end

-- 一覧を作り直す。to_top = true なら先頭へ、false なら今のスクロール位置を残す
function Another_inventory_build(view, to_top)
    local inventory = ui.GetFrame("inventory")
    local scroll = to_top and 0 or view:GetScrollCurPos()
    -- 一覧を出している間に素がバッグを選び直す(装備を外したときに外した品物のバッグへ移る など)と、
    -- その枠がまた出てくる。作り直すたびに隠し直す
    Another_inventory_vanilla_bags(inventory, false, true)
    view:RemoveAllChild()
    local cap = Another_inventory_search_cap(inventory)
    local filter, filter_detail = Another_inventory_filter(inventory)
    local collapsed = g.settings.another_inventory.collapsed
    if type(collapsed) ~= "table" then
        collapsed = {}
    end
    -- 品物を集める
    local groups = {}
    local cats = {} -- 分類 → カテゴリ(品物ごとに引き直さない)
    g.another_inventory_seen_leaves = g.another_inventory_seen_leaves or {}
    local total, shown, relics = 0, 0, 0
    local inv_list = session.GetInvItemList()
    local guids = inv_list:GetGuidList()
    for i = 0, guids:Count() - 1 do
        local inv_item = inv_list:GetItemByGuid(guids:Get(i))
        if inv_item ~= nil and inv_item.count > 0 then
            local obj = inv_item:GetObject()
            local item_cls = obj and GetIES(obj)
            local tag, detail = Another_inventory_classify(item_cls)
            local vanilla_detail = detail
            -- 「消費 > その他」から以前の「プレミアム」を分ける(Another Warehouse と同じ分け方)
            if type(Another_warehouse_premium_detail) == "function" then
                detail = Another_warehouse_premium_detail(item_cls, tag, detail)
            end
            local relic_slot = (tag == "Archeology" and detail == g.AINV_RELIC_DETAIL) and
                                   Another_inventory_relic_slot(item_cls) or nil
            if relic_slot then
                detail = g.AINV_RELIC_PREFIX .. relic_slot
                relics = relics + 1
            end
            if tag then
                total = total + 1
                local name = Another_inventory_item_name(item_cls)
                if Another_inventory_match(item_cls, tag, vanilla_detail, cap, filter, filter_detail) then
                    shown = shown + 1
                    -- 分類(と細目)を決めてから、入れるカテゴリを引く。既定ではカテゴリ = タグ
                    local leaf = Another_inventory_leaf_of(item_cls, tag, detail)
                    g.another_inventory_seen_leaves[leaf] = true
                    local cat = cats[leaf]
                    if not cat then
                        cat = Another_inventory_cat_of(leaf)
                        cats[leaf] = cat
                    end
                    local group = groups[cat]
                    if not group then
                        group = {
                            count = 0,
                            details = {}
                        }
                        groups[cat] = group
                    end
                    local list = group.details[leaf]
                    if not list then
                        list = {}
                        group.details[leaf] = list
                    end
                    list[#list + 1] = {
                        item = inv_item,
                        cls = item_cls,
                        grade = tonumber(TryGetProp(item_cls, "ItemGrade", 0)) or 0,
                        level = tonumber(TryGetProp(item_cls, "UseLv", 0)) or 0,
                        name = name,
                        class_id = item_cls.ClassID,
                        index = inv_item.invIndex or 0,
                        relic = relic_slot and Another_inventory_relic_key(item_cls) or nil
                    }
                    group.count = group.count + 1
                end
            end
        end
    end
    -- 並べる
    -- 列の数は素と同じ(インベントリの幅の設定で 7 / 10 / 14)。左の列のぶん幅が減るので、枠の大きさを幅に合わせて縮める(素は 60)
    local cols = tonumber(inventory:GetUserConfig("TREE_COL_COUNT")) or 10
    local spc = 3
    local width = view:GetWidth() - g.AINV_SCROLL_W
    local slot_size = math.min(tonumber(inventory:GetUserConfig("TREE_SLOT_SIZE")) or 60,
        math.floor((width - 4 - g.AINV_INDENT + spc) / cols) - spc)
    local jump_tags = {}
    local header_y = {}
    local y = 4
    local slotsets = 0
    for _, cat in ipairs(Another_inventory_cat_order()) do
        local group = groups[cat]
        if group then
            local is_collapsed = collapsed[cat] == true
            local cat_label = Another_inventory_cat_label(cat)
            header_y[cat] = math.max(0, y - 4)
            jump_tags[#jump_tags + 1] = {
                tag = cat,
                label = cat_label,
                count = group.count
            }
            Another_inventory_header(view, "ainv_h_" .. cat, y, 4, width, g.AINV_HEADER_H,
                string.format("%s (%d)", cat_label, group.count), cat, is_collapsed, 18)
            y = y + g.AINV_HEADER_H
            if not is_collapsed then
                local leaves = {}
                for leaf, _ in pairs(group.details) do
                    leaves[#leaves + 1] = leaf
                end
                table.sort(leaves, function(a, b)
                    return Another_inventory_leaf_before(a, b, cat)
                end)
                for _, leaf in ipairs(leaves) do
                    local list = group.details[leaf]
                    local leaf_tag, detail = Another_inventory_leaf_split(leaf)
                    local ctrl_name = Another_inventory_ctrl_name(leaf)
                    table.sort(list, Another_inventory_relic_detail_slot(detail) and Another_inventory_relic_before or
                        Another_inventory_before)
                    local sub_collapsed = false
                    -- 小分類の無いタグ(入場券・コインなど)は、同じ名前の見出しを 2 段続けて出さない
                    if detail or leaf_tag ~= cat then
                        sub_collapsed = collapsed[leaf] == true
                        Another_inventory_header(view, "ainv_sh_" .. ctrl_name, y, 4 + g.AINV_INDENT,
                            width - g.AINV_INDENT, g.AINV_SUB_HEADER_H,
                            string.format("%s (%d)", Another_inventory_leaf_label(leaf, cat), #list), leaf,
                            sub_collapsed, 16)
                        y = y + g.AINV_SUB_HEADER_H
                    end
                    if not sub_collapsed then
                        local slotset = Another_inventory_make_slotset(view, "ainv_ss_" .. ctrl_name, 4 + g.AINV_INDENT, y,
                            slot_size, cols, spc, #list)
                        for i, entry in ipairs(list) do
                            Another_inventory_fill_slot(inventory, slotset:GetSlotByIndex(i - 1), entry.item, entry.cls)
                        end
                        slotsets = slotsets + 1
                        local rows = math.ceil(#list / cols)
                        y = y + rows * (slot_size + spc) - spc + g.AINV_GAP
                    end
                end
            end
            y = y + g.AINV_GAP
        end
    end
    if shown == 0 then
        local empty = view:CreateOrGetControl("richtext", "ainv_empty", 10, 10, width, 30)
        empty:SetText(g.lang == "Japanese" and "{@st42b}{s16}合う品物がありません{/}{/}" or
                          "{@st42b}{s16}No matching items{/}{/}")
    end
    Another_inventory_build_jump(view, jump_tags, header_y)
    view:SetScrollPos(scroll)
    view:InvalidateScrollBar()
    -- 判断材料: 一覧が空や欠けに見えるとき、分類で落ちたのか、検索で絞られたのかを分けるため。
    -- 品物が動くたびに走るので、件数が変わったときだけ出す
    local log_key = string.format("%d/%d/%s/%s/%s/%d/%d", total, shown, cap, filter, filter_detail, slotsets, relics)
    if g.another_inventory_last_log ~= log_key then
        g.another_inventory_last_log = log_key
        g.vlog("another_inventory: 一覧 全 %d 件 表示 %d 件 検索=%q フィルタ=%s/%s 枠の組 %d 高さ %d 遺物 %d(展示スロットで分けた)",
            total, shown, cap, filter, filter_detail, slotsets, y, relics)
    end
end

function Another_inventory_make_slotset(view, name, x, y, slot_size, cols, spc, count)
    local slotset = view:CreateOrGetControl("slotset", name, x, y, 0, 0)
    AUTO_CAST(slotset)
    slotset:RemoveAllChild()
    slotset:EnablePop(1)
    slotset:EnableDrag(1)
    slotset:EnableDrop(1)
    slotset:SetMaxSelectionCount(999)
    slotset:SetSlotSize(slot_size, slot_size)
    slotset:SetColRow(cols, math.max(1, math.ceil(count / cols)))
    slotset:SetSpc(spc, spc)
    slotset:SetSkinName("invenslot")
    slotset:EnableSelection(0)
    slotset:CreateSlots()
    for i = 0, slotset:GetSlotCount() - 1 do
        slotset:GetSlotByIndex(i):ShowWindow(i < count and 1 or 0)
    end
    return slotset
end

-- 枠の中身は素のインベントリと同じ関数で作る(素の _INV_FIXED_FILL_SLOT と同じ 2 本)。
-- 落とし先だけは自前の受け口へ差し替える(冒頭のコメント)
function Another_inventory_fill_slot(inventory, slot, inv_item, item_cls)
    if not slot then
        return
    end
    AUTO_CAST(slot)
    slot:SetSkinName("invenslot")
    UPDATE_INVENTORY_SLOT(slot, inv_item, item_cls)
    INV_ICON_SETINFO(inventory, slot, inv_item)
    slot:SetEventScript(ui.DROP, "Another_inventory_on_drop")
end

-- 一覧への落とし先。インベントリの中から来たもの(一覧の枠・素のバッグの枠)は何もしない。
-- ただし一覧の上の装備の枠から来たものは外す(素の INVENTORY_ON_DROP が、同じ窓の
-- 素のバッグの枠でない所から来たものを item.UnEquip する。素の装備欄から落としたときと同じ)。
-- それ以外(装備欄・チーム倉庫・倉庫など)も素の INVENTORY_ON_DROP へ渡す。そのとき落とし先は
-- 一覧の groupbox にする(素は「枠でない所に落とした」とみなし、倉庫からは今のバッグへ入れる)
function Another_inventory_on_drop(frame, ctrl, str, num)
    local lift = ui.GetLiftIcon()
    if not lift then
        return
    end
    local from = lift:GetTopParentFrame()
    if from and from:GetName() == "inventory" then
        if Another_inventory_from_equip(lift) then
            g.vlog("another_inventory: 装備の枠から一覧へ落としたので外す")
            INVENTORY_ON_DROP(frame, Another_inventory_view_visible() or ctrl, str, num)
            return
        end
        g.vlog("another_inventory: 一覧の中では並べ替えない(素のバッグ表示で動かしてください)")
        return
    end
    local view = Another_inventory_view_visible()
    INVENTORY_ON_DROP(frame, view or ctrl, str, num)
end

function Another_inventory_on_item_msg(frame, msg, str, num)
    Another_inventory_request_refresh(msg)
end

function Another_inventory_INV_FIXED_APPLY_FILTER()
    Another_inventory_request_refresh("filter")
end

function Another_inventory_INV_FIXED_NAMED_TAB_SELECT()
    if not Another_inventory_active() or g.settings.another_inventory.list_mode ~= 1 then
        return
    end
    Another_inventory_show(false)
end

function Another_inventory_INV_FIXED_ON_TAB_CHANGED(frame)
    if not Another_inventory_active() or g.settings.another_inventory.list_mode ~= 1 or
        not Another_inventory_view_visible() then
        return
    end
    local inventory = ui.GetFrame("inventory")
    local group = inventory and inventory:GetChild("inventoryGbox")
    if not group then
        return
    end
    local shown = {}
    local count = tonumber(INV_TAB_COUNT) or 10
    for t = 0, count do
        local key = t < count and tostring(t) or "over"
        local gbox = group:GetChild("invFixedGbox_" .. key)
        if gbox and gbox:IsVisible() == 1 then
            shown[#shown + 1] = key
        end
    end
    if #shown == 0 then
        return
    end
    Another_inventory_vanilla_bags(inventory, false, true)
    g.vlog("another_inventory: 一覧を出している間に素がバッグを選び直したので、出てきた枠を隠し直した (%s)",
        table.concat(shown, ","))
end

function Another_inventory_INVENTORY_OPEN()
    if not Another_inventory_active() then
        return
    end
    Another_inventory_update_button()
    if g.settings.another_inventory.list_mode == 1 then
        Another_inventory_show(true)
    end
end

-- 品物が続けて動くときに 1 回にまとめる
function Another_inventory_request_refresh(reason)
    if not Another_inventory_active() or g.settings.another_inventory.list_mode ~= 1 then
        return
    end
    local view = Another_inventory_view_visible()
    if not view then
        return
    end
    view:StopUpdateScript("Another_inventory_refresh")
    view:RunUpdateScript("Another_inventory_refresh", g.AINV_REFRESH_DELAY)
end

function Another_inventory_refresh(view)
    local visible = Another_inventory_view_visible()
    if visible then
        Another_inventory_build(visible, false)
        Another_inventory_equip_redraw(visible:GetTopParentFrame())
    end
    return 0
end
-- another_inventory ここまで
