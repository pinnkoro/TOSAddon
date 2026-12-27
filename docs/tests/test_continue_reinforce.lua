-- continue_reinforce の「1 回終わったあと止めるか続けるか」を luajit 上で検査する（ゲーム不要）。
--
-- ここが壊れると、目標を超えて強化を続ける / 目標の手前で止まる、という形で出る。
-- 前者は材料が戻らないので、判定だけは機械で固定しておく。
--
-- 使い方（リポジトリルートから）:
--     luajit docs/tests/test_continue_reinforce.lua

local SRC = "nexus_addons_p/src/addons/continue_reinforce/continue_reinforce.lua"

local f = assert(io.open(SRC, "r"), "読めない（リポジトリルートから実行すること）: " .. SRC)
local src = f:read("*a")
f:close()
assert(loadstring("local g = {}\n" .. src, "@" .. SRC))()

local failed = 0
local function check(name, got, want)
    if got == want then
        print("ok   " .. name)
    else
        failed = failed + 1
        print(string.format("FAIL %s: got=%s want=%s", name, tostring(got), tostring(want)))
    end
end

-- 引数: result, lv, target_lv, ready, rf_count, count
local reason = Continue_reinforce_stop_reason

-- 目標なし（今までの動き）
check("目標なし: 成功で止まる", reason("SUCCESS", 15, 0, true, 0, 0), "success")
check("目標なし: 失敗は続ける", reason("FAILED", 14, 0, true, 0, 0), nil)
check("目標なし: 強化値が読めなくても失敗は続ける", reason("FAILED", nil, 0, true, 0, 0), nil)
check("目標なし: 材料切れ", reason("FAILED", 14, 0, false, 0, 0), "not_ready")
check("目標なし: 残り 2 回なら続ける", reason("FAILED", 14, 0, true, 5, 2), nil)
check("目標なし: 最後の 1 回で止まる", reason("FAILED", 14, 0, true, 5, 1), "limit")

-- 目標あり
check("目標: 手前の成功は続ける", reason("SUCCESS", 15, 20, true, 0, 0), nil)
check("目標: 手前の失敗は続ける", reason("FAILED", 15, 20, true, 0, 0), nil)
check("目標: ちょうどで止まる", reason("SUCCESS", 20, 20, true, 0, 0), "target")
check("目標: 最初から超えていれば失敗でも止まる", reason("FAILED", 21, 20, true, 0, 0), "target")
check("目標: 強化値が読めなければ止まる", reason("SUCCESS", nil, 20, true, 0, 0), "lv_unknown")
check("目標: 材料切れ・上限で止まる", reason("SUCCESS", 15, 20, false, 0, 0), "not_ready")
check("目標: 成功の回も回数制限に数える", reason("SUCCESS", 15, 20, true, 3, 1), "limit")
check("目標: 最後の 1 回で届いたら target", reason("SUCCESS", 20, 20, true, 3, 1), "target")

if failed > 0 then
    print(string.format("FAILED: %d 件", failed))
    os.exit(1)
end
print("ALL OK")
