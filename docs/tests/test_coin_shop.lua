-- mini_addons の交換ショップの回数フックを luajit 上で検査する（ゲーム不要）。
--
-- 素の EARTHTOWERSHOP_CHANGECOUNT は、このフックの戻り値で必要数を計算してから
-- 画面の交換回数を合わせる。戻り値を落とすと計算で落ち、押しても表示が変わらない。
--
-- 使い方（リポジトリルートから）:
--     luajit docs/tests/test_coin_shop.lua
local SRC = "nexus_addons_p/src/addons/mini_addons/misc/coin_shop.lua"
local f = assert(io.open(SRC, "r"), "読めない（リポジトリルートから実行すること）: " .. SRC)
local source = f:read("*a")
f:close()

_G.GetClass = function() return {NeedProperty = "None", AccountNeedProperty = "None"} end
_G.TryGetProp = function(obj, prop, default) return obj[prop] or default end
_G.GET_CHILD_RECURSIVELY = function(row, name) return name == "itemcount" and row.edit or nil end

_G.__mini_g = {settings = {}, FUNCS = {}}
_G.__core_g = {vlog = function(fmt, ...) string.format(fmt, ...) end}
assert(loadstring("local g, core_g = _G.__mini_g, _G.__core_g\n" .. source, "@" .. SRC))()
local g = _G.__mini_g

local failed = 0
local function check(label, got, want)
    if got == want then
        print(string.format("  ok  %s = %s", label, tostring(got)))
    else
        failed = failed + 1
        print(string.format("  NG  %s: expected %s, got %s", label, tostring(want), tostring(got)))
    end
end

local function new_row(count, ledger)
    local edit = {text = tostring(count)}
    function edit:GetText() return self.text end
    function edit:SetText(v) self.text = tostring(v) end
    return {
        edit = edit,
        GetName = function() return "ROW" end,
        GetChild = function(_, name) return ledger and name == "ledgerMaterialsTitle" and {} or nil end
    }
end

local origin_calls = 0
g.FUNCS["EARTHTOWERSHOP_CHANGECOUNT_NUM_CHANGE"] = function(row, change)
    origin_calls = origin_calls + 1
    local count = math.min(tonumber(row.edit:GetText()) + change, 9999)
    row.edit:SetText(count)
    return count
end
local hook = Mini_addons_EARTHTOWERSHOP_CHANGECOUNT_NUM_CHANGE

for _, case in ipairs({{"OFF・新画面", 0, true}, {"OFF・旧画面", 0, false}, {"ON・新画面", 1, true}}) do
    print("[" .. case[1] .. "] 素を呼び、その戻り値を返す")
    g.settings.coin_count = case[2]
    origin_calls = 0
    local row = new_row(1, case[3])
    check("+ の戻り値", hook(row, 1), 2)
    check("- の戻り値", hook(row, -1), 1)
    check("素を呼んだ回数", origin_calls, 2)
    check("9999 で止まる", hook(new_row(9999, case[3]), 1), 9999)
end

print("[ON・旧画面] 上限を 99999 まで広げる")
g.settings.coin_count = 1
origin_calls = 0
local row = new_row(9999, false)
check("9999 を超えられる", hook(row, 1), 10000)
check("入力欄", row.edit:GetText(), "10000")
check("99999 で止まる", hook(new_row(99999, false), 1), 99999)
check("素を呼ばない", origin_calls, 0)

if failed > 0 then
    print(string.format("FAILED: %d", failed))
    os.exit(1)
end
print("ALL OK")
