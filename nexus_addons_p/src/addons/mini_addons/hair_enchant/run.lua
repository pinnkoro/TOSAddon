-- 連続付与。**回すのは素の連続付与**(新しい素の high_hairenchant.lua の
-- HIGH_HAIRENCHANT_START_REPEAT 〜 HIGH_HAIRENCHANT_REPEAT_NEXT)。こちらは
--   * 付与ボタンの押下で、自前の窓の設定を素の goals / limit に組み直して渡す
--   * 結果(HIGH_HAIRENCHANT_SUCEECD_RESULT)の isRankUp を、目標ランクと
--     「ランクアップ時に停止」に合わせて差し替える
--   * 「演出を待たずに実行」なら結果を受けた直後に次を撃ち、素が 0.5 秒後に予約した
--     REPEAT_NEXT を 1 回ぶん空振りさせる
-- だけを行う。理由は core.lua の冒頭。

-- ALL ボタン。手持ちの魔法付与スクロールの数をリピート回数へ入れる。
-- 窓を開いたときの初期値は 0(＝1 回)なので、全部使うのはここを押したときだけ
function Mini_addons_hair_enchant_repeat_all(parent, ctrl)
    local reroll_option = ui.GetFrame(addon_name_lower .. "reroll_option")
    local high_hairenchant = ui.GetFrame("high_hairenchant")
    if reroll_option == nil or high_hairenchant == nil then
        return
    end
    local repeat_count = GET_CHILD_RECURSIVELY(reroll_option, "repeat_count")
    if repeat_count == nil then
        return
    end
    -- 新しい素はスタックをまたいで数える(enchantchip.lua の HAIRENCHANT_SCROLL_STOCK。
    -- 同じ種類で使えるものを全部足し、"EnchantScrollCount" にも入れる)。
    -- 素の連続付与もこの数を上限に見るので、同じものを使う
    local count = 0
    if type(HAIRENCHANT_SCROLL_STOCK) == "function" then
        count = HAIRENCHANT_SCROLL_STOCK(high_hairenchant) or 0
    else
        local scroll = session.GetInvItemByGuid(high_hairenchant:GetUserValue("Enchant"))
        count = (scroll ~= nil and scroll.count) or 0
    end
    if count < 1 then
        count = 1
    end
    if count > HAIR_ENCHANT_REPEAT_MAX then
        count = HAIR_ENCHANT_REPEAT_MAX
    end
    repeat_count:SetText(tostring(count))
    core_g.vlog("mini_addons: ヘアエンチャント ALL でリピート回数に手持ちのスクロール数 %d を入れた", count)
end

