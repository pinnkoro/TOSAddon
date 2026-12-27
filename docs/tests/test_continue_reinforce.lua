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
local g = assert(loadstring("local g = {}\n" .. src .. "\nreturn g", "@" .. SRC))()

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

-- 補助剤の選び直し。素の欄（slot）と在庫のふりをして、続ける 1 回ぶんの選択を見る
local busy = false
local slots, passed
local function make_slot(guid, mat_type, stock, selected)
    return {
        guid = guid, stock = stock, selected = selected,
        GetUserValue = function(_, k) return k == "MAT_TYPE" and mat_type or guid end,
        GetSelectCount = function(self) return self.selected end,
        GetIcon = function() return {} end
    }
end
local frame = {}
local nodes = {
    reinf_no_msgbox = { IsEnable = function() return busy and 0 or 1 end },
    main_tab = { GetSelectItemIndex = function() return 0 end },
    reforge_tab = { GetSelectItemIndex = function() return 0 end },
    ref_slot = { GetUserIValue = function() return 560 end, GetUserValue = function() return "equip" end },
    reinf_extra_mat_list = {
        GetSlotCount = function() return #slots end,
        GetSlotByIndex = function(_, i) return slots[i + 1] end
    }
}
GET_CHILD_RECURSIVELY = function(_, name) return nodes[name] end
AUTO_CAST = function() end
GetIES = function(o) return o end
TryGetProp = function(_, _, default) return default end
GET_MAX_SUB_REVISION_COUNT = function() return 3 end
GET_MAX_PREMIUM_SUB_REVISION_COUNT = function() return 2 end
GODDESS_MGR_REFORGE_REINFORCE_UPDATE = function(_, selections) passed = selections end
session = { GetInvItemByGuid = function(guid)
    for _, slot in ipairs(slots) do
        if slot.guid == guid then
            return { count = slot.stock, GetObject = function() return {} end }
        end
    end
end }
g.vlog = function() end
local cr = g.continue_reinforce
local function press(name)
    Continue_reinforce_mat_select(nil, {
        GetName = function() return name end,
        GetTopParentFrame = function() return frame end
    })
end

slots = { make_slot("n", "normal", 2, 0) }
cr.selections = { n = 3 }
Continue_reinforce_apply_mats(frame, false, cr.selections)
check("補助剤: 在庫が選択数を下回ったら、ある分だけ使う", passed.n, 2)

slots = { make_slot("n", "normal", 9, 3), make_slot("p", "premium", 9, 2) }
cr.selections = { n = 3, p = 2 }
cr.normal_mat, cr.premium_mat = true, true
busy = true
press("premium")
check("補助剤: 途中で解除しても、もう一方の自動選択は残る", cr.normal_mat, true)
check("補助剤: 途中で解除したら自動選択が外れる", cr.premium_mat, false)
busy = false
Continue_reinforce_apply_mats(frame, false, cr.selections)
check("補助剤: 途中で解除した分は選び直さない（素の欄に残っていても）", passed.p, nil)
check("補助剤: 解除していない方は使い続ける", passed.n, 3)

slots = { make_slot("n", "normal", 9, 0) }
cr.selections = { n = 3 }
cr.normal_mat, cr.premium_mat = true, false
busy = true
press("normal")
check("補助剤: 成功の演出中（素の欄は空）に押しても解除になる", cr.normal_mat, false)
busy = false
Continue_reinforce_apply_mats(frame, false, cr.selections)
check("補助剤: 演出中に解除した分も選び直さない", passed.n, nil)

-- 要求が捨てられると、素は要求時の選択（ここでは premium 2 個）を戻してから知らせてくる
frame.StopUpdateScript = function() end
ui = { GetFrame = function() return frame end }
g.settings = { continue_reinforce = { use = 1 } }
slots = { make_slot("n", "normal", 9, 3), make_slot("p", "premium", 9, 2) }
cr.selections = { n = 3, p = 2 }
cr.normal_mat, cr.premium_mat, cr.is_first = false, true, false
busy = true
press("premium")
busy, passed = false, {}
Continue_reinforce_ON_REJECTED_REFORGE_REINFORCE_EXEC()
check("補助剤: 1 回目の要求が捨てられても、解除した分は戻さない", passed.p, nil)
check("補助剤: 要求が捨てられても、手で選んだ分は残す", passed.n, 3)

slots = { make_slot("n", "normal", 9, 1) }
Continue_reinforce_apply_mats(frame, false)
check("補助剤: 控えを渡さなければ、いまの選択を保つ", passed.n, 1)

-- 止まっているときのボタン。欄に選択が残っていても、もう一度押せば外れる
slots = { make_slot("n", "normal", 9, 3), make_slot("p", "premium", 9, 1) }
cr.selections = {}
cr.normal_mat, cr.premium_mat = true, false
press("normal")
check("補助剤: 止まっているときに押すと解除される", passed.n, nil)
check("補助剤: 解除しても、手で選んだもう一方は残る", passed.p, 1)
slots = { make_slot("n", "normal", 9, 0), make_slot("p", "premium", 9, 1) }
press("normal")
check("補助剤: 外れた状態で押すと最大まで選ぶ", passed.n, 3)

if failed > 0 then
    print(string.format("FAILED: %d 件", failed))
    os.exit(1)
end
print("ALL OK")
