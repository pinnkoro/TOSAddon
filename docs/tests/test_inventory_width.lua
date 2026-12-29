-- インベントリの幅(素の設定で 501 / 690 / 942)ごとに、タイトル帯のボタンと隣の窓が収まるかを
-- luajit 上で検査する（ゲーム不要）。
--
-- 使い方（リポジトリルートから）:
--     luajit docs/tests/test_inventory_width.lua
local SRC = "nexus_addons_p/src/"
local function read(path)
    local f = assert(io.open(SRC .. path, "r"), "読めない（リポジトリルートから実行すること）: " .. path)
    local s = f:read("*a")
    f:close()
    return (s:gsub("\r\n", "\n"))
end
-- from を含む所から to の手前までを切り出して読み込む
local function load_part(path, from, to)
    local s = read(path)
    local a = assert(s:find(from, 1, true), path .. " に無い: " .. from)
    local b = assert(s:find(to, a, true), path .. " に無い: " .. to)
    assert(loadstring('local addon_name_lower, g = "_nexus_addons_p", _G.__g\n' .. s:sub(a, b - 1), "@" .. path))()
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

local g = {vlog = function(fmt, ...) string.format(fmt, ...) end}
_G.__g = g
local frames = {}
local function ctrl(name, x, w, h)
    local c = {x = x, w = w, h = h or 30, visible = 1, name = name, kids = {}, margin = {left = 0, top = 0, right = 0, bottom = 0}}
    c.GetName = function() return c.name end
    c.GetX = function() return c.x end
    c.GetWidth = function() return c.w end
    c.GetHeight = function() return c.h end
    c.GetMargin = function() return c.margin end
    c.GetTextWidth = function() return 130 end
    c.GetChild = function(_, n) return c.kids[n] end
    c.IsVisible = function() return c.visible end
    c.ShowWindow = function(_, v) c.visible = v end
    c.SetPos = function(_, nx, ny) c.x, c.y = nx, ny end
    c.SetGravity, c.SetMargin = function() end, function() end
    return c
end
_G.ui = {
    LEFT = 0,
    TOP = 0,
    GetFrame = function(name) return frames[name] end,
    GetClientInitialWidth = function() return 1920 end
}
_G.AUTO_CAST = function(c) return c end
local function set_width(w)
    frames.inventory.w = w
    frames.inventory.x = 1920 - w - 4
end

load_part("core/00_header.lua", "g.INV_TOOLBAR_ORDER = {", "-- ===== 分類のタブの絵")
load_part("addons/another_warehouse/another_warehouse.lua", "g.AWH_SETTING_SLOTS =", "function Another_warehouse_setting_slot_set(")
load_part("addons/another_inventory/another_inventory.lua", "g.AINV_EQUIP_VIEWS = {", "g.AINV_EQUIP_HIDE =")
load_part("addons/another_inventory/another_inventory.lua", "function Another_inventory_equip_row_measure(",
    "-- 1 つの入れ物の中を、rows の並びへ")
load_part("addons/cc_helper/cc_helper_status.lua", "g.cc_helper_status_cols =", "g.cc_helper_status_cell_h =")
load_part("addons/cc_helper/cc_helper_status.lua", "function Cc_helper_status_space()", "function Cc_helper_status_open()")

frames.inventory = ctrl("inventory", 0, 690, 1000)
frames.accountwarehouse = ctrl("accountwarehouse", 4, 670, 1000)
local inv = frames.inventory
local WIDTHS = {{"狭く", 501}, {"中間", 690}, {"広く", 942}}

print("タイトル帯(ボタン全部)")
inv.kids.title = ctrl("title", 46, 200)
for _, name in ipairs(g.INV_TOOLBAR_ORDER) do
    inv.kids[name] = ctrl(name, 0, name == "job_change_helper_toggle" and 34 or 30)
end
for _, def in ipairs(WIDTHS) do
    set_width(def[2])
    g.inventory_toolbar_layout()
    local prev, ok = 0, true
    for _, name in ipairs(g.INV_TOOLBAR_ORDER) do
        local c = inv.kids[name]
        ok = ok and c.x >= prev
        prev = c.x + c.w
    end
    check(def[1] .. " 重ならずに並ぶ", ok, true)
    check(def[1] .. " 設定ボタン(右から 88、幅 34)に被らない", prev <= def[2] - 122, true)
    local first = inv.kids[g.INV_TOOLBAR_ORDER[1]].x
    check(def[1] .. " 見出しに被らない", inv.kids.title.visible == 0 or first >= 46 + 130, true)
end
check("広くでは見出しを出す", inv.kids.title.visible, 1)
set_width(501)
g.inventory_toolbar_layout()
check("狭くで全部出すと見出しを隠す", inv.kids.title.visible, 0)
for i, name in ipairs(g.INV_TOOLBAR_ORDER) do
    inv.kids[name].visible = i <= 3 and 1 or 0