-- 自前の窓の設定を、素の HIGH_HAIRENCHANT_START_REPEAT へ渡す形に組む。
-- 戻り値: goals, limit, rank_goal, rank_up, fast
--   goals … {name = enchant_special_option のクラス名, minimum = 1} の配列。
--           素の matches_goal は「名前が一致し、値が minimum 以上」で当たりとするので、
--           minimum = 1 で「値を問わずそのオプションが付いたら」になる(以前のこちらの判定と同じ)。
--           ALLSKILL は素が "ALLSKILL_<職業>" も当たりにする(goal.name == "ALLSKILL" の分岐)
local function hair_enchant_collect_settings(reroll_option, stock)
    -- **回し始める前に画面を写し直す。** チェックのイベントで届く ctrl は当てにならない
    -- (理由は window.lua の g.hair_enchant_sync_from_screen)
    g.hair_enchant_sync_from_screen()
    local rank_goal = reroll_option:GetUserValue("RANK_UNTIL")
    if hair_enchant_rank_index(rank_goal) == nil then
        rank_goal = nil
    end
    local goals = {}
    local has_allskill = false
    -- 目標ランクを指定しているときは希望オプションで止めない(窓でもチェックを灰色にしてある)
    if rank_goal == nil then
        local names = {}
        for option_name, value in pairs(g.need_options or {}) do
            local class_name = (g.hair_enchant_option_classes or {})[option_name]
            if value.is_check == 1 and class_name ~= nil then
                table.insert(names, class_name)
            end
        end
        table.sort(names) -- 素の表示(goalName1..3)の並びを毎回同じにする
        for _, class_name in ipairs(names) do
            table.insert(goals, {name = class_name, minimum = 1})
            if class_name == "ALLSKILL" then
                has_allskill = true
            end
        end
        -- **以前のこちらの挙動を引き継ぐ**: 希望オプションを 1 つでも選んでいれば、
        -- 全スキル系(ALLSKILL_<職業>)はチェックの有無に関わらず止める(本家由来)。
        -- 素の goals に足しておけば素が同じ判定をする
        if #goals > 0 and not has_allskill then
            table.insert(goals, {name = "ALLSKILL", minimum = 1})
        end
    end
    local repeat_count = GET_CHILD_RECURSIVELY(reroll_option, "repeat_count")
    local limit = repeat_count ~= nil and tonumber(repeat_count:GetText()) or nil
    -- **空欄を放置しないこと。** 空欄は入力欄にも 0 を書き戻し、0 以下は「1 回だけ」にする
    -- (素の START_REPEAT は limit < 1 を受け付けず、黙って何もしない)
    if limit == nil then
        if repeat_count ~= nil then
            repeat_count:SetText("0")
        end
        core_g.vlog("mini_addons: ヘアエンチャント リピート回数が空だったので 0(＝1 回)を入れた")
        limit = 1
    end
    limit = math.floor(limit)
    if limit < 1 then
        limit = 1
    end
    if limit > HAIR_ENCHANT_REPEAT_MAX then
        limit = HAIR_ENCHANT_REPEAT_MAX
    end
    -- 素の START_REPEAT は limit > 手持ち だと黙って何もしない。押しても何も起きないのは
    -- 分かりにくいので、手持ちの数へ丸めて知らせる
    if limit > stock then
        core_g.vlog("mini_addons: ヘアエンチャント リピート回数 %d が手持ち %d を超えるので丸めた", limit, stock)
        ui.SysMsg(string.format(g.lang == "Japanese" and
                                    "リピート回数を手持ちの魔法付与スクロールの数(%d)に合わせました" or
                                    "Repeat count reduced to the number of scrolls you have (%d)", stock))
        limit = stock
    end
    local rank_up = reroll_option:GetUserValue("RANK_UP_STOP") == "yes" and rank_goal == nil
    local fast = reroll_option:GetUserValue("FAST") == "yes"
    return goals, limit, rank_goal, rank_up, fast
end

