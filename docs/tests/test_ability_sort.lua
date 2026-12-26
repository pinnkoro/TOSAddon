-- mini_addons の「特性をスキル順に並べる」を luajit 上で検査する（ゲーム不要）。
--
-- 並びの規則（misc/ability_sort.lua）:
--   1. スキルに紐付かない特性 … 先頭
--   2. スキルに紐付く特性     … 対応するスキルの表示順。同じスキルの中は素の並びを保つ
--   3. DEFAULT_ABIL           … 末尾（素と同じ）
-- 実機では素の並びが不安定ソート由来で毎回同じとは限らず、目視では「なんとなく揃った」
-- までしか分からない。規則どおりに決まることをここで機械的に見る。
--
-- 使い方（リポジトリルートから）:
--     luajit docs/tests/test_ability_sort.lua

local MANIFEST = "nexus_addons_p/src/build_manifest.json"
local SRC_DIR = "nexus_addons_p/src/"
local SRC_PREFIX = "addons/mini_addons/"
local SRC = SRC_PREFIX .. "**（manifest 順に連結）"

local function read_file(path)
    local f = assert(io.open(path, "r"), "読めない（リポジトリルートから実行すること）: " .. path)
    local data = f:read("*a")
    f:close()
    return data
end

local function mini_addons_parts()
    local targets = assert(read_file(MANIFEST):match('"targets"%s*:%s*(%b{})'),
        "manifest の targets を切り出せない: " .. MANIFEST)
    local parts = nil
    for array in targets:gmatch("%b[]") do
        local found = {}
        for rel in array:gmatch('"(' .. SRC_PREFIX .. '[^"]+%.lua)"') do
            table.insert(found, rel)
        end
        if #found > 0 then
            assert(parts == nil, "mini_addons の断片が複数の targets に散っている: " .. MANIFEST)
            parts = found
        end
    end
    assert(parts and #parts > 0, "manifest から mini_addons の断片を拾えない: " .. MANIFEST)
    return parts
end

-- ===== ゲーム API のスタブ =====
package.preload["json"] = function()
    return {encode = function() return "" end, decode = function() return {} end}
end

-- 素のスキル・特性ウィンドウの「職業 1 つ分」をここで持つ。
-- スキル欄: 解放 Lv ごとの段（Y）と段の中の位置（X）
-- 特性欄: 素が作った行（Y = 素の並び。高さは行ごとに違う）と、表示の種類（全特性 / スキルごと）
local world = {}
local function reset_world()
    world = {
        skills = {}, -- name -> {x, y}
        ability_rows = {}, -- 素の並び順に {name}
        row_pos = {}, -- name -> {x, y}
        ability_cls = {}, -- name -> {ClassName, SkillCategory, Keyword, ActiveGroup}
        row_height = {}, -- name -> 高さ（素の行はカードで、高さがまちまち）
        extra_children = {}, -- 行以外の子（スキルごと表示の見出しなど）の名前
        vlog = {},
        skillability_visible = 1,
        show_all = 1 -- ability_gb の ShowAllTraits（1 = 全特性の表示）
    }
end
reset_world()

local ROW_PREFIX = "skillability_ability_"
local ROW_HEIGHT = 40
local ROW_GAP = 6
local LIST_PAD = 8

local function make_row(name)
    return {
        GetName = function() return ROW_PREFIX .. name end,
        GetX = function() return world.row_pos[name].x end,
        GetY = function() return world.row_pos[name].y end,
        GetHeight = function()
            local h = world.row_height[name]
            if h == nil then
                return ROW_HEIGHT
            end
            return h
        end,
        SetPos = function(_, x, y) world.row_pos[name] = {x = x, y = y} end
    }
end

local abilitylist_gb = {
    GetChildCount = function() return #world.ability_rows + #world.extra_children end,
    GetChildByIndex = function(_, i)
        if i < #world.ability_rows then
            return make_row(world.ability_rows[i + 1])
        end
        -- 名前だけ(文字列)なら、行の範囲に重なる見出しとして扱う
        local extra = world.extra_children[i - #world.ability_rows + 1]
        if type(extra) == "string" then
            extra = {name = extra, y = LIST_PAD, h = ROW_HEIGHT}
        end
        return {
            GetName = function() return extra.name end,
            GetY = function() return extra.y end,
            GetHeight = function() return extra.h end
        }
    end
}
local skilltree_gb = {}
local skill_gb = {}
-- 素の skillability フレーム。**窓が出ていないときは並べ替えない**ので、
-- 見えているかどうかをここで切り替えられるようにする(既定は出ている)。
local skillability_frame = {
    IsVisible = function() return world.skillability_visible end
}
local ability_gb = {
    GetTopParentFrame = function() return skillability_frame end,
    GetUserIValue = function(_, key)
        if key == "ShowAllTraits" then
            return world.show_all
        end
        return 0
    end,
    GetUserValue = function() return "None" end
}
local skillability_job = {
    GetUserConfig = function(_, key)
        if key == "ROW_GAP" then
            return tostring(ROW_GAP)
        end
        return "None"
    end
}

_G.GET_CHILD = function(parent, name)
    if parent == ability_gb and name == "abilitylist_gb" then
        return abilitylist_gb
    end
    if parent == skillability_job and name == "skill_gb" then
        return skill_gb
    end
    return nil
end
_G.GET_CHILD_RECURSIVELY = function(parent, name)
    if parent == skill_gb and name == "skilltree_gb" then
        return skilltree_gb
    end
    if parent == skilltree_gb then
        local skill = name:match("^SKILL_(.+)$")
        local pos = skill and world.skills[skill]
        if pos then
            return {GetX = function() return pos.x end, GetY = function() return pos.y end}
        end
    end
    return nil
end
_G.AUTO_CAST = function() end
_G.TryGetProp = function(obj, prop, default)
    if obj ~= nil and obj[prop] ~= nil then
        return obj[prop]
    end
    return default
end
_G.GetClass = function(cat, name)
    if cat == "Ability" then
        return world.ability_cls[name]
    end
    return {Name = name}
end
-- SkillTree は "<job>_<n>" の連番で引く（素の GET_TREE_INFO_VEC と同じ）
local skill_tree = {}
_G.GetClassList = function(cat) return cat end
_G.GetClassByNameFromList = function(_, name)
    return skill_tree[name]
end
_G.IS_ABILITY_KEYWORD = function(cls, keyword)
    return cls.Keyword == keyword
end
_G.ui = {
    GetControlSetAttribute = function() return ROW_HEIGHT end,
    GetFrame = function() return nil end,
    SysMsg = function() end,
    Chat = function() end,
    CreateContextMenu = function() return {} end,
    AddContextMenuItem = function() end,
    OpenContextMenu = function() end,
    ENTERKEY = "ENTERKEY"
}
_G.GetIES = function(obj) return obj end
_G.ReserveScript = function() end
_G.pc = {ReqExecuteTx_Item = function() end}
_G.session = {
    loginInfo = {GetAID = function() return "me_aid" end, GetChannel = function() return 1 end},
    world = {
        IsIntegrateServer = function() return false end,
        IsIntegrateIndunServer = function() return false end,
        IsDungeon = function() return false end
    },
    party = {GetAllMemberCount = function() return 1 end},
    colonywar = {GetIsColonyWarMap = function() return false end},
    IsGM = function() return 0 end
}
_G.ScpArgMsg = function(key) return key end
_G.ClMsg = function(key) return key end
_G.GetClassByType = function() return {} end
_G.IsBuffApplied = function() return "NO" end
_G.GetPCObjectByCID = function() return nil end
_G.GetMyPCObject = function() return {} end
_G.GETMYFAMILYNAME = function() return "me" end
_G.CHAT_SYSTEM = function() end
_G.config = {GetXMLConfig = function() return 0 end}
_G.info = {
    GetTargetInfo = function() return {IsDummyPC = 0, isSkillObj = 0} end,
    GetCID = function() return "None" end,
    IsPC = function() return 1 end
}
_G.world = {
    IsPVPMap = function() return false end,
    GetActor = function() return nil end
}
_G.FRIEND_LIST_COMPLETE = 0
_G.PARTY_NORMAL = 0
_G.PARTY_GUILD = 1
_G.IS_IN_EVENT_MAP = function() return false end

-- ===== 読み込み =====
_G.__core_g_stub = {
    vlog = function(fmt, ...)
        local ok, line = pcall(string.format, fmt, ...)
        table.insert(world.vlog, ok and line or fmt)
    end,
    FUNCS = {},
    save_json = function() end,
    load_json = function() return nil end,
    register_msg = function() end,
    setup_hook = function() end,
    setup_hook_and_event = function() end
}
local PRELUDE = [[
local addon_name_lower = "_nexus_addons_p"
local g = _G.__core_g_stub
]]

local src_parts = {}
for _, rel in ipairs(mini_addons_parts()) do
    local data = read_file(SRC_DIR .. rel)
    if #src_parts > 0 and src_parts[#src_parts]:sub(-1) ~= "\n" then
        table.insert(src_parts, "\n")
    end
    table.insert(src_parts, data)
end
local chunk = assert(loadstring(PRELUDE .. table.concat(src_parts), "@" .. SRC))
chunk()

local mini = _G.ADDONS.norisan.MINI_ADDONS_P
mini.settings = {ability_sort = 1}
mini.FUNCS = {}

-- ===== 検査の道具 =====
local failed = 0
local function check(label, got, want)
    if got == want then
        print(string.format("  ok  %s = %s", label, tostring(got)))
    else
        failed = failed + 1
        print(string.format("  NG  %s: expected %s, got %s", label, tostring(want), tostring(got)))
    end
end

local function join(list)
    return table.concat(list, ",")
end

-- 行の Y 座標の昇順に名前を並べる（= 画面に出る順）
local function screen_order()
    local names = {}
    for _, name in ipairs(world.ability_rows) do
        names[#names + 1] = name
    end
    table.sort(names, function(a, b) return world.row_pos[a].y < world.row_pos[b].y end)
    return names
end

-- 職業 1 つ分を組む。skills は表示順（{name, x, y}）、abilities は素の並び順
local function setup_job(job, skills, abilities)
    reset_world()
    skill_tree = {}
    for i, sk in ipairs(skills) do
        -- SkillTree の添字は表示順とわざと逆にして、画面の位置から順を取っていることを見る
        skill_tree[job .. "_" .. (#skills - i + 1)] = {SkillName = sk.name, UnlockClassLevel = sk.unlock or 1}
        if sk.x ~= nil then
            world.skills[sk.name] = {x = sk.x, y = sk.y}
        end
    end
    for i, ab in ipairs(abilities) do
        world.ability_rows[i] = ab.name
        world.row_pos[ab.name] = {x = 30, y = LIST_PAD + (i - 1) * (ROW_HEIGHT + ROW_GAP)}
        world.ability_cls[ab.name] = {
            ClassName = ab.name,
            SkillCategory = ab.skills,
            Keyword = ab.default and "DEFAULT_ABIL" or "None",
            ActiveGroup = ab.group or "None"
        }
    end
end

-- ===== 1. 純ロジック: 並びの規則 =====
print("[1] Mini_addons_ability_sort_order")
do
    local rows = {
        {name = "c_default", skills = {}, is_default = true, pos = 1},
        {name = "b2", skills = {"B"}, pos = 2},
        {name = "none1", skills = {}, pos = 3},
        {name = "a1", skills = {"A"}, pos = 4},
        {name = "b1", skills = {"B"}, pos = 5},
        {name = "ab", skills = {"B", "A"}, pos = 6}, -- 一番早いスキル(A)の位置へ
        {name = "none2", skills = {"Unknown"}, pos = 7}, -- 知らないスキルは紐付かない扱い
        {name = "a_default", skills = {"A"}, is_default = true, pos = 8}
    }
    local sorted = _G.Mini_addons_ability_sort_order(rows, {A = 1, B = 2})
    local names = {}
    for i, r in ipairs(sorted) do names[i] = r.name end
    check("並び", join(names), "none1,none2,a1,ab,b2,b1,c_default,a_default")
    check("要素はそのまま", sorted[3], rows[4])
end

print("[1b] 同じ ActiveGroup は隣り合わせにする（紐付くスキルが違っても）")
do
    -- Desperado22/23 のように、同じ組でも SkillCategory が別のスキルを指す組と、
    -- Schwarzereiter31/34 のように片方が All(= 紐付かない)の組
    local rows = {
        {name = "c1", skills = {"C"}, pos = 1},
        {name = "g_b", skills = {"B"}, active_group = "G", pos = 2},
        {name = "a1", skills = {"A"}, pos = 3},
        {name = "g_a", skills = {"A"}, active_group = "G", pos = 4},
        {name = "h_all", skills = {}, active_group = "H", pos = 5},
        {name = "b1", skills = {"B"}, pos = 6},
        {name = "h_c", skills = {"C"}, active_group = "H", pos = 7},
        {name = "none", skills = {}, pos = 8}
    }
    local sorted = _G.Mini_addons_ability_sort_order(rows, {A = 1, B = 2, C = 3})
    local names = {}
    for i, r in ipairs(sorted) do names[i] = r.name end
    -- G は一番早い A の位置(a1 の後。組の先頭の素の並び 2 < a1 の 3 なので a1 より前)、
    -- H は紐付く方(C)の位置へ組ごと移る。All の h_all は先頭には行かない
    check("並び", join(names), "none,g_b,g_a,a1,b1,c1,h_all,h_c")
    -- 組の中は素の並びを保つ
    check("組の中の並び", names[2] .. "," .. names[3], "g_b,g_a")
    check("None は単独扱い", sorted[1].name, "none")
end

print("[2] Mini_addons_ability_sort_split_skills")
do
    check("3 つ", join(_G.Mini_addons_ability_sort_split_skills("A;B;C")), "A,B,C")
    check("None", #_G.Mini_addons_ability_sort_split_skills("None"), 0)
    check("nil", #_G.Mini_addons_ability_sort_split_skills(nil), 0)
    check("空", #_G.Mini_addons_ability_sort_split_skills(""), 0)
end

-- ===== 2. フック: 素の行を並べ直す =====
print("[3] 画面の位置からスキル順を取り、行を並べ直す")
do
    -- スキル欄: Lv1 の段に Slash / Bash、Lv16 の段に Guard
    setup_job("Swordman", {
        {name = "Slash", x = 10, y = 0},
        {name = "Bash", x = 100, y = 0},
        {name = "Guard", x = 10, y = 80, unlock = 16}
    }, {
        {name = "Guard1", skills = "Guard", group = "G"},
        {name = "Default", skills = "None", default = true},
        {name = "Bash1", skills = "Bash"},
        {name = "Common", skills = "None"},
        {name = "Slash1", skills = "Slash"},
        {name = "Guard2", skills = "Guard", group = "G"}
    })
    local origin_called = 0
    mini.FUNCS["SKILLABILITY_FILL_ABILITY_GB"] = function() origin_called = origin_called + 1 end
    _G.Mini_addons_SKILLABILITY_FILL_ABILITY_GB(skillability_job, ability_gb, "Swordman")
    check("素を呼ぶ", origin_called, 1)
    check("画面の並び", join(screen_order()), "Common,Slash1,Bash1,Guard1,Guard2,Default")
    check("X は保つ", world.row_pos.Guard1.x, 30)
    check("先頭は素の先頭の Y", world.row_pos.Common.y, LIST_PAD)
    check("行の高さ + ROW_GAP で刻む", world.row_pos.Slash1.y, LIST_PAD + ROW_HEIGHT + ROW_GAP)
    check("vlog に出所", world.vlog[#world.vlog]:find("画面の位置", 1, true) ~= nil, true)
end

print("[3b] 行の高さがまちまちでも重ならずに積む")
do
    setup_job("Swordman", {{name = "Slash", x = 10, y = 0}, {name = "Bash", x = 100, y = 0}}, {
        {name = "Bash1", skills = "Bash"},
        {name = "Slash1", skills = "Slash"}
    })
    world.row_height.Slash1 = 90
    mini.FUNCS["SKILLABILITY_FILL_ABILITY_GB"] = function() end
    _G.Mini_addons_SKILLABILITY_FILL_ABILITY_GB(skillability_job, ability_gb, "Swordman")
    check("画面の並び", join(screen_order()), "Slash1,Bash1")
    check("2 行目は 1 行目の高さぶん下", world.row_pos.Bash1.y, LIST_PAD + 90 + ROW_GAP)
end

print("[4] スキルの行が見つからなければ解放 Lv → 添字で決める")
do
    setup_job("Swordman", {
        {name = "Slash", unlock = 1}, -- 添字 3
        {name = "Bash", unlock = 1}, -- 添字 2
        {name = "Guard", unlock = 16} -- 添字 1
    }, {
        {name = "Guard1", skills = "Guard"},
        {name = "Slash1", skills = "Slash"},
        {name = "Bash1", skills = "Bash"}
    })
    mini.FUNCS["SKILLABILITY_FILL_ABILITY_GB"] = function() end
    _G.Mini_addons_SKILLABILITY_FILL_ABILITY_GB(skillability_job, ability_gb, "Swordman")
    -- 解放 Lv1 の中は添字順(Bash=2, Slash=3)、Lv16 の Guard が最後
    check("画面の並び", join(screen_order()), "Bash1,Slash1,Guard1")
    check("vlog に出所", world.vlog[#world.vlog]:find("解放Lv/添字", 1, true) ~= nil, true)
end

print("[5] OFF と Common タブとスキルごとの表示は素のまま")
do
    setup_job("Swordman", {{name = "Slash", x = 0, y = 0}}, {
        {name = "Slash1", skills = "Slash"},
        {name = "Common", skills = "None"}
    })
    local origin_called = 0
    mini.FUNCS["SKILLABILITY_FILL_ABILITY_GB"] = function() origin_called = origin_called + 1 end
    mini.settings.ability_sort = 0
    _G.Mini_addons_SKILLABILITY_FILL_ABILITY_GB(skillability_job, ability_gb, "Swordman")
    check("OFF: 素を呼ぶ", origin_called, 1)
    check("OFF: 並びは素のまま", join(screen_order()), "Slash1,Common")
    mini.settings.ability_sort = 1
    _G.Mini_addons_SKILLABILITY_FILL_ABILITY_GB(skillability_job, ability_gb, "Common")
    check("Common: 素を呼ぶ", origin_called, 2)
    check("Common: 並びは素のまま", join(screen_order()), "Slash1,Common")
    world.show_all = 0
    _G.Mini_addons_SKILLABILITY_FILL_ABILITY_GB(skillability_job, ability_gb, "Swordman")
    check("スキルごと: 素を呼ぶ", origin_called, 3)
    check("スキルごと: 並びは素のまま", join(screen_order()), "Slash1,Common")
    check("スキルごと: vlog に理由", world.vlog[#world.vlog]:find("スキルごとの表示", 1, true) ~= nil, true)
    world.show_all = 1
end

print("[6] 並べ直しに失敗しても素の結果を巻き込まない")
do
    setup_job("Swordman", {{name = "Slash", x = 0, y = 0}}, {{name = "Slash1", skills = "Slash"}})
    local saved = _G.Mini_addons_ability_sort_order
    _G.Mini_addons_ability_sort_order = function() error("boom") end
    mini.FUNCS["SKILLABILITY_FILL_ABILITY_GB"] = function() end
    local ok = pcall(_G.Mini_addons_SKILLABILITY_FILL_ABILITY_GB, skillability_job, ability_gb, "Swordman")
    _G.Mini_addons_ability_sort_order = saved
    check("フックは落ちない", ok, true)
    check("vlog に失敗", world.vlog[#world.vlog]:find("並べ替えに失敗", 1, true) ~= nil, true)
end

print("[7] 行を動かす途中で失敗したら素の並びへ戻す")
do
    setup_job("Swordman", {{name = "Slash", x = 0, y = 0}}, {
        {name = "Common", skills = "None"},
        {name = "Slash1", skills = "Slash"},
        {name = "Default", skills = "None", default = true}
    })
    -- 2 行目の高さが取れていない(nil + 数値で落ちる)状態を作る
    world.row_height.Slash1 = false
    mini.FUNCS["SKILLABILITY_FILL_ABILITY_GB"] = function() end
    local ok = pcall(_G.Mini_addons_SKILLABILITY_FILL_ABILITY_GB, skillability_job, ability_gb, "Swordman")
    check("フックは落ちない", ok, true)
    check("行は素の並びへ戻る", join(screen_order()), "Common,Slash1,Default")
    check("Y も素の位置", world.row_pos.Slash1.y, LIST_PAD + ROW_HEIGHT + ROW_GAP)
    check("vlog に戻したこと", world.vlog[#world.vlog]:find("素の並びへ戻した", 1, true) ~= nil, true)
end

print("[8] 一覧に行以外があれば触らない")
do
    setup_job("Swordman", {{name = "Slash", x = 0, y = 0}}, {
        {name = "Slash1", skills = "Slash"},
        {name = "Common", skills = "None"}
    })
    world.extra_children = {"traitGroupCommon"}
    mini.FUNCS["SKILLABILITY_FILL_ABILITY_GB"] = function() end
    _G.Mini_addons_SKILLABILITY_FILL_ABILITY_GB(skillability_job, ability_gb, "Swordman")
    check("並びは素のまま", join(screen_order()), "Slash1,Common")
    check("vlog に理由", world.vlog[#world.vlog]:find("行以外", 1, true) ~= nil, true)
end

print("[8b] 行以外の子が行の範囲の外にあれば無視して並べ替える")
do
    -- 実機の全特性の表示で、行以外の子が 1 個あって並べ替えが止まっていた(2026-12-26)
    setup_job("Swordman", {{name = "Slash", x = 0, y = 0}}, {
        {name = "Default", skills = "None", default = true},
        {name = "Slash1", skills = "Slash"},
        {name = "Common", skills = "None"}
    })
    -- 高さ 0 の子と、行の下に置かれた子(どちらも行に被らない)
    world.extra_children = {{name = "scroll_spacer", y = 20, h = 0}, {name = "footer", y = 5000, h = 30}}
    mini.FUNCS["SKILLABILITY_FILL_ABILITY_GB"] = function() end
    _G.Mini_addons_SKILLABILITY_FILL_ABILITY_GB(skillability_job, ability_gb, "Swordman")
    check("並べ替わる", join(screen_order()), "Common,Slash1,Default")
    check("vlog に無視した子", world.vlog[1]:find("footer", 1, true) ~= nil, true)
end

print("[8c] グループボックスのスクロールバー(_SCR)は行に被っていても数えない")
do
    -- 実機: 全特性の表示で _SCR(y=0 h=365) が行に被り、並べ替えが止まっていた(2026-12-26)
    setup_job("Swordman", {{name = "Slash", x = 0, y = 0}}, {
        {name = "Slash1", skills = "Slash"},
        {name = "Common", skills = "None"}
    })
    world.extra_children = {{name = "_SCR", y = 0, h = 365}}
    mini.FUNCS["SKILLABILITY_FILL_ABILITY_GB"] = function() end
    _G.Mini_addons_SKILLABILITY_FILL_ABILITY_GB(skillability_job, ability_gb, "Swordman")
    check("並べ替わる", join(screen_order()), "Common,Slash1")
end

print("[9] 窓が出ていないときは並べ替えない")
do
    -- 素は装備の変更でも(窓を閉じたままでも)ここを呼ぶ。見えない窓を組み替えても
    -- 意味が無いうえ、装備を 1 部位変えるたびに走って重い。
    setup_job("Swordman", {{name = "Slash", x = 0, y = 0}}, {
        {name = "Slash1", skills = "Slash"},
        {name = "Common", skills = "None"}
    })
    world.skillability_visible = 0
    local origin_called = 0
    mini.FUNCS["SKILLABILITY_FILL_ABILITY_GB"] = function() origin_called = origin_called + 1 end
    _G.Mini_addons_SKILLABILITY_FILL_ABILITY_GB(skillability_job, ability_gb, "Swordman")
    -- 素はいつもどおり呼ぶ(こちらが止めてよいのは並べ替えだけ)
    check("素は呼ぶ", origin_called, 1)
    check("並びは素のまま", join(screen_order()), "Slash1,Common")
    world.skillability_visible = 1
end

if failed > 0 then
    print(string.format("FAILED: %d", failed))
    os.exit(1)
end
print("all ok")
