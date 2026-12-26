-- ヘアエンチャント
--
-- **2026-12-25 のパッチで、素の付与ウィンドウに連続付与(반복 부여)が入った。**
-- 新しい素(addon.ipf/high_hairenchant/high_hairenchant.lua)は
--   * HIGH_HAIRENCHANT_START_REPEAT(frame, goals, mode, limit, rankUp) で回し始め、
--   * 結果(HIGH_HAIRENCHANT_SUCEECD_RESULT)ごとに目標・ランクアップ・上限・在庫を見て、
--   * 続けるなら ReserveScript("HIGH_HAIRENCHANT_REPEAT_NEXT(id)", 0.5) で次を撃つ。
-- 停止ボタン(repeatStop)・応答が返らないときの打ち切り(ui.ipf/uiscp/enchantchip.lua の
-- HAIRENCHANT_REQUEST_TIMEOUT)まで素が持っている。
--
-- 以前のこちらの実装は、素の 1 回付与(旧 HIGH_HAIRENCHANT_OK_BTN)を自前の更新スクリプトで
-- 回していたが、その素の関数も、回数表示(SET_REPEAT_COUNT_TEXT)も、演出の終わりの合図
-- (_HIGH_HAIRENCHANT_SUCCESS)も消えた。自前のループを作り直すと素の連続付与と二重に
-- 動きうるので、**回すのは素に任せ、こちらは「何で止めるか」を渡す側に回る**
-- (素の機能の上に足す)。こちらにしか無いものは次の 4 つで、どれも素の流れの上に乗せる:
--   * 希望オプションを何個でもチェックできる(素の設定窓は 3 つまで + 下限値の入力が要る)
--     → 素の goals に {name = クラス名, minimum = 1} を並べ、mode = "OR" で渡す
--   * 目標ランク(「A まで回す」)       → 素の rankUp を立てて渡し、結果の isRankUp を差し替える
--   * 演出を待たずに実行(素の 0.5 秒待ちを飛ばす) → 結果を受けた直後に次を撃ち、
--     素が予約した 0.5 秒後の REPEAT_NEXT を 1 回ぶん空振りさせる
--   * プリセット・ヘアアクセを乗せたら自動で開く
-- 実装は run.lua。

-- 回している連続付与の控え。**ファイル直下の local にしないこと**(mini_addons の
-- バンドルは local 200 個の上限がある)。素の連続付与は素の local(activeRepeat)なので
-- 外からは読めず、id(素の frame の UserValue "RepeatId")で「こちらが始めた回か」を見分ける。
--   id          … 素の RepeatId。素の設定窓から始めた回には何もしないための照合に使う
--   rank_goal   … 目標ランク("D"〜"A")。nil なら指定なし
--   rank_up     … 「ランクアップ時に停止」(こちらの窓のチェック)
--   fast        … 演出を待たずに実行
--   goals       … 渡した希望オプションの数(ログ用)
g.hair_enchant_run = nil
-- 「演出を待たずに実行」で先に撃ったぶん、素が予約した REPEAT_NEXT を空振りさせる回数(id ごと)
g.hair_enchant_skip_next = {}

-- リピート回数の上限。**素の入力欄と同じ値に揃えてある**
-- (新しい素の hairenchant_option.lua の reset_options が repeatCnt に
--  SetMaxNumber(math.min(stock, 9999)) を掛けている)
local HAIR_ENCHANT_REPEAT_MAX = 9999

-- 希望オプションのスクロール枠より下に置くもの(「演出を待たずに実行」と
-- 「ランクアップ時に停止」の 2 行 + 目標ランク / リピート回数の行 + 窓の下余白)の高さ。
-- 枠の高さを画面から逆算するのに使うので、下の行を増減したらここも合わせること
local HAIR_ENCHANT_BOTTOM_HEIGHT = 137

-- ランクの並び。素の shared_enchant_special_option.get_item_rank が返すのは
-- EnchantItemRank(0~3) を写した文字列 "D"/"C"/"B"/"A" なので、そのまま比較しても
-- 上下は分からない。「指定したランクへ届いたか」を見るために順序を持つ
local hair_enchant_rank_order = {"D", "C", "B", "A"}

local function hair_enchant_rank_index(rank)
    for i, name in ipairs(hair_enchant_rank_order) do
        if name == rank then
            return i
        end
    end
    return nil
