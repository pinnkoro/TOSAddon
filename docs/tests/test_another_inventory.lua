-- another_inventory のカテゴリの組み替え（並び順・自作のカテゴリ・分類の割り当て）を luajit 上で検査する（ゲーム不要）。
--
-- 見るのは **どう組み替えても品物の行き先が必ず 1 つ残ること**。一覧は「並びに載っているカテゴリ」しか
-- 出さないので、行き先が並びに無いと、持っている品物が一覧から黙って消える。
-- あわせて、何も設定していない利用者の並びが素のままであることも見る。
--
-- 使い方（リポジトリルートから）:
--     luajit docs/tests/test_another_inventory.lua

local PARTS = {"nexus_addons_p/src/addons/another_inventory/another_inventory.lua",
               "nexus_addons_p/src/addons/another_inventory/another_inventory_category.lua"}

local g = {
    lang = "Japanese",
    settings = {another_inventory = {}},
    vlog = function(fmt, ...) string.format(fmt, ...) end,
    AWH_TAG_DETAILS = {
        Equip = {"Weapon", "Armor"},
        Look = {"Costume"},
        Craft = {"Recipe", "Material"},
        Archeology = {"Artifact", "Material"}
    }
}
_G.__g = g
local tags = {"Equip", "Look", "Entry", "Craft", "Archeology"}
_G.INV_GET_ITEM_TAGS = function() return tags end
_G.TryGetProp = function(obj, prop, default)
    if obj[prop] == nil then return default end
    return obj[prop]
end
for _, path in ipairs(PARTS) do
    local f = assert(io.open(path, "r"), "読めない（リポジトリルートから実行すること）: " .. path)
    local source = f:read("*a")
    f:close()
    assert(loadstring('local addon_name_lower, g = "_nexus_addons_p", _G.__g\n' .. source, "@" .. path))()
end

local failed = 0
local function check(label, got, want)
    if got == want then
        print(string.format("  ok  %s = %s", label, tostring(got)))
    else
        failed = failed + 1
        print(string.format("  NG  %s: expected %s, got %s", label, tostring(want), tostring(got)))
    end
end
local function reset() g.settings.another_inventory = {} end
local function order() return table.concat(Another_inventory_cat_order(), ",") end
local S = function() return g.settings.another_inventory end
local sword = {MarketCategory = "Weapon_Sword"}
local unknown = {MarketCategory = "Weapon_NewKind"}

print("既定のまま")
check("並び", order(), "Equip,Look,Entry,Craft,Archeology,Other")
check("分類", Another_inventory_leaf_of(sword, "Equip", "Weapon"), "Equip/Weapon")
check("行き先", Another_inventory_cat_of("Equip/Weapon"), "Equip")
check("小分類なしの行き先", Another_inventory_cat_of("Entry/None"), "Entry")

print("並べ替え")
check("端より上へは動かない", Another_inventory_cat_move("Equip", -1), false)
Another_inventory_cat_move("Craft", -1)
check("1 つ上へ", order(), "Equip,Look,Craft,Entry,Archeology,Other")
Another_inventory_cat_move("Equip", 999)
check("一番下へ", order(), "Look,Craft,Entry,Archeology,Other,Equip")
table.insert(tags, 3, "New")
check("素が足したタグは 1 つ前のタグの後ろ", order(), "Look,New,Craft,Entry,Archeology,Other,Equip")
table.remove(tags, 3)
S().cat_order = {"Look", "Gone", "Look"}
check("無いキー・重複は捨て、残りは全部出る", select(2, order():gsub("[^,]+", "")), 6)

print("自作のカテゴリへ割り当て")
reset()
local cat = Another_inventory_cat_create()
check("作ったものは先頭", order(), "c1,Equip,Look,Entry,Craft,Archeology,Other")
Another_inventory_cat_set("Craft/Material", cat)
Another_inventory_cat_set("Entry/None", cat)
check("割り当て A", Another_inventory_cat_of("Craft/Material"), "c1")
check("割り当て B", Another_inventory_cat_of("Entry/None"), "c1")
check("ほかの分類は動かない", Another_inventory_cat_of("Craft/Recipe"), "Craft")
check("外すと元へ", Another_inventory_cat_unset("Entry/None", cat), true)
check("外した後", Another_inventory_cat_of("Entry/None"), "Entry")
check("元へ戻したら記録を持たない", S().cat_assign["Entry/None"], nil)
check("素のカテゴリから自分の分類は外せない", Another_inventory_cat_unset("Entry/None", "Entry"), false)
Another_inventory_cat_tbl("collapsed")[cat] = true
Another_inventory_cat_remove(cat)
check("消すと元へ", Another_inventory_cat_of("Craft/Material"), "Craft")
check("消した後の並び", order(), "Equip,Look,Entry,Craft,Archeology,Other")
check("同じ番号を作り直しても空", (Another_inventory_cat_create() == cat) and next(S().cat_assign), nil)
check("畳んだ印も残らない", S().collapsed[cat], nil)

