-- Another Inventory の右クリック装備の部位を luajit 上で検査する（ゲーム不要）。
--
-- 使い方（リポジトリルートから）:
--     luajit docs/tests/test_another_inventory_weapon.lua
local PATH = "nexus_addons_p/src/addons/another_inventory/another_inventory.lua"
local f = assert(io.open(PATH, "r"), "読めない（リポジトリルートから実行すること）: " .. PATH)
local src = f:read("*a")
f:close()

local failed = 0
local function check(label, got, want)
    if got == want then
        print(string.format("  ok  %s = %s", label, tostring(got)))
    else
        failed = failed + 1
        print(string.format("  NG  %s: expected %s, got %s", label, tostring(want), tostring(got)))
    end
end

local from = assert(src:find("function Another_inventory_weapon_spot(inv_item)", 1, true))
local to = assert(src:find("-- 部位 1 つ(枠と", from, true))
local equipped, set, held = {}, 1, 2
_G.__g = {vlog = function(fmt, ...) string.format(fmt, ...) end}
_G.GetIES = function(o) return o end
_G.TryGetProp = function(o, k, d) return o[k] == nil and d or o[k] end
_G.item = {GetEquipSpotNum = function(s) return s end}
_G.session = {
    GetEquipItemBySpot = function(s)
        return {GetObject = function()
            return {ClassName = equipped[s] and "Weapon" or "NoWeapon", DefaultEqpSlot = equipped[s]}
        end}
    end
}
_G.IS_NO_EQUIPITEM = function(o) return o.ClassName == "NoWeapon" and 1 or 0 end
_G.Another_inventory_weapon_set_selected = function() return set end
_G.Another_inventory_weapon_set_held = function() return held end
_G.Another_inventory_active = function() return true end
_G.Another_inventory_view_visible = function() return {} end
assert(loadstring("local g = _G.__g\n" .. src:sub(from, to - 1)))()
local function spot(default)
    return Another_inventory_weapon_spot({GetObject = function() return {DefaultEqpSlot = default} end})
end

local SWORD, DAGGER = "RH LH", "LH RH"
-- ここから、手に持っていない側のセットを選んでいるとき(こちらで部位を決める)
check("メインが空の片手剣", spot(SWORD), "RH")
check("メインが空のダガー", spot(DAGGER), "RH")
check("メインが空の盾(右手に持てない)", spot("LH"), "LH")
equipped.RH = SWORD
check("メインが片手剣のときの片手剣(入れ替え)", spot(SWORD), "RH")
check("メインが片手剣のときのダガー", spot(DAGGER), "LH")
equipped.RH = DAGGER
check("メインがダガーのときの片手剣", spot(SWORD), "LH")
check("メインがダガーのときの両手武器", spot("RH"), "RH")
check("メインがダガーのときの盾", spot("LH"), "LH")
set, held = 2, 1
check("セット 2 はセット 1 のメインに左右されない", spot(SWORD), "RH_SUB")
check("セット 2 のメインが空のダガー", spot(DAGGER), "RH_SUB")
equipped.RH_SUB = DAGGER
check("セット 2 のメインが埋まっているダガー", spot(DAGGER), "LH_SUB")
check("セット 2 のメインがダガーのときの片手剣", spot(SWORD), "LH_SUB")

-- 選んだセットを手に持っているときは素に任せる(部位を渡さない)
held = 2
check("手に持っているセット 2 の片手剣は素に任せる", spot(SWORD), nil)
check("手に持っているセット 2 のダガーは素に任せる", spot(DAGGER), nil)
set, held, equipped = 1, 1, {}
check("手に持っているセット 1 の片手剣は素に任せる", spot(SWORD), nil)
held = nil
check("手に持っているセットが分からなければこちらで決める", spot(SWORD), "RH")

if failed > 0 then
    print(string.format("NG: %d 件失敗", failed))
    os.exit(1)
end
print("OK: すべて通過")
