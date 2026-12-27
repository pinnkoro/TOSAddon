-- no_check の交換ショップ機能（材料の自動登録・確認画面の省略）を luajit 上で検査する（ゲーム不要）。
--
-- 確認画面の省略は取り消せない交換を行うので、「やってはいけないときにやらない」側を見る。
--
-- 使い方（リポジトリルートから）:
--     luajit docs/tests/test_no_check_shop.lua
local SRC = "nexus_addons_p/src/addons/no_check/no_check.lua"
local f = assert(io.open(SRC, "r"), "読めない（リポジトリルートから実行すること）: " .. SRC)
local source = f:read("*a")
f:close()

local g = {settings = {no_check = {}}, FUNCS = {}, vlog = function(fmt, ...) string.format(fmt, ...) end}
g.setup_hook = function(fn, name)
    g.FUNCS[name] = g.FUNCS[name] or _G[name]
    _G[name] = fn
end
_G.__g = g
_G.ui = {DROP = "DROP", LBUTTONUP = "LBUTTONUP"}
_G.GetClass = function(_, name) return {ItemType = name == "sword" and "Equip" or "Etc"} end
_G.TryGetProp = function(obj, prop, default) return obj and obj[prop] or default end
_G.GET_CHILD = function(parent, name) return parent:GetChild(name) end
assert(loadstring('local addon_name_lower, g = "_nexus_addons_p", _G.__g\n' .. source, "@" .. SRC))()

local failed = 0
local function check(label, got, want)
    if got == want then
        print(string.format("  ok  %s = %s", label, tostring(got)))
    else
        failed = failed + 1
        print(string.format("  NG  %s: expected %s, got %s", label, tostring(want), tostring(got)))
    end
end

-- ===== 画面のスタブ =====
local function node(name, visible)
    local n = {name = name, visible = visible or 1, children = {}, values = {}}
    function n:GetName() return self.name end
    function n:IsVisible() return self.visible end
    function n:GetParent() return self.parent end
    function n:GetTopParentFrame() return self.parent and self.parent:GetTopParentFrame() or self end
    function n:GetChildCount() return #self.children end
    function n:GetChildByIndex(i) return self.children[i + 1] end
    function n:GetUserValue(k) return self.values[k] or "None" end
    function n:GetUserIValue(k) return tonumber(self.values[k]) or 0 end
    function n:GetEventScript() return self.script end
    function n:GetEventScriptArgString() return self.arg end
    function n:GetChild(k)
        for _, c in ipairs(self.children) do
            if c.name == k then return c end
        end
    end
    function n:add(c)
        c.parent = self
        table.insert(self.children, c)
        return c
    end
    return n
end

local pressed
local function press(script)
    return function(material)
        table.insert(pressed, script .. ":" .. material.values.ClassName)
        material.values.MATERIAL_IS_SELECTED = "selected"
    end
end
_G.CRAFT_ITEM_ALL = press("ITEM")
_G.CRAFT_PVP_MINE_ITEM_ALL = press("COIN")

local function build(frame_name, materials)
    pressed = {}
    local row = node(frame_name):add(node("ROW"))
    row:add(node("tradeBtn"))
    for i, m in ipairs(materials) do
        local material = row:add(node("EACHMATERIALITEM_" .. i))
        material.values = {ClassName = m[1], MATERIAL_IS_SELECTED = m.selected and "selected" or "nonselected"}
        material:add(node("btn", m.short and 0 or 1)).script = m[2]
        material:add(node("slot")).arg = tostring(m.need or 10)
        material:add(node("registered", 0))
    end
    return row:add(node("gbox")):add(node("itemcount"))
end

local changed = 0
_G.EARTHTOWERSHOP_CHANGECOUNT = function() changed = changed + 1 end
local review, confirms, mismatch = node("ledgerReview", 0), 0, false
_G.ui.GetFrame = function() return node("earthtowershop") end
_G.GET_CHILD_RECURSIVELY = function(_, name) return name == "ledgerReview" and review or nil end
local can_review = true
_G.EARTH_LEDGER_REVIEW = function() review.visible = can_review and 1 or 0 end
_G.EARTH_LEDGER_CONFIRM = function()
    confirms = confirms + 1
    if confirms > 5 then error("確定を繰り返している") end
    if mismatch then
        EARTH_LEDGER_REVIEW(node("ROW"))
        return
    end
    review.visible = 0
end
No_check_shop_hooks()

local COIN = {"dummy_SauleCertificate", "CRAFT_PVP_MINE_ITEM_ALL"}
local function set(use, register, skip)
    g.settings.no_check = {use = use, shop_auto_register = register, shop_skip_review = skip}
end