-- 素の「마법 부여」ボタン(新しい素の HIGH_HAIRENCHANT_SEND_BTN(frame, ctrl) は 1 回だけ付与する)。
-- **自前の窓を開いている間だけ、連続付与の開始ボタンとして働かせる**(以前の仕様と同じ)。
-- 窓が無い / 機能 OFF なら素へそのまま流す。
-- 置換方式(g.setup_hook)で掛けること。イベント方式の bool=false だと、mini_addons を OFF に
-- したとき購読だけ外れてラッパが残り、素の付与ボタンが誰も呼ばない no-op になる
-- (COMMON_SKILL_ENCHANT_DO と同じ理由。lifecycle/init.lua)。
-- 回している間は素が send_ok を隠して repeatStop を出す(HIGH_HAIRENCHANT_UPDATE_BUTTONS)ので、
-- 「停止」はこちらで受けなくてよい
function Mini_addons_HIGH_HAIRENCHANT_SEND_BTN(frame, ctrl, ...)
    local origin = g.FUNCS["HIGH_HAIRENCHANT_SEND_BTN"]
    local reroll_option = ui.GetFrame(addon_name_lower .. "reroll_option")
    if g.settings.hair_enchant ~= 1 or reroll_option == nil or reroll_option:IsVisible() == 0 then
        if g.settings.hair_enchant == 1 then
            core_g.vlog("mini_addons: ヘアエンチャント 高度な設定を開いていないので素のまま 1 回だけ実行する")
        end
        return origin(frame, ctrl, ...)
    end
    local high_hairenchant = ui.GetFrame("high_hairenchant")
    if type(HIGH_HAIRENCHANT_START_REPEAT) ~= "function" or type(HAIRENCHANT_SCROLL_STOCK) ~= "function" then
        -- 素の連続付与が無い土台。自前のループは持たないので 1 回だけにする
        if not g.hair_enchant_no_repeat_logged then
            g.hair_enchant_no_repeat_logged = true
            core_g.vlog(
                "{#FF6347}mini_addons: ヘアエンチャント 素に HIGH_HAIRENCHANT_START_REPEAT が無いので連続付与できない(1 回だけ実行する){/}")
        end
        return origin(frame, ctrl, ...)
    end
    if high_hairenchant:GetUserIValue("EnchantPending") == 1 or HIGH_HAIRENCHANT_IS_REPEATING() then
        core_g.vlog("mini_addons: ヘアエンチャント 付与の結果待ち / 連続付与中なので開始しない")
        return
    end
    local stock = HAIRENCHANT_SCROLL_STOCK(high_hairenchant) or 0
    if stock <= 0 or high_hairenchant:GetUserValue("itemIES") == "None" then
        -- 在庫切れ / 対象なしの案内は素が出す(HAIRENCHANT_REQUEST → NO_SCROLL など)
        core_g.vlog("mini_addons: ヘアエンチャント 連続付与を始められない(スクロール %d / 対象=%s)。素へ渡す",
            stock, high_hairenchant:GetUserValue("itemIES"))
        return origin(frame, ctrl, ...)
    end
    local goals, limit, rank_goal, rank_up, fast = hair_enchant_collect_settings(reroll_option, stock)
    -- 素の START_REPEAT は RepeatId + 1 を今回の id にする。REPEAT_NEXT はその中から
    -- 同期で 1 回目を撃つので、控えは呼ぶ前に入れておく
    local id = high_hairenchant:GetUserIValue("RepeatId") + 1
    g.hair_enchant_run = {
        id = id,
        rank_goal = rank_goal,
        rank_up = rank_up,
        fast = fast,
        goals = #goals,
        done = 0,
        fast_logged = false
    }
    g.hair_enchant_skip_next[id] = nil
    core_g.vlog(
        "mini_addons: ヘアエンチャント 開始(id=%d / 希望オプション %d 件 / 目標ランク=%s / ランクアップ時に停止=%s / 演出を待たずに実行=%s / 上限 %d 回 / 手持ち %d)",
        id, #goals, tostring(rank_goal or "指定なし"), rank_up and "ON" or "OFF", fast and "ON" or "OFF", limit, stock)
    -- rankUp は常に true で渡す。素は「目標なし かつ rankUp なし」を受け付けないので、
    -- 回数だけで止める使い方(以前から可能)を通すために立てておき、実際にランクで
    -- 止めるかは結果のフック(下)で isRankUp を差し替えて決める
    HIGH_HAIRENCHANT_START_REPEAT(high_hairenchant, goals, "OR", limit, true)
    if high_hairenchant:GetUserIValue("RepeatId") ~= id then
        core_g.vlog("{#FF6347}mini_addons: ヘアエンチャント 素が連続付与を始めなかった(id=%d / RepeatId=%d){/}", id,
            high_hairenchant:GetUserIValue("RepeatId"))
        g.hair_enchant_run = nil
    end
end

-- こちらが始めた回を回している最中なら、その控えを返す
local function hair_enchant_my_run(frame)
    local run = g.hair_enchant_run
    if run == nil or frame == nil then
        return nil
    end
    if not hair_enchant_vanilla_repeating() or frame:GetUserIValue("RepeatId") ~= run.id then
        return nil
    end
    return run
end

-- 素の結果(新しい素の HIGH_HAIRENCHANT_SUCEECD_RESULT(optionList, valueList, isRankUp))。
-- 置換方式。**素は必ず呼ぶ**(停止判定・表示・次の予約は全部素)。こちらは
--   (1) 呼ぶ前に isRankUp を差し替える … 目標ランク / ランクアップ時に停止
--   (2) 呼んだ後に「演出を待たずに実行」なら次を撃つ
-- アイテムの実データ(ランク)は、この前に呼ばれる HIGH_HAIRENCHANT_SUCEECD →
-- HAIRENCHANT_RECEIVE_ITEM の時点で新しくなっている(素がそこで結果を描いている)
function Mini_addons_HIGH_HAIRENCHANT_SUCEECD_RESULT(optionList, valueList, isRankUp, ...)
    local origin = g.FUNCS["HIGH_HAIRENCHANT_SUCEECD_RESULT"]
    local frame = ui.GetFrame("high_hairenchant")
    local run = nil
    if g.settings.hair_enchant == 1 then
        run = hair_enchant_my_run(frame)
    end
    -- 素が受け付ける結果か(素は EnchantPending と EnchantResultReady が両方立っていないと捨てる)
    if run ~= nil and (frame:GetUserIValue("EnchantPending") ~= 1 or frame:GetUserIValue("EnchantResultReady") ~= 1) then
        run = nil
    end
    local pass = isRankUp
    if run ~= nil then
        run.done = run.done + 1
        local _, item_rank = get_current_enchant_item_grade_and_rank()
        if run.rank_goal ~= nil then
            local now_index = hair_enchant_rank_index(item_rank)
            local goal_index = hair_enchant_rank_index(run.rank_goal)
            pass = (now_index ~= nil and goal_index ~= nil and now_index >= goal_index) and 1 or 0
        elseif run.rank_up then
            pass = isRankUp
        else
            pass = 0
        end
        if isRankUp == 1 or pass ~= isRankUp then
            core_g.vlog(
                "mini_addons: ヘアエンチャント %d 回目の結果 ランクアップ=%s 今のランク=%s → 素へは isRankUp=%s で渡す(目標ランク=%s / ランクアップ時に停止=%s)",
                run.done, tostring(isRankUp), tostring(item_rank), tostring(pass), tostring(run.rank_goal or "指定なし"),
                run.rank_up and "ON" or "OFF")
        end
    end
    local results = {origin(optionList, valueList, pass, ...)}
    if run ~= nil then
        if not hair_enchant_my_run(frame) then
            -- 素が止めた(目標到達 / ランク / 上限 / 在庫切れ / 停止ボタン)。理由は素の statusText に出ている
            core_g.vlog("mini_addons: ヘアエンチャント 素が連続付与を止めた(id=%d / %d 回実施 / 結果=%s)", run.id,
                run.done, tostring(optionList))
            g.hair_enchant_run = nil
            g.hair_enchant_skip_next[run.id] = nil
        elseif run.fast and frame:GetUserIValue("EnchantPending") ~= 1 then
            -- 素は今 ReserveScript("HIGH_HAIRENCHANT_REPEAT_NEXT(id)", 0.5) を予約した
            -- (止めない分岐でだけ予約する)。それを待たずにここで撃ち、予約の方は
            -- 下の REPEAT_NEXT フックで 1 回ぶん空振りさせる。**数で持つこと**:
            -- 次の結果が 0.5 秒以内に返ると、空振りさせたい予約が 2 本以上溜まる
            g.hair_enchant_skip_next[run.id] = (g.hair_enchant_skip_next[run.id] or 0) + 1
            if not run.fast_logged then
                run.fast_logged = true
                core_g.vlog("mini_addons: ヘアエンチャント 演出を待たずに次を撃つ(id=%d。以降の回はログを省く)", run.id)
            end
            g.FUNCS["HIGH_HAIRENCHANT_REPEAT_NEXT"](run.id)
        end
    end
    return table.unpack(results)
end

-- 素の「次を撃つ」(新しい素の HIGH_HAIRENCHANT_REPEAT_NEXT(id)。結果を受けた素が
-- ReserveScript で 0.5 秒後に呼ぶ)。置換方式。
-- 「演出を待たずに実行」で既に撃った分だけ空振りさせ、それ以外は素をそのまま呼ぶ。
-- **機能 OFF でも空振りの数は守ること。** 回している最中に OFF にされたとき、
-- 先に撃った分の予約まで素へ通すと 1 回の結果に 2 発撃つことになる
-- (素は EnchantPending 中の要求を HAIRENCHANT_REQUEST で弾き、REQUEST_FAILED で止める)
function Mini_addons_HIGH_HAIRENCHANT_REPEAT_NEXT(id, ...)
    local skip = g.hair_enchant_skip_next[id]
    if skip ~= nil and skip > 0 then
        g.hair_enchant_skip_next[id] = skip - 1
        return
    end
    return g.FUNCS["HIGH_HAIRENCHANT_REPEAT_NEXT"](id, ...)
end
