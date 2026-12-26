-- 特性をスキル順に並べる(設定 ability_sort)
--
-- 素の SKILLABILITY_FILL_ABILITY_GB は特性の一覧を table.sort に通すが、その比較関数
-- (2026-12-25 のパッチ後は local の SKILLABILITY_SORT_ABILITY_ENTRIES)は
-- 「DEFAULT_ABIL を末尾へ回す」だけで、ActiveGroup を比べる行には到達しない
-- (両方が同じ真偽値なら先に false を返して抜ける)。結果は「クラス定義の順を不安定ソートに
-- 通したもの」で、左のスキル欄の並びとは無関係になる。
--
-- ここでは**素をそのまま呼んで行を作らせ、出来た行を SetPos で並べ直すだけ**にする
-- (素の関数を書き写さない: CLAUDE.md)。名前一覧のフックでは素の sort に通されて
-- 並びを制御できないので、行が出来た後に触る。
--
-- 2026-12-25 のパッチで特性欄が作り直された(addon.ipf/skillability/skillability.lua):
--   * 「スキルごと(選んだスキルに紐付く特性 + 末尾に共通の見出しと共通特性)」と
--     「全特性」の 2 つの表示になった(ability_gb の UserValue ShowAllTraits)。
--     スキルごとの表示は 1 つのスキルの分しか出ないので並べ替える意味が無く、素のまま置く。
--   * 行は高さがまちまちのカードになり、LIST_PAD から ROW_GAP の間隔で積まれる
--     (local の SKILLABILITY_ADD_ABILITY_ROWS)。並べ直しも同じ間隔で積み直す。
--   * ActiveGroup の括弧枠(旧 SKILLABILITY_MAKE_GROUP_BY_ACTIVE_GROUP)は無くなった。
--     描き直しは要らない。同じ組を隣り合わせにする規則は、見て分かりやすいので残す。
--
-- 並びの規則:
--   1. スキルに紐付かない特性(職業共通の強化など)   … 先頭
--   2. スキルに紐付く特性 … 対応するスキルの表示順。同じスキルの中は素の並びを保つ
--   3. DEFAULT_ABIL                                    … 末尾(素と同じ)
-- 特性とスキルの対応は特性クラスの SkillCategory(`;` 区切りのスキル名)。素の
-- SKILLABILITY_IS_LINKED_ABILITY も同じ列を使っている。複数のスキルに紐付く特性は
-- 一番早いスキルの位置に置く。