print("消えたカテゴリへの割り当て(設定の手直しなど)")
S().cat_assign["Craft/Material"] = "c99"
check("元へ落ちる", Another_inventory_cat_of("Craft/Material"), "Craft")

print("細目")
reset()
cat = Another_inventory_cat_create()
Another_inventory_cat_set_split("Equip/Weapon", true)
check("細目に入る", Another_inventory_leaf_of(sword, "Equip", "Weapon"), "Equip/Weapon/Sword")
check("表に無いものは元の分類", Another_inventory_leaf_of(unknown, "Equip", "Weapon"), "Equip/Weapon")
Another_inventory_cat_set("Equip/Weapon", cat)
check("細目は元の分類について行く", Another_inventory_cat_of("Equip/Weapon/Sword"), "c1")
Another_inventory_cat_unset("Equip/Weapon/Sword", cat)
check("細目だけ外す", Another_inventory_cat_of("Equip/Weapon/Sword"), "Equip")
check("元の分類は残る", Another_inventory_cat_of("Equip/Weapon"), "c1")
Another_inventory_cat_set_split("Equip/Weapon", false)
check("まとめると細目の割り当ても消える", S().cat_assign["Equip/Weapon/Sword"], nil)
check("まとめた後", Another_inventory_leaf_of(sword, "Equip", "Weapon"), "Equip/Weapon")

print("同じ MarketCategory を品物の名前で分ける")
Another_inventory_cat_set_split("Craft/Material", true)
local function mineral(name)
    return Another_inventory_leaf_of({MarketCategory = "Misc_Mineral", ClassName = name}, "Craft", "Material")
end
check("ニュークルパウダー", mineral("misc_ore22"), "Craft/Material/Powder")
check("シエラストーン", mineral("misc_ore23_stone"), "Craft/Material/Powder")
check("前方一致で拾わない(銅鉱石)", mineral("misc_ore01"), "Craft/Material/Mineral")
check("火の権能", mineral("lv2_misc_goddess_noble_1_NoTrade"), "Craft/Material/Noble")
check("トパーズ", mineral("misc_jore03"), "Craft/Material/Jewel")
check("一般の材料はそのまま", Another_inventory_leaf_of({MarketCategory = "Misc_Usual", ClassName = "misc_wakepowder"},
    "Craft", "Material"), "Craft/Material/Usual")
local function usual(name, tag, detail)
    return Another_inventory_leaf_of({MarketCategory = "Misc_Usual", ClassName = name}, tag, detail)
end
check("レイドポータルストーン", usual("Dungeon_Key01", "Craft", "Material"), "Craft/Material/Portal")
check("女神ごとの取引不可", usual("Dungeon_Key01_4_NoTrade", "Craft", "Material"), "Craft/Material/Portal")
check("聖物レイドの入場券は混ぜない", usual("Dungeon_Key04", "Craft", "Material"), "Craft/Material/Usual")
Another_inventory_cat_set_split("Consume/Other", true)
check("レジェンドレイドポータルストーン", usual("Dungeon_Key02_NoTrade", "Consume", "Other"), "Consume/Other/LegendPortal")
check("名前の合わない消費品は元の分類", usual("misc_wakepowder", "Consume", "Other"), "Consume/Other")
Another_inventory_cat_set_split("Craft/Material", false)
check("分けなければ 1 つのまま", mineral("misc_ore22"), "Craft/Material")
Another_inventory_cat_set_split("Entry/None", true)
check("細目の無い分類は割れない", S().cat_split["Entry/None"], nil)

