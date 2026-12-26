-- インベントリイコル検索(設定 icor_status_search)
--
-- **2026-12-25 のパッチでインベントリがバッグ型に作り直され、この機能は乗せる先を失った。**
-- 今は落ちないように素をそのまま呼び、効かないことを赤字ログで 1 回だけ知らせる。
--
-- 以前の作り: 素の INVENTORY_TOTAL_LIST_GET が session.GetInvItemSortedList で一覧を取り、
-- 検索欄(ItemSearch)の文字で絞ってからスロットを組み立てていたので、その同期実行の間だけ
-- 一覧の取得を横取りして「イコルのステータス名・遺物(Arc_)の効果名」「半角スペース区切りの OR」で
-- 絞った一覧を渡していた(実装は git の履歴にある)。
--
-- 新しい素(addon.ipf/inventory/inventory.lua)で乗せられない理由:
--   * INVENTORY_TOTAL_LIST_GET は INV_FIXED_DRAW_ALL を呼ぶだけになり、一覧を絞らなくなった。
--     検索は「全部並べたうえで、当たらない枠を薄くする(アルファ 35)」方式に変わった。
--   * 当たり判定は local の _INV_SEARCH_MATCH(itemCls, cap) / _INV_FILTER_PASS で、
--     検索語は SEARCH_ITEM_INVENTORY が frame の UserValue 'SEARCH_CAP' に入れたもの。
--   * 判定を呼ぶ入口が多く、しかも非同期(枠を描くたび・アイテムの増減・ReserveScript の
--     INV_SEARCH_TABS_DEFERRED・装備を外したときの INV_REFRESH_SLOT_FILTER_ALPHA など)。
--     「素を呼ぶ同期実行の間だけ横取りする」形では全部を覆えない。覆うには TryGetProp や
--     dictionary.ReplaceDicIDInCompStr のような全体で使う関数を常時差し替えるしかなく、採らない。
--   * 素の判定にはイヤリングの職業名での検索が入った(以前こちらで足していた分は素で効く)。
--
-- 素がアイテムを判定する関数をグローバルで持つようになったら、ここで乗せ直す。
-- 掛け先(lifecycle/init.lua の INVENTORY_TOTAL_LIST_GET)は、今は素へ流すだけ。
function Mini_addons_INVENTORY_TOTAL_LIST_GET(frame, set_pos, is_ignore_lift_icon, inven_type_str)
    local origin = g.FUNCS["INVENTORY_TOTAL_LIST_GET"]
    if not origin then
        return
    end
    if g.settings.icor_status_search ~= 0 and not g.ikor_search_unsupported_logged then
        g.ikor_search_unsupported_logged = true
        core_g.vlog(
            "{#FF6347}mini_addons: icor_status_search は 2026-12-25 の新しいインベントリでは効かない(素の検索が local の _INV_SEARCH_MATCH になり横取りできない)。素の名前検索のまま{/}")
    end
    return origin(frame, set_pos, is_ignore_lift_icon, inven_type_str)
end