print("[1] 材料の自動登録")
set(1, 1, 0)
EARTHTOWERSHOP_CHANGECOUNT(nil, build("earthtowershop", {COIN, {"misc_ore", "CRAFT_ITEM_ALL"}}), 1)
check("素を呼んだ", changed, 1)
check("コインと材料を登録", table.concat(pressed, ","), "COIN:dummy_SauleCertificate,ITEM:misc_ore")
EARTHTOWERSHOP_CHANGECOUNT(nil, build("earthtowershop", {
    {"sword", "CRAFT_ITEM_ALL"}, {"misc_a", "CRAFT_ITEM_ALL", short = true}, {"misc_b", "CRAFT_ITEM_ALL", need = 0},
    {"misc_c", "CRAFT_ITEM_ALL", selected = true}, {"misc_d", "SOMETHING_ELSE"}}), 1)
check("装備・不足・0 個・登録済み・知らないボタンは押さない", #pressed, 0)
EARTHTOWERSHOP_CHANGECOUNT(nil, build("legend_craft", {COIN}), 1)
check("別の窓では動かない", #pressed, 0)

print("[2] OFF なら素のまま")
for _, case in ipairs({{0, 1}, {1, 0}, {1, nil}}) do
    set(case[1], case[2], 0)
    changed = 0
    EARTHTOWERSHOP_CHANGECOUNT(nil, build("earthtowershop", {COIN}), 1)
    check(string.format("use=%s register=%s", tostring(case[1]), tostring(case[2])), changed .. "/" .. #pressed, "1/0")
end

print("[3] 確認画面の省略")
local function review_once()
    confirms, review.visible = 0, 0
    EARTH_LEDGER_REVIEW(node("ROW"))
    return confirms
end
set(1, 0, 1)
check("1 回だけ確定する", review_once(), 1)
set(1, 0, 0)
check("設定 OFF なら確定しない", review_once(), 0)
check("確認画面は出ている", review.visible, 1)
set(0, 0, 1)
check("No Check が OFF なら確定しない", review_once(), 0)
set(1, 0, 1)
can_review = false
check("確認画面が出なければ確定しない", review_once(), 0)
can_review, mismatch = true, true
check("内訳が食い違っても 1 回で止まる", review_once(), 1)
check("確認画面が残る", review.visible, 1)
mismatch = false
check("次の交換では動く", review_once(), 1)

print("[4] 設定画面の項目と、registry の既定値がそろっている")
do
    local r = assert(io.open("nexus_addons_p/src/core/10_registry.lua", "r"))
    local registry = r:read("*a")
    r:close()
    local data = registry:match('key = "no_check",.-data = (%b{})')
    local defaults = {}
    for key, value in data:gmatch("([%w_]+) = ([01]),") do
        defaults[key] = tonumber(value)
    end
    defaults.use = nil
    check("設定画面を開ける", data:find("frame_use = true", 1, true) ~= nil, true)
    for _, section in ipairs(No_check_settings_options()) do
        for _, option in ipairs(section) do
            -- 前からある機能は ON、交換ショップだけ OFF
            check(option[1], defaults[option[1]], option[1]:find("^shop_") and 0 or 1)
            check(option[1] .. " を使っている",
                source:find('No_check_enabled("' .. option[1] .. '")', 1, true) ~= nil, true)
            defaults[option[1]] = nil
        end
    end
    check("画面に出ていない項目が無い", next(defaults), nil)
end

print("[5] 項目を OFF にすると素を呼ぶ")
g.get_event_args = function() return "arg1", "arg2" end
for name, key in pairs({
    EQUIP_CARDSLOT_INFO_OPEN = "skip_card_remove",
    EQUIP_GODDESSCARDSLOT_INFO_OPEN = "skip_card_remove",
    BEFORE_APPLIED_YESSCP_OPEN_BASIC_MSG = "skip_item_use",
    BEFORE_APPLIED_NON_EQUIP_ITEM_OPEN = "skip_cardbook",
    CARD_SLOT_EQUIP = "skip_card_equip",
    GODDESS_MGR_SOCKET_REQ_GEM_REMOVE = "skip_gem_remove",
    UNLOCK_TRANSMUTATIONSPREADER_BELONGING_SCROLL_EXEC_ASK_AGAIN = "skip_unbind",
    UNLOCK_ACC_BELONGING_SCROLL_EXEC_ASK_AGAIN = "skip_unbind",
    SELECT_ZONE_MOVE_CHANNEL = "skip_channel"
}) do
    local called = nil
    g.FUNCS[name] = function(arg) called = arg end
    g.settings.no_check = {use = 1, [key] = 0}
    _G["No_check_" .. name]()
    check(name, called, "arg1")
end

if failed > 0 then
    print(string.format("FAILED: %d", failed))
    os.exit(1)
end
print("ALL OK")
