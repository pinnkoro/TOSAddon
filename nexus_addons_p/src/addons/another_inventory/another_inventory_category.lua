-- another_inventory_category ここから
--
-- Another Inventory の一覧の「カテゴリ」を利用者が組み替える(並び順・自作のカテゴリ・分類の割り当て)。
--
-- 用語:
--   * 分類(leaf) … 品物が必ず 1 つに決まる単位。キーは "タグ/小分類"(小分類が無ければ "タグ/None")。
--     畳んだ見出し(collapsed)の小見出しのキーと同じ形。
--   * 細目 … 大きい分類を市場の分類(MarketCategory)でさらに割ったもの。キーは "タグ/小分類/細目"。
--     割るかどうかは分類ごとに利用者が選ぶ(cat_split)。**表に無い品物は元の分類に残る**(消えない)。
--   * カテゴリ … 一覧の大見出し。素のタグ(Equip など)と、利用者が作ったもの(c1, c2 …)。
--
-- 設定(settings.another_inventory)。**既定から変えたものだけを持つ**ので、触らなければ今までどおり:
--   cat_order  … カテゴリのキーの並び(空 = 素の並び)
--   cat_custom … 自作のカテゴリ {キー = {name = 名前, icon = 絵のタグ}}
--   cat_assign … 分類・細目のキー → カテゴリのキー
--   cat_split  … 細目に割る分類のキー → true
--
-- 素のフィルタとの照合は素の(タグ, 小分類)のまま行う(Another_inventory_match)。ここは見せ方だけ。

g.AINV_CAT_FRAME = "another_inventory_category"
g.AINV_CAT_LEFT_W = 300
g.AINV_CAT_RIGHT_W = 470
g.AINV_CAT_H = 700
g.AINV_CAT_ROW_H = 36
g.AINV_CAT_LEAF_H = 28
-- 自作のカテゴリに選べる絵(g.INV_TAG_ICONS のキー)
g.AINV_CAT_ICONS = {"All", "Equip", "Gem", "Card", "Look", "Growth", "Entry", "Consume", "Craft", "Coin", "Life",
                    "Archeology", "Quest", "Favorite"}