end
g.inventory_toolbar_layout()
check("狭くでも 3 個なら見出しを出す", inv.kids.title.visible, 1)

print("隣の窓")
for _, def in ipairs(WIDTHS) do
    set_width(def[2])
    -- 幅を変えた直後の古い GetX に引きずられないこと
    inv.x = 0
    check(def[1] .. " インベントリの左端", g.inventory_left(), 1920 - def[2] - 4)
    local f = ctrl("win", 0, 300)
    g.place_beside_inventory(f, 100)
    check(def[1] .. " 300 幅の窓の右端", f.x + 300, 1920 - def[2] - 14)
    local cols = Another_warehouse_setting_cols(inv)
    check(def[1] .. " 出入庫の設定が下限以上", cols >= g.AWH_SETTING_MIN_COLS, true)
    local fit = Cc_helper_status_fit_cols()
    local st = ctrl("status", 0, fit * g.cc_helper_status_cell_w + 20)
    Cc_helper_status_place(st)
    check(def[1] .. " 装備の状態がインベントリに被らない", st.x + st.w <= g.inventory_left(), true)
end
check("広くの装備の状態の列", Cc_helper_status_fit_cols(), 4)
set_width(690)
check("中間の装備の状態の列(今までどおり)", Cc_helper_status_fit_cols(), 7)
inv.margin.right = -570
check("滑り込みの途中(右の余白が負)でも寄りきった位置", g.inventory_left(), 1226)
inv.margin.right = 0

print("装備の枠")
for _, def in ipairs({{"狭く", 475, "compact"}, {"中間", 664, "rows"}, {"広く", 916, "rows"}}) do
    local w = def[2] - g.AINV_EQUIP_TAB_W - 4
    local s, layout = Another_inventory_equip_slot_size(w)
    check(def[1] .. " の並び", layout, def[3])
    local ok = true
    for _, view in pairs(g.AINV_EQUIP_VIEWS) do
        for _, row in ipairs(view[layout]) do
            local slots, fixed = Another_inventory_equip_row_measure(row)
            ok = ok and fixed + slots * (s + g.AINV_EQUIP_GAP) <= w
        end
    end
    check(def[1] .. " 幅に収まる(枠 " .. s .. ")", ok, true)
end
-- 3 段の並びで部位が落ちたり増えたりしていないこと
local function spots(rows)
    local t = {}
    for _, row in ipairs(rows) do
        for _, e in ipairs(row) do
            if type(e) == "string" and e ~= "|" then t[#t + 1] = e end
            if type(e) == "table" then
                if e.set then t[#t + 1] = "set" .. e.set end
                for _, s in ipairs(e.spots or {}) do t[#t + 1] = s end
            end
        end
    end
    table.sort(t)
    return table.concat(t, ",")
end
for key, view in pairs(g.AINV_EQUIP_VIEWS) do
    check(key .. " の部位が 2 段と 3 段で同じ", spots(view.compact) == spots(view.rows), true)
end
check("装備と外見の段の数がそろう", #g.AINV_EQUIP_VIEWS.equip.compact, #g.AINV_EQUIP_VIEWS.look.compact)

print("追従")
-- 名前の綴り違いは実機で「動かない」だけで何も出ないので、定義があることをここで見る
local all = read("addons/another_inventory/another_inventory.lua") ..
                read("addons/another_inventory/another_inventory_category.lua") ..
                read("addons/another_warehouse/another_warehouse.lua") .. read("addons/cc_helper/cc_helper.lua") ..
                read("addons/cc_helper/cc_helper_status.lua") .. read("addons/no_check/no_check.lua") ..
                read("addons/aethergem_manager/aethergem_manager.lua") ..
                read("addons/mini_addons/hair_enchant/window.lua")
local called = 0
for _, name in ipairs(g.INV_WIDTH_FOLLOWERS) do
    check(name .. " が定義されている", all:find("function " .. name .. "()", 1, true) ~= nil, true)
    _G[name] = function() called = called + 1 end
end
_G[g.INV_WIDTH_FOLLOWERS[1]] = function() error("わざと失敗") end
set_width(942)
_nexus_addons_p_INV_SETTING_CHOOSE_WIDTH()
check("1 つ失敗しても残りは呼ぶ", called, #g.INV_WIDTH_FOLLOWERS - 1)
_nexus_addons_p_INV_SETTING_CHOOSE_WIDTH()
check("同じ幅なら呼び直さない", called, #g.INV_WIDTH_FOLLOWERS - 1)

print(failed == 0 and "ALL OK" or (failed .. " 件失敗"))
os.exit(failed == 0 and 0 or 1)