end

local function get_current_enchant_item_grade_and_rank()
    local hairenchant = ui.GetFrame("high_hairenchant")
    if hairenchant == nil then
        return
    end
    local enchantGuid = hairenchant:GetUserValue("Enchant")
    local itemIES = hairenchant:GetUserValue("itemIES")
    if enchantGuid == "None" or itemIES == "None" then
        return
    end
    local item = session.GetInvItemByGuid(itemIES)
    local enchant_item = session.GetInvItemByGuid(enchantGuid)
    if enchant_item == nil or item == nil then
        return
    end
    enchant_item = GetIES(enchant_item:GetObject())
    item = GetIES(item:GetObject())
    local item_grade = shared_enchant_special_option.get_enchant_item_grade(enchant_item)
    local item_rank = shared_enchant_special_option.get_item_rank(item)
    return item_grade, item_rank
end

-- 実体は下。ローカルのまま前方宣言しておく。グローバルにすると本家や他アドオンと
-- 名前で衝突しうる
local hair_enchant_build_reroll_body
local hair_enchant_open_advanced
local hair_enchant_presets
-- 実体は hair_enchant_build_reroll_body の中(ドロップリストの項目から呼ぶ版と
-- 組み立てから呼ぶ版を分けるため)
local hair_enchant_apply_rank_until

-- プリセットを読み込んだ後、手で設定を変えたか。**変えていればプリセットの
-- 入れ直しをしない。** 入れ直しは「低いランクで落ちたチェックを、上のランクへ
-- 替えたときに戻す」ためのものなので、手で変えた内容まで保存値へ巻き戻すのは行き過ぎ
-- (ランクアップやスクロールのスタック切り替えでも入れ直しは走る)
local hair_enchant_preset_dirty = false

-- 組み立て中の SelectItem など、利用者の操作でない経路から印が立つのを抑えるための札
local hair_enchant_suppress_dirty = false

local function hair_enchant_mark_dirty()
    if hair_enchant_suppress_dirty then
        return
    end
    hair_enchant_preset_dirty = true
end

-- 「今の中身は何を元に組んだか」の印。ヘアアクセや魔法付与スクロールを差し替えると
-- 選べるオプションもランクも変わるので、これが変わったら組み直す
local function hair_enchant_build_signature(item_grade, item_rank)
    local high_hairenchant = ui.GetFrame("high_hairenchant")
    if high_hairenchant == nil then
        return nil
    end
    return string.format("%s/%s/%s/%s", high_hairenchant:GetUserValue("itemIES"),
        high_hairenchant:GetUserValue("Enchant"), tostring(item_grade), tostring(item_rank))
end

-- 組んだときと今とで対象が変わっていたら組み直す。変わっていなければ何もしない。
-- 連続付与中のランクアップと、窓を開いたまま装備を入れ替えたときの両方から通る
local function hair_enchant_refresh_if_changed(reroll_option)
    if reroll_option == nil then
        return false
    end
    local item_grade, item_rank = get_current_enchant_item_grade_and_rank()
    if item_grade == nil or item_rank == nil then
        -- スロットが空(入れ替えの途中など)。この状態では組みようがないので触らない。
        -- 次の品が入れば印が変わるので、そこで組み直される
        return false
    end
    local sig = hair_enchant_build_signature(item_grade, item_rank)
    if sig == nil or sig == reroll_option:GetUserValue("BUILD_SIG") then
        return false
    end
    core_g.vlog("mini_addons: ヘアエンチャント 対象が変わったので組み直す(%s → %s)",
        tostring(reroll_option:GetUserValue("BUILD_SIG")), tostring(sig))
    -- **プリセットを選んでいるなら、保存内容から入れ直す。**
    -- 低いランクのアクセで読み込むと、そのランクで出ないオプションは g.need_options から
    -- 落ちる。そのまま組み直すと「落ちた後の状態」が元になるので、ランクの高いアクセに
    -- 替えても抜けたチェックが戻らない(実際にそうなった)。保存内容が真なので、
    -- 対象が変わるたびにそこから入れ直す
    local presets = hair_enchant_presets()
    local preset = presets[tonumber(reroll_option:GetUserValue("PRESET_SEL")) or 0]
    if preset ~= nil and not hair_enchant_preset_dirty then
        core_g.vlog("mini_addons: ヘアエンチャント プリセット「%s」を新しい対象に合わせて入れ直す",
            tostring(preset.name))
        -- 自動の入れ直しなのでリピート回数は今の値のまま(false)
        Mini_addons_hair_enchant_preset_load(false)
        return true
    end
    if preset ~= nil then
        -- 読み込んだ後に手で変えている。保存値へ巻き戻さず、今の内容のまま組み直す
        core_g.vlog("mini_addons: ヘアエンチャント プリセット「%s」は読込後に手で変えられているので入れ直さない",
            tostring(preset.name))
    end
    hair_enchant_build_reroll_body(reroll_option, item_grade, item_rank)
    return true