-- 並びの決め方(純ロジック。docs/tests/test_ability_sort.lua が検査する)。
--   rows       … {{skills = {スキル名, ...}, is_default = bool, pos = 素の並び,
--                  active_group = ActiveGroup("None" なら単独)}, ...}
--   skill_rank … {[スキル名] = 表示順(小さいほど先)}
-- 戻り値は並べ替えた rows(要素はそのまま)。table.sort は安定ではないので、
-- 同じ順位の中は pos を最後の決め手にして素の並びを保つ。
--
-- **同じ ActiveGroup の特性は隣り合わせにする。** (以前の素は「隣接する連なり」単位で
-- 括弧枠を描いていたので必須だった。枠が無くなった今も、同じ組が離れると見比べにくい。)
-- 同じ ActiveGroup でも紐付くスキルが違う組(Desperado22/23、
-- Thaumaturge22/23、Schwarzereiter31/34 など)があるので、ActiveGroup ごとに
-- 「一番早いスキルの順位」と「一番早い素の並び」を共有させて、まとまりを崩さない。
function Mini_addons_ability_sort_order(rows, skill_rank)
    local function has_group(row)
        return row.active_group ~= nil and row.active_group ~= "None" and not row.is_default
    end
    -- ActiveGroup ごとの代表値(一番早いスキル順位 / 一番早い素の並び)
    local group_rank = {}
    local group_pos = {}
    for i, row in ipairs(rows) do
        local rank = nil
        for _, skill in ipairs(row.skills or {}) do
            local r = skill_rank[skill]
            if r ~= nil and (rank == nil or r < rank) then
                rank = r
            end
        end
        row._rank = rank
        if has_group(row) then
            local key = row.active_group
            if rank ~= nil and (group_rank[key] == nil or rank < group_rank[key]) then
                group_rank[key] = rank
            end
            local pos = row.pos or i
            if group_pos[key] == nil or pos < group_pos[key] then
                group_pos[key] = pos
            end
        end
    end
    local keyed = {}
    for i, row in ipairs(rows) do
        local rank = row._rank
        local pos = row.pos or i
        local head = pos
        if has_group(row) then
            rank = group_rank[row.active_group]
            head = group_pos[row.active_group]
        end
        row._rank = nil
        local group
        if row.is_default then
            group = 3
        elseif rank == nil then
            group = 1
        else
            group = 2
        end
        keyed[#keyed + 1] = {row = row, group = group, rank = rank or 0, head = head, pos = pos}
    end
    table.sort(keyed, function(a, b)
        if a.group ~= b.group then
            return a.group < b.group
        end
        if a.rank ~= b.rank then
            return a.rank < b.rank
        end
        if a.head ~= b.head then
            return a.head < b.head
        end
        return a.pos < b.pos
    end)
    local out = {}
    for i, k in ipairs(keyed) do
        out[i] = k.row
    end
    return out
end

-- SkillCategory("A;B;C" / "None" / nil)をスキル名の配列にする
function Mini_addons_ability_sort_split_skills(category)
    local skills = {}
    if type(category) ~= "string" or category == "" or category == "None" then
        return skills
    end
    for name in string.gmatch(category, "[^;]+") do
        skills[#skills + 1] = name
    end
    return skills
end

-- スキル欄の表示順を {[スキル名] = 順位} で返す。
-- 順位は**画面に並んだ位置(Y, X)**から取る。素のスキル欄は解放レベルごとに段を組む際
-- pairs で回しており(SKILLABILITY_DEPLOY_JOB_SKILL)、クラス定義から同じ順を再現するより
-- 出来上がった画面を読むほうが確実なため。行が見つからないスキルがあれば、
-- 解放レベル → SkillTree の添字の順へ落とす。
local function ability_sort_skill_rank(skillability_job, jobClsName)
    local skill_gb = GET_CHILD(skillability_job, "skill_gb")
    local skilltree_gb = skill_gb and GET_CHILD_RECURSIVELY(skill_gb, "skilltree_gb")
    local clslist = GetClassList("SkillTree")
    local entries = {}
    local all_found = skilltree_gb ~= nil
    local index = 1
    while true do
        local cls = GetClassByNameFromList(clslist, jobClsName .. "_" .. index)
        if cls == nil then
            break
        end
        local skill_name = cls.SkillName
        local ctrl = skilltree_gb and GET_CHILD_RECURSIVELY(skilltree_gb, "SKILL_" .. skill_name)
        if ctrl == nil then
            all_found = false
        end
        entries[#entries + 1] = {
            name = skill_name,
            y = ctrl and ctrl:GetY() or 0,
            x = ctrl and ctrl:GetX() or 0,
            unlock = tonumber(TryGetProp(cls, "UnlockClassLevel", 0)) or 0,
            index = index
        }
        index = index + 1
    end
    table.sort(entries, function(a, b)
        if all_found then
            if a.y ~= b.y then
                return a.y < b.y
            end
            if a.x ~= b.x then
                return a.x < b.x
            end
        elseif a.unlock ~= b.unlock then
            return a.unlock < b.unlock
        end
        return a.index < b.index
    end)
    local rank = {}
    for i, entry in ipairs(entries) do
        rank[entry.name] = i
    end
    return rank, #entries, all_found
end

local ABILITY_ROW_PREFIX = "skillability_ability_"

-- 置換方式フック。素を呼んで行を作らせた後、並べ直す。
-- Common(アカウント特性)タブは素が別の関数で組むので触らない。
function Mini_addons_SKILLABILITY_FILL_ABILITY_GB(skillability_job, ability_gb, jobClsName)
    local origin = g.FUNCS["SKILLABILITY_FILL_ABILITY_GB"]
    if origin then
        origin(skillability_job, ability_gb, jobClsName)
    end
    if g.settings.ability_sort ~= 1 or jobClsName == "Common" then
        return
    end
    -- **窓が出ていないときは並べ替えない。**
    -- 素の skillability は SKILL_LIST_GET / DELETE_QUICK_SKILL を RegisterMsg
    -- (RegisterOpenOnlyMsg ではない)で購読しているため、**窓を閉じていても**
    -- SKILLABILITY_ON_FULL_UPDATE -> ... -> ここまで来る。装備を 1 部位変えるたびに
    -- 走るので、vakarine_equip の着脱では 1 部位ごとに行の移動と括弧枠の描き直しが
    -- 2 回ずつ動いていた(2026-09-04 の verbose_log.txt で実測。窓は閉じたまま)。
    -- 見えていない窓を並べ替えても利用者には何も見えないので、そのまま素の並びで置く。
    -- 窓を開くときは SKILLABILITY_ON_OPEN -> MAKE_JOB_TAB -> ON_CHANGE_TAB ->
    -- FILL_JOB_GB と辿って必ずここを通るため、見えた時点で並べ替えは掛かる
    -- (タブの切り替えも同じ経路)。
    local frame = ability_gb:GetTopParentFrame()
    if frame == nil or frame:IsVisible() ~= 1 then
        return
    end
    local ok, err = pcall(Mini_addons_ability_sort_apply, skillability_job, ability_gb, jobClsName)
    if not ok then
        -- 行を動かす前に失敗すれば素の並びのまま。動かした後の失敗は apply 側で行を戻す。
        -- どちらでも素の描画は残るので、機能を巻き込んで落とさない
        core_g.vlog("{#FF6347}mini_addons: 特性の並べ替えに失敗 job=%s: %s{/}", tostring(jobClsName),
            tostring(err))
    end
end

function Mini_addons_ability_sort_apply(skillability_job, ability_gb, jobClsName)
    -- スキルごとの表示(ShowAllTraits ~= 1)は 1 つのスキルの分しか出ないので触らない
    if ability_gb:GetUserIValue("ShowAllTraits") ~= 1 then
        core_g.vlog("mini_addons: 特性の並べ替え: スキルごとの表示なので素のまま job=%s skill=%s",
            tostring(jobClsName), tostring(ability_gb:GetUserValue("SelectedSkill")))
        return
    end
    local abilitylist_gb = GET_CHILD(ability_gb, "abilitylist_gb")
    if abilitylist_gb == nil then
        core_g.vlog("mini_addons: 特性の並べ替え: abilitylist_gb が無い job=%s", tostring(jobClsName))
        return
    end
    AUTO_CAST(abilitylist_gb)
    local skill_rank, skill_count, from_screen = ability_sort_skill_rank(skillability_job, jobClsName)

    -- 素が作った行を集める。名前は skillability_ability_<特性のクラス名>
    local rows = {}
    local others = {}
    local prefix_len = string.len(ABILITY_ROW_PREFIX)
    local child_count = abilitylist_gb:GetChildCount()
    for i = 0, child_count - 1 do
        local child = abilitylist_gb:GetChildByIndex(i)
        local name = child:GetName()
        local abil_cls = nil
        if string.sub(name, 1, prefix_len) == ABILITY_ROW_PREFIX then
            abil_cls = GetClass("Ability", string.sub(name, prefix_len + 1))
        end
        if abil_cls ~= nil then
            AUTO_CAST(child)
            rows[#rows + 1] = {
                ctrl = child,
                cls = abil_cls,
                skills = Mini_addons_ability_sort_split_skills(TryGetProp(abil_cls, "SkillCategory", "None")),
                is_default = IS_ABILITY_KEYWORD(abil_cls, "DEFAULT_ABIL"),
                active_group = TryGetProp(abil_cls, "ActiveGroup", "None"),
                pos = child:GetY(),
                height = child:GetHeight()
            }
        elseif name ~= "_SCR" then
            -- _SCR はグループボックスが自分で持つスクロールバー(実機の全特性の表示で y=0 h=表示域)。
            -- 中身ではなく、行を並べ直しても位置は変わらないので数えない
            others[#others + 1] = {
                name = name,
                pos = child:GetY(),
                height = child:GetHeight()
            }
        end
    end
    if #rows == 0 then
        core_g.vlog("mini_addons: 特性の並べ替え: 行が無い job=%s", tostring(jobClsName))
        return
    end
    -- _SCR 以外の行でない子は、行を積む範囲に
    -- 重なっていなければ無視する。重なっていれば(見出しなど)並べ直すと被るので触らない
    if #others > 0 then
        local row_top, row_bottom = nil, nil
        for _, row in ipairs(rows) do
            row_top = (row_top == nil or row.pos < row_top) and row.pos or row_top
            local bottom = row.pos + row.height
            row_bottom = (row_bottom == nil or bottom > row_bottom) and bottom or row_bottom
        end
        local descs = {}
        local overlap = false
        for _, o in ipairs(others) do
            descs[#descs + 1] = string.format("%s(y=%d h=%d)", o.name, o.pos, o.height)
            if o.height > 0 and o.pos < row_bottom and o.pos + o.height > row_top then
                overlap = true
            end
        end
        if overlap then
            core_g.vlog("{#FF6347}mini_addons: 特性の並べ替え: 行の範囲に行以外があるので触らない job=%s %s{/}",
                tostring(jobClsName), table.concat(descs, ", "))
            return
        end
        if not g.ability_sort_others_logged then
            g.ability_sort_others_logged = true
            core_g.vlog("mini_addons: 特性の並べ替え: 行以外の子は行の範囲外なので無視する %s 行の範囲 y=%d〜%d",
                table.concat(descs, ", "), row_top, row_bottom)
        end
    end

    -- 積み方は素の SKILLABILITY_ADD_ABILITY_ROWS と同じ(先頭の Y から、行の高さ + ROW_GAP ずつ)
    local gap = tonumber(skillability_job:GetUserConfig("ROW_GAP")) or 0
    local top = nil
    for _, row in ipairs(rows) do
        if top == nil or row.pos < top then
            top = row.pos
        end
    end
    local sorted = Mini_addons_ability_sort_order(rows, skill_rank)
    local names = {}
    local ok, err = pcall(function()
        local y = top
        for i, row in ipairs(sorted) do
            row.ctrl:SetPos(row.ctrl:GetX(), y)
            y = y + row.height + gap
            names[i] = row.cls.ClassName
        end
    end)
    if not ok then
        -- 行だけ一部入れ替わった中途半端な姿を残さない
        for _, row in ipairs(rows) do
            pcall(function()
                row.ctrl:SetPos(row.ctrl:GetX(), row.pos)
            end)
        end
        error("行の並べ直しに失敗したので素の並びへ戻した: " .. tostring(err), 0)
    end

    core_g.vlog("mini_addons: 特性を並べ替え job=%s 行=%d スキル=%d(%s) gap=%d 順=%s", tostring(jobClsName), #rows,
        skill_count, from_screen and "画面の位置" or "解放Lv/添字", gap, table.concat(names, ","))
end