print("名前を変えたとき")
reset()
cat = Another_inventory_cat_create()
Another_inventory_cat_set("Entry/None", cat)
Another_inventory_cat_set_split("Equip/Weapon", true)
Another_inventory_cat_set("Equip/Weapon/Sword", cat)
do
    local function ctrl(text)
        return {
            text = text,
            SetText = function(self, t) self.text = t end,
            GetText = function(self) return self.text end,
            GetUserValue = function() return cat end
        }
    end
    local ctrls = {
        cat_name_edit = ctrl("周回用"),
        ["cat_name_" .. cat] = ctrl("古い"),
        cat_at_Entry_None = ctrl("古い"),
        cat_at_Equip_Weapon_Sword = ctrl("古い"),
        cat_at_Craft_Recipe = ctrl("別のカテゴリ")
    }
    local frame = {GetChild = function(_, name) return ctrls[name] end}
    _G.AUTO_CAST = function() end
    _G.GET_CHILD_RECURSIVELY = function(_, name) return ctrls[name] end
    check("変わった", Another_inventory_cat_commit_name(frame), true)
    check("左の行", ctrls["cat_name_" .. cat].text, "{ol}{s15}周回用")
    check("右の行き先", ctrls.cat_at_Entry_None.text, "{ol}{s13}{#99DDFF}→ 周回用")
    check("細目の行き先", ctrls.cat_at_Equip_Weapon_Sword.text, "{ol}{s13}{#99DDFF}→ 周回用")
    check("ほかのカテゴリは触らない", ctrls.cat_at_Craft_Recipe.text, "別のカテゴリ")
    check("2 度目は変わらない", Another_inventory_cat_commit_name(frame), false)
end

print("細目の表")
for leaf, parts in pairs(g.AINV_LEAF_PARTS) do
    local ids, cats = {}, {}
    for _, part in ipairs(parts) do
        assert(part.id and part.ja and part.en and (part.cats or part.prefix), leaf .. " の細目に欠けがある")
        assert(not ids[part.id], leaf .. " の細目のキーが重複: " .. part.id)
        ids[part.id] = true
        for _, c in ipairs(part.cats or {}) do
            -- 名前で分ける細目(names)は同じ MarketCategory を持ってよい。残り全部を受ける細目の後ろには置けない
            assert(not cats[c], leaf .. " の細目に、上の細目が全部取ってしまい届かないものがある: " .. part.id)
            cats[c] = not part.names or nil
        end
    end
end
print("  ok  重複・欠けなし")

print("並びの中の順")
reset()
g.settings.another_inventory.cat_split = {["Equip/Weapon"] = true}
local leaves = {"Craft/Material", "Equip/Weapon", "Archeology/Artifact_S0", "Craft/Recipe", "Archeology/Artifact_S1",
                "Equip/Weapon/THSword", "Entry/None", "Equip/Weapon/Sword"}
table.sort(leaves, function(a, b) return Another_inventory_leaf_before(a, b, "Craft") end)
check("自分のタグが先・残りは最後", table.concat(leaves, " "),
    "Craft/Recipe Craft/Material Equip/Weapon/Sword Equip/Weapon/THSword Equip/Weapon Entry/None " ..
        "Archeology/Artifact_S1 Archeology/Artifact_S0")

print("名前")
check("飾りを落とす", Another_inventory_cat_clean_name("  {ol}{s20}周回用{/} } "), "周回用")
check("よその分類には元のタグを付ける", Another_inventory_leaf_label("Craft/Material", "c1"), "Craft・Material")
check("自分のカテゴリでは付けない", Another_inventory_leaf_label("Craft/Material", "Craft"), "Material")
check("細目", Another_inventory_leaf_label("Equip/Weapon/Sword", "c1"), "片手剣")

print("設定画面の一覧")
reset()
g.another_inventory_seen_leaves = {["Craft/Strange"] = true, ["Equip/Weapon/Sword"] = true}
local all = {}
for _, entry in ipairs(Another_inventory_cat_catalog()) do
    for _, leaf in ipairs(entry.leaves) do all[leaf] = (all[leaf] or 0) + 1 end
end
check("持ち物に出た未知の分類も出る", all["Craft/Strange"], 1)
check("細目は二重に出さない", all["Equip/Weapon/Sword"], nil)
check("騎乗ペット(小分類なしの外形)", all["Look/None"], 1)
check("遺物は展示スロットごと", all["Archeology/Artifact_S2"], 1)
check("その他", all["Other/None"], 1)

print(failed == 0 and "すべて成功" or string.format("失敗 %d 件", failed))
os.exit(failed == 0 and 0 or 1)