end

-- 自前の窓が開いている間だけ回して、対象の入れ替えに追随する。素の側には
-- 「差し替わった」を知らせてくれる仕組みが無く、差し替えの経路も複数
-- (ドロップ / 右クリック / スロットの右クリックで外す)あるため、
-- それぞれにフックを掛けるより印を見て比べる方が漏れがない。
-- 比較だけなので、変化が無いときは何も出さない(ログを流さないこと)
function Mini_addons_hair_enchant_watch(frame)
    if frame == nil then
        frame = ui.GetFrame(addon_name_lower .. "reroll_option")
    end
    if frame == nil then
        return 0
    end
    hair_enchant_refresh_if_changed(frame)
    return 1
end

-- 素が連続付与を回している最中か。**素の HIGH_HAIRENCHANT_IS_REPEATING が正**
-- (新しい素の high_hairenchant.lua。素の local activeRepeat を見る)。
-- 素に無い土台(パッチ前のクライアント)では回していない扱いにする
local function hair_enchant_vanilla_repeating()
    if type(HIGH_HAIRENCHANT_IS_REPEATING) ~= "function" then
        return false
    end
    return HIGH_HAIRENCHANT_IS_REPEATING() == true
end

-- 自前の窓を畳む(素の窓や設定には触らない)。機能 OFF になったときや、
-- 「高度な設定」ボタンをもう一度押したときに使う。
-- **素の連続付与は止めない。** 回しているのは素なので、止めるのは素の「반복 중지」
-- (repeatStop)ボタンの役目。こちらが渡した停止条件(g.hair_enchant_run)は窓が無くても
-- 効き続ける(run.lua の結果フックは窓を見ない)
local function hair_enchant_close_advanced()
    local stale = ui.GetFrame(addon_name_lower .. "reroll_option")
    if stale == nil then
        return false
    end
    ui.DestroyFrame(stale:GetName())
    return true
end

-- 素の付与ウィンドウが閉じた(新しい素の HIGH_HAIRENCHANT_CLOSE_BTN(frame)。
-- 素はここで activeRepeat = nil にして連続付与を捨てる)。自前の窓も畳み、控えも捨てる
function Mini_addons_HIGH_HAIRENCHANT_CLOSE_BTN(my_frame, my_msg)
    if g.hair_enchant_run ~= nil then
        core_g.vlog("mini_addons: ヘアエンチャント 素の窓が閉じたので連続付与の控え(id=%s)を捨てる",
            tostring(g.hair_enchant_run.id))
        g.hair_enchant_run = nil
    end
    if hair_enchant_close_advanced() then
        core_g.vlog("mini_addons: ヘアエンチャント 素の窓が閉じたので高度な設定を畳んだ")
    end
end

-- × ボタン。**自前の窓だけ畳む**(素の連続付与は止めない。理由は hair_enchant_close_advanced)
function Mini_addons_hair_enchant_adv_close(parent, ctrl)
    hair_enchant_close_advanced()
end

-- 「高度な設定」ボタン。素の「반복 부여 설정」(hairenchant_option)とは別物。
-- 押すたびに自前の窓を開く / 畳むのトグル
function Mini_addons_hair_enchant_adv_btn(parent, ctrl)
    if g.settings.hair_enchant == 0 then
        core_g.vlog("mini_addons: ヘアエンチャント 機能 OFF なので高度な設定は開かない(自前の窓=%s)",
            hair_enchant_close_advanced() and "残っていたので畳んだ" or "無し")
        return
    end
    if hair_enchant_close_advanced() then
        core_g.vlog("mini_addons: ヘアエンチャント 高度な設定を畳んだ(もう一度押された)")
        return
    end
    hair_enchant_open_advanced()
end