-- 細目の表。並びがそのまま一覧の並びになる。cats は MarketCategory の完全一致、prefix は前方一致。
-- names は cats に合ったものをさらに ClassName のパターン(どれか 1 つ)で絞る。上から順に見て、最初に合ったところへ入る。
-- 2026-12-27 の全アイテムを素の INV_GET_ITEM_TAG に通し、実際に出た MarketCategory から作った
g.AINV_LEAF_PARTS = {
    ["Equip/Weapon"] = {
        {id = "Sword", cats = {"Weapon_Sword"}, ja = "片手剣", en = "Sword"},
        {id = "THSword", cats = {"Weapon_THSword"}, ja = "両手剣", en = "Two-handed Sword"},
        {id = "Rapier", cats = {"Weapon_Rapier"}, ja = "レイピア", en = "Rapier"},
        {id = "Dagger", cats = {"Weapon_Dagger"}, ja = "ダガー", en = "Dagger"},
        {id = "Spear", cats = {"Weapon_Spear"}, ja = "片手槍", en = "Spear"},
        {id = "THSpear", cats = {"Weapon_THSpear"}, ja = "両手槍", en = "Two-handed Spear"},
        {id = "Mace", cats = {"Weapon_Mace"}, ja = "片手鈍器", en = "Mace"},
        {id = "THMace", cats = {"Weapon_THMace"}, ja = "両手鈍器", en = "Two-handed Mace"},
        -- 素の名前は Staff = ロッド、THStaff = スタッフ、Bow = クロスボウ、THBow = 弓
        {id = "Rod", cats = {"Weapon_Staff"}, ja = "ロッド", en = "Rod"},
        {id = "Staff", cats = {"Weapon_THStaff"}, ja = "スタッフ", en = "Staff"},
        {id = "Bow", cats = {"Weapon_THBow"}, ja = "弓", en = "Bow"},
        {id = "Crossbow", cats = {"Weapon_Bow"}, ja = "クロスボウ", en = "Crossbow"},
        {id = "Pistol", cats = {"Weapon_Pistol"}, ja = "ピストル", en = "Pistol"},
        {id = "Musket", cats = {"Weapon_Musket"}, ja = "マスケット", en = "Musket"},
        {id = "Cannon", cats = {"Weapon_Cannon"}, ja = "キャノン", en = "Cannon"},
        {id = "Trinket", cats = {"Weapon_Trinket"}, ja = "トリンケット", en = "Trinket"},
        {id = "Arcane", cats = {"Weapon_Arcane"}, ja = "バイボラ秘伝など", en = "Arcane (Vaivora)"}
    },
    ["Equip/Armor"] = {
        {id = "Shirt", cats = {"Armor_Shirt"}, ja = "上着", en = "Top"},
        {id = "Pants", cats = {"Armor_Pants"}, ja = "下衣", en = "Bottom"},
        {id = "Gloves", cats = {"Armor_Gloves"}, ja = "手袋", en = "Gloves"},
        {id = "Boots", cats = {"Armor_Boots"}, ja = "靴", en = "Boots"},
        {id = "Shield", cats = {"Armor_Shield"}, ja = "盾", en = "Shield"},
        {id = "Shoulder", cats = {"Armor_Shoulder"}, ja = "肩", en = "Shoulder"},
        {id = "Belt", cats = {"Armor_Belt"}, ja = "ベルト", en = "Belt"}
    },
    ["Equip/Accessory"] = {
        {id = "Neck", cats = {"Accessory_Neck"}, ja = "ネックレス", en = "Necklace"},
        {id = "Band", cats = {"Accessory_Band"}, ja = "ブレスレット", en = "Bracelet"},
        {id = "Earring", cats = {"Accessory_Earring"}, ja = "イヤリング", en = "Earring"}
    },
    ["Equip/Special"] = {
        {id = "Seal", cats = {"Accessory_Seal"}, ja = "紋章", en = "Seal"},
        {id = "Ark", cats = {"Accessory_Ark"}, ja = "アーク", en = "Ark"},
        {id = "Core", cats = {"Accessory_Core"}, ja = "コア", en = "Core"},
        {id = "Relic", cats = {"Relic"}, ja = "聖物", en = "Relic"}
    },
    ["Gem/Relic"] = {
        {id = "Cyan", cats = {"Gem_Relic_Cyan"}, ja = "シアンジェム", en = "Cyan Gem"},
        {id = "Magenta", cats = {"Gem_Relic_Magenta"}, ja = "マゼンタジェム", en = "Magenta Gem"},
        {id = "Black", cats = {"Gem_Relic_Black"}, ja = "ブラックジェム", en = "Black Gem"}
    },
    ["Card/Standard"] = {
        {id = "Red", cats = {"Card_CardRed"}, ja = "赤カード", en = "Red Card"},
        {id = "Blue", cats = {"Card_CardBlue"}, ja = "青カード", en = "Blue Card"},
        {id = "Purple", cats = {"Card_CardPurple"}, ja = "紫カード", en = "Purple Card"},
        {id = "Green", cats = {"Card_CardGreen"}, ja = "緑カード", en = "Green Card"},
        {id = "Book", cats = {"Card_Summon"}, ja = "カードブック", en = "Card Book"}
    },
    ["Look/Costume"] = {
        {id = "Costume", cats = {"Premium_Costume", "Look_Costume"}, ja = "コスチューム", en = "Costume"},
        {id = "SPCostume", cats = {"Look_SPCostume"}, ja = "特殊コスチューム", en = "Special Costume"},
        {id = "Wing", cats = {"Premium_Wing"}, ja = "翼", en = "Wing"},
        {id = "Effect", cats = {"Premium_EffectCostume"}, ja = "エフェクト", en = "Effect Costume"},
        {id = "Doll", cats = {"Premium_Doll"}, ja = "人形", en = "Doll"},
        {id = "Armband", cats = {"Look_Armband"}, ja = "腕章", en = "Armband"},
        {id = "Weapon", prefix = "ChangeEquip_", ja = "武器の外形変更", en = "Weapon Skin"},
        {id = "Skin", cats = {"Look_Skin"}, ja = "肌", en = "Skin Tone"}
    },
    ["Look/Head"] = {
        {id = "Acc", prefix = "HairAcc_", ja = "ヘアコスチューム", en = "Hair Accessory"},
        {id = "Wig", cats = {"Look_Wig", "Premium_Helmet", "Look_Helmet"}, ja = "ヘア・ヘルメット", en = "Hair / Helmet"},
        {id = "Lens", cats = {"Look_Lens"}, ja = "レンズ", en = "Lens"},
        {id = "Cut", cats = {"Look_Designcut"}, ja = "デザインカット", en = "Design Cut"}
    },
    ["Growth/Icor"] = {
        {id = "Weapon", cats = {"OPTMisc_GoddessIcorWeapon", "OPTMisc_IcorWeapon"}, ja = "武器イコル", en = "Weapon Icor"},
        {id = "Armor", cats = {"OPTMisc_GoddessIcorArmor", "OPTMisc_IcorArmor"}, ja = "防具イコル", en = "Armor Icor"}
    },
    ["Consume/Box"] = {
        {id = "Mystic", prefix = "HiddenAbility_", ja = "未分類神秘の書", en = "Unidentified Mystic Tome"}
    },
    ["Consume/Other"] = {
        {id = "Assister", prefix = "Ancient_", ja = "アシスター", en = "Assister"},
        {id = "Orb", cats = {"Consume_Jungtan"}, ja = "魔力の宝珠", en = "Magic Orb"},
        {id = "Jewel", cats = {"OPTMisc_Jewel"}, ja = "エンチャントジュエル", en = "Enchant Jewel"},
        {id = "Toy", cats = {"Consume_Toy", "Consume_PopUp", "Consume_Orgel"}, ja = "おもちゃ・オルゴール", en = "Toy / Music Box"},
        {id = "Anvil", cats = {"Consume_ConsumeSp"}, names = {"^Moru_"}, ja = "金床", en = "Anvil"},
        {id = "Glass", cats = {"Consume_ConsumeSp"}, names = {"_Glass", "^Free_Item_RandomOption$"}, ja = "ルーペ",
            en = "Magnifier"},
        -- 普通のレイドポータルストーンは素の分類が Craft/Material なので、そちらの Portal に入る
        {id = "LegendPortal", cats = {"Misc_Usual"}, names = {"^Dungeon_Key02"}, ja = "レジェンドレイドポータルストーン",
            en = "Legend Raid Portal Stone"}
    },
    ["Craft/Material"] = {
        {id = "Mystic", prefix = "HiddenAbility_", ja = "神秘の書", en = "Mystic Tome"},
        {id = "Arcane", cats = {"Weapon_Arcane"}, ja = "バイボラ秘伝", en = "Vaivora Arcane"},
        -- Misc_Mineral は素では 1 つの分類だが、強化で使う粉と昔の鉱石が混ざるので品物の名前で分ける。
        -- 上から順に見るので、残り全部の Mineral は最後に置く
        {id = "Powder", cats = {"Misc_Mineral"},
            names = {"^misc_ore22$", "^misc_ore23$", "^misc_ore23_stone$", "^misc_ore28$", "^misc_ore29$", "^misc_ore30$"},
            ja = "パウダー・シエラストーン", en = "Powder / Sierra Stone"},
        {id = "Noble", cats = {"Misc_Mineral"}, names = {"_misc_goddess_noble_", "^EP12_enrich_"},
            ja = "錬成剤・権能・印・象徴", en = "Goddess / Vaivora Material"},
        {id = "Jewel", cats = {"Misc_Mineral"}, names = {"^misc_jore"}, ja = "宝石", en = "Jewel"},
        {id = "Mineral", cats = {"Misc_Mineral"}, ja = "鉱石・その他", en = "Ore / Other"},
        {id = "Skill", cats = {"Misc_MiscSkill"}, ja = "スキルの材料", en = "Skill Material"},
        -- Dungeon_Key04 は聖物レイドの入場券なので、Dungeon_Key だけでは絞らない
        {id = "Portal", cats = {"Misc_Usual"}, names = {"^Dungeon_Key01"}, ja = "レイドポータルストーン",
            en = "Raid Portal Stone"},
        {id = "Usual", cats = {"Misc_Usual"}, ja = "一般の材料", en = "General Material"}
    },
    ["Life/Pharmacy"] = {
        {id = "Recipe", cats = {"Pharmacy_PharmacyRecipe"}, ja = "調剤法", en = "Pharmacy Recipe"},
        {id = "Material", cats = {"Pharmacy_Material"}, ja = "調剤の材料", en = "Pharmacy Material"},
        {id = "Additive", cats = {"Pharmacy_Additive"}, ja = "調剤の添加物", en = "Pharmacy Additive"}
    },
    ["Life/Housing"] = {
        {id = "Personal", prefix = "PHousing_", ja = "個人ハウジング", en = "Personal Housing"},
        {id = "Guild", prefix = "Housing_", ja = "ギルドハウジング", en = "Guild Housing"}
    }
}

function Another_inventory_cat_t(ja, en)
    return g.lang == "Japanese" and ja or en
end

-- ===== 割り当ての計算(画面に触らない。docs/tests/test_another_inventory.lua が見る) =====

-- 設定の入れ物。手で書き換えられて表でなくなっていたら空に戻す
function Another_inventory_cat_tbl(name)
    local settings = g.settings.another_inventory
    if type(settings[name]) ~= "table" then
        settings[name] = {}
    end
    return settings[name]
end

function Another_inventory_leaf_key(tag, detail)
    return tag .. "/" .. tostring(detail or "None")
end

-- "タグ/小分類/細目" → タグ, 小分類(無ければ nil), 細目(無ければ nil)
function Another_inventory_leaf_split(leaf)
    local tag, detail, part = string.match(leaf, "^([^/]+)/([^/]+)/?(.*)$")
    if detail == "None" then
        detail = nil
    end
    return tag, detail, part ~= "" and part or nil
end

-- 細目なら元の分類のキー。細目でなければ nil
function Another_inventory_leaf_parent(leaf)
    local tag, detail, part = Another_inventory_leaf_split(leaf)
    return part and Another_inventory_leaf_key(tag, detail) or nil
end

-- 品物の分類のキー。割る設定の分類だけ、市場の分類で細目まで決める
function Another_inventory_leaf_of(item_cls, tag, detail)
    local leaf = Another_inventory_leaf_key(tag, detail)
    local parts = g.AINV_LEAF_PARTS[leaf]
    if not parts or Another_inventory_cat_tbl("cat_split")[leaf] ~= true then
        return leaf
    end
    local category = TryGetProp(item_cls, "MarketCategory", "None")
    if type(category) ~= "string" then
        return leaf
    end
    for _, part in ipairs(parts) do
        if part.prefix and string.sub(category, 1, #part.prefix) == part.prefix then
            return leaf .. "/" .. part.id
        end
        for _, known in ipairs(part.cats or {}) do
            if known == category and Another_inventory_part_name_match(part, item_cls) then
                return leaf .. "/" .. part.id
            end
        end
    end
    return leaf
end

-- 細目の names(ClassName のパターン)に合うか。names の無い細目は MarketCategory だけで決まる
function Another_inventory_part_name_match(part, item_cls)
    if not part.names then
        return true
    end
    local class_name = tostring(TryGetProp(item_cls, "ClassName", "None"))
    for _, pattern in ipairs(part.names) do
        if string.find(class_name, pattern) then
            return true
        end
    end
    return false
end

-- カテゴリの並び(キーの配列)。保存した並び → 保存に無いものを足す。
-- 素が後から足したタグは、素の並びで 1 つ前のタグの後ろへ入れる(末尾に回すと見つけにくい)
function Another_inventory_cat_order()
    local defaults = Another_inventory_tag_order()
    local valid, placed, order = {}, {}, {}
    for _, tag in ipairs(defaults) do
        valid[tag] = true
    end
    for cat, def in pairs(Another_inventory_cat_tbl("cat_custom")) do
        if type(def) == "table" then
            valid[cat] = true
        end
    end
    for _, cat in ipairs(Another_inventory_cat_tbl("cat_order")) do
        if valid[cat] and not placed[cat] then
            placed[cat] = true
            order[#order + 1] = cat
        end
    end
    for i, tag in ipairs(defaults) do
        if not placed[tag] then
            local at = 1
            for j, cat in ipairs(order) do
                if cat == defaults[i - 1] then
                    at = j + 1
                end
            end
            table.insert(order, at, tag)
            placed[tag] = true
        end
    end
    local rest = {}
    for cat, _ in pairs(valid) do
        if not placed[cat] then
            rest[#rest + 1] = cat
        end
    end
    table.sort(rest)
    for _, cat in ipairs(rest) do
        order[#order + 1] = cat
    end
    return order
end

function Another_inventory_cat_exists(cat)
    if type(cat) ~= "string" then
        return false
    end
    if type(Another_inventory_cat_tbl("cat_custom")[cat]) == "table" then
        return true
    end
    for _, tag in ipairs(Another_inventory_tag_order()) do
        if tag == cat then
            return true
        end
    end
    return false
end

-- 自分に割り当てが無いときの行き先。細目は元の分類の行き先、分類は素のタグ
function Another_inventory_cat_fallback(leaf)
    local parent = Another_inventory_leaf_parent(leaf)
    if parent then
        return Another_inventory_cat_of(parent)
    end
    local tag = Another_inventory_leaf_split(leaf)
    return tag
end

-- 分類 → カテゴリのキー。消えたカテゴリへの割り当ては無かったものとして扱う(品物を見失わない)
function Another_inventory_cat_of(leaf)
    local assigned = Another_inventory_cat_tbl("cat_assign")[leaf]
    if Another_inventory_cat_exists(assigned) then
        return assigned
    end
    return Another_inventory_cat_fallback(leaf)
end

-- 割り当てる。割り当てなくても同じ所へ行くなら記録を持たない
function Another_inventory_cat_set(leaf, cat)
    local assign = Another_inventory_cat_tbl("cat_assign")
    assign[leaf] = nil
    if Another_inventory_cat_of(leaf) ~= cat then
        assign[leaf] = cat
    end
end

-- カテゴリから外す。元の行き先が同じカテゴリなら素のタグへ戻す。外せなければ false
-- (素のカテゴリから自分の分類は外せない。行き先が無くなるため)
function Another_inventory_cat_unset(leaf, cat)
    local to = Another_inventory_cat_fallback(leaf)
    if to == cat then
        to = Another_inventory_leaf_split(leaf)
    end
    if to == cat then
        return false
    end
    Another_inventory_cat_set(leaf, to)
    return true
end

-- 並びを動かす。delta = -1 / 1 で 1 つ、-999 / 999 で端まで
function Another_inventory_cat_move(cat, delta)
    local order = Another_inventory_cat_order()
    for i, known in ipairs(order) do
        if known == cat then
            local to = math.max(1, math.min(#order, i + delta))
            if to == i then
                return false
            end
            table.remove(order, i)
            table.insert(order, to, cat)
            g.settings.another_inventory.cat_order = order
            return true
        end
    end
    return false
end

-- 作る。キーは使っていない一番小さい番号。並びの先頭に置く(作った直後に見えるように)
function Another_inventory_cat_create()
    local custom = Another_inventory_cat_tbl("cat_custom")
    local n = 1
    while custom["c" .. n] ~= nil do
        n = n + 1
    end
    local cat = "c" .. n
    local order = Another_inventory_cat_order()
    custom[cat] = {
        name = Another_inventory_cat_t("新しいカテゴリ", "New category ") .. n,
        icon = "All"
    }
    table.insert(order, 1, cat)
    g.settings.another_inventory.cat_order = order
    return cat
end

-- 消す。入れていた分類は元のカテゴリへ戻る。
-- 番号は使い回すので、割り当て・並び・畳んだ印も残さない
function Another_inventory_cat_remove(cat)
    local custom = Another_inventory_cat_tbl("cat_custom")
    if type(custom[cat]) ~= "table" then
        return false
    end
    local assign = Another_inventory_cat_tbl("cat_assign")
    for leaf, to in pairs(assign) do
        if to == cat then
            assign[leaf] = nil
        end
    end
    custom[cat] = nil
    Another_inventory_cat_tbl("collapsed")[cat] = nil
    g.settings.another_inventory.cat_order = Another_inventory_cat_order()
    return true
end

-- 分類を細目に割る / まとめる。まとめるときは細目の割り当ても消す
function Another_inventory_cat_set_split(leaf, on)
    if not g.AINV_LEAF_PARTS[leaf] then
        return
    end
    Another_inventory_cat_tbl("cat_split")[leaf] = on and true or nil
    if not on then
        local assign = Another_inventory_cat_tbl("cat_assign")
        for _, part in ipairs(g.AINV_LEAF_PARTS[leaf]) do
            assign[leaf .. "/" .. part.id] = nil
        end
    end
end

-- 名前の後始末。{ } は文字の飾りとして解釈されるので落とす
function Another_inventory_cat_clean_name(text)
    local name = string.gsub(tostring(text or ""), "{[^{}]*}", "")
    name = string.gsub(name, "[{}%c]", "")
    name = string.gsub(name, "^%s+", "")
    name = string.gsub(name, "%s+$", "")
    return name
end

-- 同じカテゴリの中での分類の並びの鍵。自分のタグの分類が先、ほかは素のタグの順 → 小分類 → 細目
function Another_inventory_leaf_sort_key(leaf, cat)
    local tag, detail, part = Another_inventory_leaf_split(leaf)
    local t = 0
    if tag ~= cat then
        t = 999
        for i, known in ipairs(Another_inventory_tag_order()) do
            if known == tag then
                t = i
            end
        end
    end
    local d = detail and Another_inventory_detail_order(tag, detail) or 0
    local p = 0
    if part then
        for i, def in ipairs(g.AINV_LEAF_PARTS[Another_inventory_leaf_key(tag, detail)] or {}) do
            if def.id == part then
                p = i
            end
        end
    elseif Another_inventory_cat_tbl("cat_split")[leaf] then
        p = 999 -- 細目に入らなかった残りは最後
    end
    return t, d, p
end

function Another_inventory_leaf_before(a, b, cat)
    local at, ad, ap = Another_inventory_leaf_sort_key(a, cat)
    local bt, bd, bp = Another_inventory_leaf_sort_key(b, cat)
    if at ~= bt then
        return at < bt
    elseif ad ~= bd then
        return ad < bd
    elseif ap ~= bp then
        return ap < bp
    end
    return a < b
end

-- ===== 名前 =====

function Another_inventory_cat_label(cat)
    local def = Another_inventory_cat_tbl("cat_custom")[cat]
    if type(def) == "table" then
        return tostring(def.name)
    end
    return Another_inventory_label(cat)
end

function Another_inventory_cat_icon(cat)
    local def = Another_inventory_cat_tbl("cat_custom")[cat]
    return type(def) == "table" and tostring(def.icon) or cat
end

-- 分類の名前。cat(出す先のカテゴリ)が元のタグと違うときは「製造・材料」のように元のタグを付ける
-- (「材料」「その他」は複数のタグにあり、混ぜると区別が付かない)。細目は名前だけで分かるので付けない
function Another_inventory_leaf_label(leaf, cat)
    local tag, detail, part = Another_inventory_leaf_split(leaf)
    if part then
        for _, def in ipairs(g.AINV_LEAF_PARTS[Another_inventory_leaf_key(tag, detail)] or {}) do
            if def.id == part then
                return Another_inventory_cat_t(def.ja, def.en)
            end
        end
        return part
    end
    if not detail then
        return Another_inventory_label(tag)
    end
    local label = Another_inventory_detail_label(detail)
    if Another_inventory_cat_tbl("cat_split")[leaf] then
        label = label .. Another_inventory_cat_t("（分けた残り）", " (rest)")
    end
    if tag ~= cat then
        label = Another_inventory_label(tag) .. Another_inventory_cat_t("・", " / ") .. label
    end
    return label
end

-- 設定画面に並べる分類(タグごと)。表に無くても、持ち物に出てきた分類は足す
function Another_inventory_cat_catalog()
    local result = {}
    for _, tag in ipairs(Another_inventory_tag_order()) do
        local leaves, known = {}, {}
        local function add(leaf)
            if not known[leaf] then
                known[leaf] = true
                leaves[#leaves + 1] = leaf
            end
        end
        local details = (g.AWH_TAG_DETAILS or {})[tag]
        for _, detail in ipairs(details or {}) do
            if tag == "Archeology" and detail == g.AINV_RELIC_DETAIL then
                for _, slot in ipairs({1, 2, 3, 0}) do
                    add(Another_inventory_leaf_key(tag, g.AINV_RELIC_PREFIX .. slot))
                end
            else
                add(Another_inventory_leaf_key(tag, detail))
            end
        end
        -- 小分類の無いタグ(入場券・コインなど)と、外形のうち小分類の無いもの(騎乗ペット)
        if not details or tag == "Look" then
            add(Another_inventory_leaf_key(tag, nil))
        end
        for leaf, _ in pairs(g.another_inventory_seen_leaves or {}) do
            if Another_inventory_leaf_split(leaf) == tag and not Another_inventory_leaf_parent(leaf) then
                add(leaf)
            end
        end
        table.sort(leaves, function(a, b)
            return Another_inventory_leaf_before(a, b, tag)
        end)
        result[#result + 1] = {
            tag = tag,
            leaves = leaves
        }
    end
    return result
end

-- ===== 設定画面 =====

function Another_inventory_cat_frame()
    local frame = ui.GetFrame(addon_name_lower .. g.AINV_CAT_FRAME)
    if frame and frame:IsVisible() == 1 then
        AUTO_CAST(frame)
        return frame
    end
    return nil
end

function Another_inventory_cat_open()
    local name = addon_name_lower .. g.AINV_CAT_FRAME
    -- 開いたままもう一度開かれたら組み直しになるので、打ちかけの名前を先に取り込む
    local opened = Another_inventory_cat_frame()
    if opened and Another_inventory_cat_commit_name(opened) then
        Another_inventory_cat_changed("名前(開き直し)")
    end
    local w, h =g.AINV_CAT_LEFT_W + g.AINV_CAT_RIGHT_W + 30, g.AINV_CAT_H
    local frame = ui.CreateNewFrame("notice_on_pc", name, 0, 0, 10, 10)
    AUTO_CAST(frame)
    g.block_click_through(frame)
    frame:SetSkinName("test_frame_low")
    -- インベントリ(95)より手前。確認の窓を覆わないよう 999 にはしない
    frame:SetLayerLevel(97)
    frame:Resize(w, h)
    -- 一覧の変化を見ながら触れるよう、インベントリが開いていればその左に置く
    local x, y = g.settings_frame_pos(w, h)
    local inventory = ui.GetFrame("inventory")
    if inventory and inventory:IsVisible() == 1 then
        x = math.max(0, math.min(x, g.inventory_left() - w - 10))
    end
    frame:SetPos(x, y)
    if not Another_inventory_cat_exists(g.another_inventory_cat_selected) then
        g.another_inventory_cat_selected = Another_inventory_cat_order()[1]
    end
    Another_inventory_cat_build(frame)
    frame:ShowWindow(1)
    g.esc_register(name, "Another_inventory_cat_close")
    g.vlog("another_inventory: カテゴリの設定を開いた(%dx%d / 位置 %d,%d)", w, h, x, y)
end

-- インベントリの幅が変わったとき(g.INV_WIDTH_FOLLOWERS)。被るぶんだけ左へ寄せる
function Another_inventory_cat_on_width()
    local frame = Another_inventory_cat_frame()
    local inventory = ui.GetFrame("inventory")
    if frame and frame:IsVisible() == 1 and inventory and inventory:IsVisible() == 1 then
        local x = math.min(frame:GetX(), g.inventory_left() - frame:GetWidth() - 10)
        frame:SetPos(math.max(0, x), frame:GetY())
    end
end

-- × と ESC。打ちかけの名前も保存する
function Another_inventory_cat_close()
    local frame = Another_inventory_cat_frame()
    if frame and Another_inventory_cat_commit_name(frame) then
        Another_inventory_cat_changed("名前(閉じるとき)")
    end
    ui.DestroyFrame(addon_name_lower .. g.AINV_CAT_FRAME)
end

function Another_inventory_cat_text(parent, name, x, y, text)
    local ctrl = parent:CreateOrGetControl("richtext", name, x, y, 10, 20)
    AUTO_CAST(ctrl)
    ctrl:SetText(text)
    ctrl:EnableHitTest(0)
    return ctrl
end

function Another_inventory_cat_button(parent, name, x, y, w, h, text, skin, script, arg_str, arg_num)
    local ctrl = parent:CreateOrGetControl("button", name, x, y, w, h)
    AUTO_CAST(ctrl)
    ctrl:SetSkinName(skin)
    ctrl:SetTextAlign("center", "center")
    ctrl:SetText(text)
    ctrl:SetEventScript(ui.LBUTTONUP, script)
    if arg_str then
        ctrl:SetEventScriptArgString(ui.LBUTTONUP, arg_str)
    end
    if arg_num then
        ctrl:SetEventScriptArgNumber(ui.LBUTTONUP, arg_num)
    end
    return ctrl
end

function Another_inventory_cat_build(frame)
    -- 中身を捨てる前にスクロール位置を控える(捨てた後の枠は 0 を返す)
    local left_scroll, right_scroll = 0, 0
    local old_left, old_right = frame:GetChild("cat_left"), frame:GetChild("cat_right")
    if old_left and old_right then
        AUTO_CAST(old_left)
        AUTO_CAST(old_right)
        left_scroll, right_scroll = g.scroll_cur_pos(old_left), g.scroll_cur_pos(old_right)
    end
    frame:RemoveAllChild()
    local selected = g.another_inventory_cat_selected
    Another_inventory_cat_text(frame, "title", 20, 12, "{ol}{s18}Another Inventory - " ..
        Another_inventory_cat_t("カテゴリの設定", "Categories"))
    local close = frame:CreateOrGetControl("button", "close", 0, 0, 25, 25)
    AUTO_CAST(close)
    close:SetImage("testclose_button")
    close:SetGravity(ui.RIGHT, ui.TOP)
    close:SetEventScript(ui.LBUTTONUP, "Another_inventory_cat_close")
    Another_inventory_cat_button(frame, "cat_new", 10, 44, 175, 32,
        Another_inventory_cat_t("{ol}{s15}＋ カテゴリを作る", "{ol}{s15}+ New category"), "test_pvp_btn",
        "Another_inventory_cat_new_click")
    Another_inventory_cat_button(frame, "cat_reset", 190, 44, 120, 32,
        Another_inventory_cat_t("{ol}{s15}初期状態に戻す", "{ol}{s15}Reset all"), "test_gray_button",
        "Another_inventory_cat_reset_click")
    local cats = Another_inventory_cat_build_list(frame, selected, left_scroll)
    Another_inventory_cat_build_head(frame, selected)
    local leaves = Another_inventory_cat_build_leaves(frame, selected, right_scroll)
    g.vlog("another_inventory: カテゴリの設定を組み立てた(選択 %s カテゴリ %d 分類 %d)", tostring(selected), cats,
        leaves)
end

-- 左: カテゴリの並び
function Another_inventory_cat_build_list(frame, selected, scroll)
    local w = g.AINV_CAT_LEFT_W
    local left = frame:CreateOrGetControl("groupbox", "cat_left", 10, 84, w, g.AINV_CAT_H - 94)
    AUTO_CAST(left)
    left:SetSkinName("bg")
    left:EnableScrollBar(1)
    local order = Another_inventory_cat_order()
    for i, cat in ipairs(order) do
        local y = 6 + (i - 1) * g.AINV_CAT_ROW_H
        Another_inventory_cat_arrow(left, "cat_up_" .. cat, 4, y + 3, "▲", i > 1, cat, -1,
            Another_inventory_cat_t("{ol}上へ{nl}右クリック: 一番上へ", "{ol}Move up{nl}Right-click: to the top"))
        Another_inventory_cat_arrow(left, "cat_down_" .. cat, 30, y + 3, "▼", i < #order, cat, 1,
            Another_inventory_cat_t("{ol}下へ{nl}右クリック: 一番下へ", "{ol}Move down{nl}Right-click: to the bottom"))
        local pic = g.inv_tag_icon_tab(left, "cat_icon_" .. cat, 60, y, Another_inventory_cat_icon(cat), false)
        pic:Resize(22, 32)
        pic:EnableHitTest(0)
        local btn = Another_inventory_cat_button(left, "cat_name_" .. cat, 86, y, w - 112, 32,
            Another_inventory_cat_row_text(cat), cat == selected and "test_pvp_btn" or "test_gray_button",
            "Another_inventory_cat_select_click", cat)
        btn:SetTextTooltip(Another_inventory_cat_t("{ol}クリックで選ぶ(中身は右で決めます)",
            "{ol}Click to select, then choose its contents on the right"))
    end
    left:SetScrollPos(scroll)
    return #order
end

function Another_inventory_cat_arrow(parent, name, x, y, mark, enabled, cat, delta, tooltip)
    local btn = Another_inventory_cat_button(parent, name, x, y, 24, 26,
        (enabled and "{ol}{s18}{#FFFFFF}" or "{ol}{s18}{#555555}") .. mark, "None", "Another_inventory_cat_move_click", cat,
        delta)
    btn:SetEventScript(ui.RBUTTONUP, "Another_inventory_cat_move_click")
    btn:SetEventScriptArgString(ui.RBUTTONUP, cat)
    btn:SetEventScriptArgNumber(ui.RBUTTONUP, delta * 999)
    btn:SetTextTooltip(tooltip)
end

-- 右の上: 選んだカテゴリ。自作のものだけ、絵・名前の変更と削除ができる
function Another_inventory_cat_build_head(frame, selected)
    local x = g.AINV_CAT_LEFT_W + 20
    local custom = Another_inventory_cat_tbl("cat_custom")[selected]
    if type(custom) ~= "table" then
        Another_inventory_cat_text(frame, "cat_sel_title", x, 50, string.format(
            Another_inventory_cat_t("{ol}{s16}「%s」に入れる分類", "{ol}{s16}Contents of \"%s\""),
            Another_inventory_cat_label(selected)))
        return
    end
    local icon = g.inv_tag_icon_tab(frame, "cat_sel_icon", x, 38, Another_inventory_cat_icon(selected), false,
        Another_inventory_cat_t("クリック: 次の絵 / 右クリック: 前の絵", "Click: next icon / Right-click: previous icon"))
    icon:Resize(28, 42)
    icon:SetEventScript(ui.LBUTTONUP, "Another_inventory_cat_icon_click")
    icon:SetEventScriptArgNumber(ui.LBUTTONUP, 1)
    icon:SetEventScript(ui.RBUTTONUP, "Another_inventory_cat_icon_click")
    icon:SetEventScriptArgNumber(ui.RBUTTONUP, -1)
    local edit = frame:CreateOrGetControl("edit", "cat_name_edit", x + 36, 45, 240, 30)
    AUTO_CAST(edit)
    edit:SetFontName("white_16_ol")
    edit:SetTextAlign("left", "center")
    edit:SetText(tostring(custom.name))
    edit:SetUserValue("CAT_KEY", selected)
    edit:SetEventScript(ui.ENTERKEY, "Another_inventory_cat_name_enter")
    Another_inventory_cat_button(frame, "cat_name_save", x + 282, 44, 90, 32,
        Another_inventory_cat_t("{ol}{s15}名前を保存", "{ol}{s15}Rename"), "test_pvp_btn", "Another_inventory_cat_name_click")
    Another_inventory_cat_button(frame, "cat_delete", x + 378, 44, 70, 32,
        Another_inventory_cat_t("{ol}{s15}削除", "{ol}{s15}Delete"), "test_red_button", "Another_inventory_cat_delete_click",
        selected)
end

-- 右: 分類の一覧。チェック = 選んだカテゴリに入っている
function Another_inventory_cat_build_leaves(frame, selected, scroll)
    local w = g.AINV_CAT_RIGHT_W
    local right = frame:CreateOrGetControl("groupbox", "cat_right", g.AINV_CAT_LEFT_W + 20, 84, w, g.AINV_CAT_H - 94)
    AUTO_CAST(right)
    right:SetSkinName("bg")
    right:EnableScrollBar(1)
    local split = Another_inventory_cat_tbl("cat_split")
    local y, rows = 8, 0
    for _, entry in ipairs(Another_inventory_cat_catalog()) do
        Another_inventory_cat_text(right, "cat_tag_" .. entry.tag, 10, y,
            "{ol}{s16}{#FFD900}" .. Another_inventory_label(entry.tag))
        y = y + 26
        for _, leaf in ipairs(entry.leaves) do
            Another_inventory_cat_leaf_row(right, leaf, 20, y, selected)
            local parts = g.AINV_LEAF_PARTS[leaf]
            if parts then
                local btn = Another_inventory_cat_button(right, "cat_split_" .. Another_inventory_ctrl_name(leaf), w - 100, y,
                    70, 25, split[leaf] and Another_inventory_cat_t("{ol}{s14}まとめる", "{ol}{s14}Merge") or
                        Another_inventory_cat_t("{ol}{s14}分ける", "{ol}{s14}Split"),
                    split[leaf] and "test_pvp_btn" or "test_gray_button", "Another_inventory_cat_split_click", leaf)
                btn:SetTextTooltip(split[leaf] and
                                       Another_inventory_cat_t("{ol}細かい分類をやめて 1 つに戻します",
                        "{ol}Merge back into one") or
                                       Another_inventory_cat_t("{ol}もっと細かい分類に分けます", "{ol}Split into finer classes"))
            end
            y = y + g.AINV_CAT_LEAF_H
            rows = rows + 1
            if parts and split[leaf] then
                for _, part in ipairs(parts) do
                    Another_inventory_cat_leaf_row(right, leaf .. "/" .. part.id, 50, y, selected)
                    y = y + g.AINV_CAT_LEAF_H
                    rows = rows + 1
                end
            end
        end
        y = y + 8
    end
    right:SetScrollPos(scroll)
    return rows
end

function Another_inventory_cat_row_text(cat)
    return "{ol}{s15}" .. Another_inventory_cat_label(cat)
end

-- 分類のキーを部品の名前に使える形にする
function Another_inventory_ctrl_name(leaf)
    local name = string.gsub(leaf, "/", "_")
    return name
end

function Another_inventory_cat_leaf_row(parent, leaf, x, y, selected)
    local current = Another_inventory_cat_of(leaf)
    local tag = Another_inventory_leaf_split(leaf)
    local name = Another_inventory_ctrl_name(leaf)
    local check = parent:CreateOrGetControl("checkbox", "cat_leaf_" .. name, x, y, 25, 25)
    AUTO_CAST(check)
    check:SetText("{ol}{s15}" .. Another_inventory_leaf_label(leaf, tag))
    check:SetCheck(current == selected and 1 or 0)
    check:SetEventScript(ui.LBUTTONUP, "Another_inventory_cat_leaf_click")
    check:SetEventScriptArgString(ui.LBUTTONUP, leaf)
    -- 元と違うカテゴリに入っているものは、今どこに入っているかを出す
    if current ~= tag then
        -- 分類の名前が長ければ右へずらす。「分ける」のボタンや枠の端に届く分は省略する
        local at_x = math.max(235, x + check:GetWidth() + 8)
        local right = g.AINV_CAT_RIGHT_W - (g.AINV_LEAF_PARTS[leaf] and 108 or 30)
        local at = parent:CreateOrGetControl("richtext", "cat_at_" .. name, at_x, y + 3, math.max(20, right - at_x), 20)
        AUTO_CAST(at)
        at:SetTextFixWidth(1)
        at:EnableTextOmitByWidth(1)
        at:EnableHitTest(0)
        at:SetText(Another_inventory_cat_at_text(current))
    end
end

function Another_inventory_cat_at_text(cat)
    return "{ol}{s13}{#99DDFF}→ " .. Another_inventory_cat_label(cat)
end

-- 名前を変えたカテゴリに入っている分類の「→ カテゴリ名」を書き換える(画面は組み直さない)
function Another_inventory_cat_refresh_at(frame, cat)
    local function refresh(leaf)
        if Another_inventory_cat_of(leaf) == cat then
            local at = GET_CHILD_RECURSIVELY(frame, "cat_at_" .. Another_inventory_ctrl_name(leaf))
            if at then
                at:SetText(Another_inventory_cat_at_text(cat))
            end
        end
    end
    for _, entry in ipairs(Another_inventory_cat_catalog()) do
        for _, leaf in ipairs(entry.leaves) do
            refresh(leaf)
            for _, part in ipairs(g.AINV_LEAF_PARTS[leaf] or {}) do
                refresh(leaf .. "/" .. part.id)
            end
        end
    end
end

-- 設定が変わった後: 保存して、一覧を出していれば組み直す
function Another_inventory_cat_changed(what)
    _nexus_addons_p_save_settings()
    g.vlog("another_inventory: カテゴリの設定を変えた: %s / 並び=%s", what,
        table.concat(Another_inventory_cat_order(), ","))
    local view = Another_inventory_active() and Another_inventory_view_visible()
    if view then
        Another_inventory_build(view, false)
    end
end

-- 操作の共通の入口。打ちかけの名前を先に取り込んでから fn を行い、画面を組み直す
function Another_inventory_cat_apply(what, fn)
    local frame = Another_inventory_cat_frame()
    if frame then
        Another_inventory_cat_commit_name(frame)
    end
    fn()
    Another_inventory_cat_changed(what)
    if frame then
        Another_inventory_cat_build(frame)
    end
end

function Another_inventory_cat_select_click(parent, ctrl, cat)
    local frame = Another_inventory_cat_frame()
    if not frame then
        return
    end
    if Another_inventory_cat_commit_name(frame) then
        Another_inventory_cat_changed("名前(選び直し)")
    end
    g.another_inventory_cat_selected = cat
    Another_inventory_cat_build(frame)
end

function Another_inventory_cat_new_click()
    Another_inventory_cat_apply("作成", function()
        g.another_inventory_cat_selected = Another_inventory_cat_create()
    end)
end

function Another_inventory_cat_move_click(parent, ctrl, cat, delta)
    Another_inventory_cat_apply("並び " .. cat, function()
        Another_inventory_cat_move(cat, delta)
    end)
end

function Another_inventory_cat_leaf_click(parent, ctrl, leaf)
    local selected = g.another_inventory_cat_selected
    Another_inventory_cat_apply("割り当て " .. leaf, function()
        if Another_inventory_cat_of(leaf) ~= selected then
            Another_inventory_cat_set(leaf, selected)
        elseif not Another_inventory_cat_unset(leaf, selected) then
            ui.SysMsg(Another_inventory_cat_t("移したい先のカテゴリを左で選んで、そこでチェックを入れてください",
                "Select the destination category on the left and check it there"))
        end
    end)
end

function Another_inventory_cat_split_click(parent, ctrl, leaf)
    Another_inventory_cat_apply("細目 " .. leaf, function()
        Another_inventory_cat_set_split(leaf, not Another_inventory_cat_tbl("cat_split")[leaf])
    end)
end

function Another_inventory_cat_icon_click(parent, ctrl, str, delta)
    local def = Another_inventory_cat_tbl("cat_custom")[g.another_inventory_cat_selected]
    if type(def) ~= "table" then
        return
    end
    Another_inventory_cat_apply("絵", function()
        local at = 1
        for i, icon in ipairs(g.AINV_CAT_ICONS) do
            if icon == def.icon then
                at = i
            end
        end
        def.icon = g.AINV_CAT_ICONS[(at - 1 + delta) % #g.AINV_CAT_ICONS + 1]
    end)
end

-- 名前の欄の中身を取り込む。変わったら true。**欄は作り直さない**(Enter の途中で消すとチャットが開く)
function Another_inventory_cat_commit_name(frame)
    local edit = frame:GetChild("cat_name_edit")
    if not edit then
        return false
    end
    AUTO_CAST(edit)
    local cat = edit:GetUserValue("CAT_KEY")
    local def = Another_inventory_cat_tbl("cat_custom")[cat]
    local name = Another_inventory_cat_clean_name(edit:GetText())
    if type(def) ~= "table" or name == "" or name == def.name then
        return false
    end
    def.name = name
    local row = GET_CHILD_RECURSIVELY(frame, "cat_name_" .. cat)
    if row then
        row:SetText(Another_inventory_cat_row_text(cat))
    end
    Another_inventory_cat_refresh_at(frame, cat)
    return true
end

function Another_inventory_cat_name_click()
    local frame = Another_inventory_cat_frame()
    if frame and Another_inventory_cat_commit_name(frame) then
        Another_inventory_cat_changed("名前")
    end
end

function Another_inventory_cat_name_enter()
    local chat = ui.GetFrame("chat")
    g.another_inventory_chat_was_open = chat ~= nil and chat:IsVisible() == 1
    ReserveScript("Another_inventory_cat_after_enter()", 0.05)
    Another_inventory_cat_name_click()
end

-- 保険: この Enter でチャットの入力欄が開いてしまったら閉じる(前から開いていたものは触らない)
function Another_inventory_cat_after_enter()
    local chat = ui.GetFrame("chat")
    local open = chat ~= nil and chat:IsVisible() == 1
    g.vlog("another_inventory: Enter の後のチャット入力欄 前=%s 後=%s", tostring(g.another_inventory_chat_was_open),
        tostring(open))
    if open and not g.another_inventory_chat_was_open then
        ui.CloseFrame("chat")
    end
end

function Another_inventory_cat_delete_click(parent, ctrl, cat)
    ui.MsgBox(string.format(Another_inventory_cat_t(
        "{ol}カテゴリ「%s」を消しますか？{nl}中の分類は元のカテゴリへ戻ります(品物は消えません)",
        "{ol}Delete the category \"%s\"?{nl}Its contents return to their original categories (no items are deleted)"),
        Another_inventory_cat_label(cat)), string.format("Another_inventory_cat_delete(%q)", cat), "None")
end

function Another_inventory_cat_delete(cat)
    Another_inventory_cat_apply("削除 " .. cat, function()
        Another_inventory_cat_remove(cat)
        g.another_inventory_cat_selected = Another_inventory_cat_order()[1]
    end)
end

function Another_inventory_cat_reset_click()
    ui.MsgBox(Another_inventory_cat_t(
        "{ol}作ったカテゴリ・並び順・割り当てを{nl}すべて初期状態に戻しますか？(品物は消えません)",
        "{ol}Reset all categories, their order and contents?{nl}(No items are deleted)"), "Another_inventory_cat_reset()", "None")
end

function Another_inventory_cat_reset()
    Another_inventory_cat_apply("初期化", function()
        local collapsed = Another_inventory_cat_tbl("collapsed")
        for cat, _ in pairs(Another_inventory_cat_tbl("cat_custom")) do
            collapsed[cat] = nil
        end
        for _, name in ipairs({"cat_order", "cat_custom", "cat_assign", "cat_split"}) do
            g.settings.another_inventory[name] = {}
        end
        g.another_inventory_cat_selected = Another_inventory_cat_order()[1]
    end)
end
-- another_inventory_category ここまで
