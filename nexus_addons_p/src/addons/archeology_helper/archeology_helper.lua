-- archeology_helper ここから
-- 2026-10 のアーキオロジー刷新(パッチ 407247)で、素の作りが次のように変わった。
-- * 調べた結果は ARCHE_SEARCH_RESULT メッセージで「調べた座標・距離・輪の大きさ・対象の地点」が届き、
--   素の全体マップが直近 3 回ぶんの輪を描く(addon.ipf/map/map.lua の ON_ARCHE_SEARCH_RESULT)。
--   距離のチャット文言は 7 段階に増え、日本語辞書で拾っていた旧 ID は使われなくなった
--   (ETC_20220210_065695 / 065696 / 065693 が IsUse="0")ので、チャットではなくこのメッセージを拾う。
-- * Lv530 以上の依頼は対象マップが 1 つ・地点が 4 つ(shared_archeology.get_active_map_count /
--   get_point_count)。試行回数はアカウントの archeology_try_count に入り、上限は 70 回 + オプション。
-- * 依頼の受諾に要るのは遺物探査許可証(Archeology_Dig_Permit)。
-- 素の数値は shared_archeology から引き、無ければ旧仕様の値へ倒す。
g.aoh = {
    permit_item = "Archeology_Dig_Permit",
    -- 依頼の NPC(アイリーネ)はクラペダにしか居ない。トークンワープは次の対象マップへ飛ぶのに
    -- 取っておきたいので、クラペダへ戻るときはクエストワープかワープスクロールを使う。
    home_map = "c_Klaipe",
    home_item = 640073, -- Scroll_Warp_Klaipe(クラペダ ワープスクロール)
    -- クラペダに着いたら依頼の NPC の前へ移動する。素の Indun Panel の「レティーシャへ移動」と同じ
    -- FullScreenMenuMoveNpc を使う。ダイアログ名は gentype_c_Klaipe.ies の
    -- 「[마지막 제단] 고고학자 아이리네」(パッチ 407247 で確認)。
    -- 依頼のウィンドウ(archeology_mission)は NPC と話したときにサーバーが候補マップ付きで
    -- 開くもので、こちらからは開けない。話しかけるのは利用者に任せる。
    home_npc_dialog = "KLAPEDA_AIRINE",
    -- 「クラペダへ」を押してから何秒以内にクラペダへ着いたら NPC へ移動するか。
    -- クエストワープの確認を断ったまま、後で別の手段でクラペダへ入ったときに勝手に動かないようにする。
    home_npc_wait = 60,
    -- クエストワープに使えるクエスト(Lets Go Home と同じ判定)。state は GET_QUEST_NPC_STATE の値で、
    -- Start = 受注可能(開始 NPC へ飛ぶ)、End = 完了可能(完了 NPC へ飛ぶ)。どちらの NPC もクラペダに居る。
    home_quests = {{
        quest_id = 91055, -- TOSHERO_TUTO_01
        result = "POSSIBLE",
        state = "Start"
    }, {
        quest_id = 72165, -- MASTER_QUARRELSHOOTER1
        result = "SUCCESS",
        state = "End"
    }},
    -- 距離の段階(shared_archeology.get_survey_distance_message_key の戻り値)ごとの色
    dist_colors = {
        ArcheologyRelicTooFarAway = "FFFF0000",
        ArcheologyRelicVeryFarAway = "FFFF6A00",
        ArcheologyRelicFarAway = "FFFFA500",
        ArcheologyRelicSlightlyFarAway = "FFFFD700",
        ArcheologyRelicNear = "FFFFFF00",
        ArcheologyRelicVeryClose = "FF00FFFF",
        ArcheologyRelicImmediate = "FFFFFFFF"
    },
    default_color = "FFFFA500",
    -- 遺物を飾る展示のスロット(3 つ)の番号と色。遺物の種類(archeology_base_list.ies の ExhibitSlotType)で決まる。
    -- 素の archeology_exhibition.lua の ARCEX_SLOT_INFO_BY_TYPE と同じ並びだが、向こうは local で引けないので持つ。
    -- 1 = 聖物と祭礼 / 2 = 生活と技術 / 3 = 戦争と災難(パッチ 407247)
    exhibit_slots = {
        ForgottenGoddess = {
            index = 1,
            color = "9fd8ff"
        },
        NamelessAncestor = {
            index = 2,
            color = "d8bd62"
        },
        Unreturned = {
            index = 3,
            color = "ff9b57"
        }
    },
    marker_ver = 2,
    -- 設定の窓のチェック(上から順に並ぶ)。key = 設定のキー = チェックの名前
    setting_checks = {{
        key = "home_item",
        jp = "クエストワープが使えないときはクラペダ ワープスクロールを使う",
        en = "Use a Klaipeda warp scroll when no quest warp is available"
    }, {
        key = "home_npc",
        jp = "クラペダに着いたら依頼の NPC(アイリーネ)の前へ移動する",
        en = "Move to the mission NPC (Airine) after arriving in Klaipeda"
    }, {
        key = "end_ask",
        jp = "全地点を掘り終えたらクラペダへ戻るか聞く",
        en = "Ask to return to Klaipeda when all points are dug"
    }, {
        key = "accept_warp",
        jp = "依頼を受けたら対象マップへトークンワープする",
        en = "Token warp to the target map after accepting a mission"
    }, {
        key = "relic_slot",
        jp = "インベントリの遺物に展示スロットの番号を出す",
        en = "Show the exhibition slot number on relics in the inventory"
    }, {
        key = "relic_new",
        jp = "新しく入った遺物に NEW の印(N)を付ける(次の依頼を受けると消える)",
        en = "Mark newly obtained relics as new (N) until the next mission"
    }, {
        key = "exhibit_focus",
        jp = "最後の祭壇・探査ポータルの入場画面を開いたら、インベントリのフィルターをアーキオロジーにする",
        en = "Filter the inventory to Archeology while the altar or portal entry window is open"
    }, {
        key = "denter_last",
        jp = "探査ポータルの入場画面を「最近の設定」で開く",
        en = "Open the portal entry window with the last settings"
    }, {
        key = "mob_display",
        jp = "地図に敵を表示する",
        en = "Show monsters on the map"
    }},
    -- 設定の窓のチェックを切り替えた後の処理(Archeology_helper_setting_check)
    -- 遺物の並べ替え(relic_sort)とセクション分け(relic_section)は 2026-12-25 のインベントリ刷新で止めた
    -- (Archeology_helper_relic_layout_stopped_log)。チェックも窓から外した
    setting_after = {
        relic_slot = "relabel",
        relic_new = "relabel"
    }
}

-- Archeology Helper が ON か。**掛けたフックとメッセージはセッション中ずっと残る**(OFF にしても
-- 外れない)ので、フックとメッセージの受け口は最初にこれを見て、OFF なら素の動きだけにする
function Archeology_helper_active()
    return g.settings ~= nil and g.settings.archeology_helper ~= nil and g.settings.archeology_helper.use == 1 and
               g.aoh_settings ~= nil
end

function Archeology_helper_save_settings()
    g.save_json(g.aoh_settings_path, g.aoh_settings)
end

function Archeology_helper_load_settings()
    g.aoh_settings_path = string.format("../addons/%s/%s/archeology_helper.json", addon_name_lower, g.active_id)
    local settings = g.load_json(g.aoh_settings_path)
    if not settings then
        settings = {
            count = 0,
            is_archeology = false,
            map_info = {},
            x = 670,
            y = 70
        }
    end
    -- 旧版のマーカーは 198x200 の絵の上の画素座標で持っていた。今はワールド座標で持つので、
    -- 旧形式は描けない。刷新前の依頼の記録でもあるので捨てる。
    if (settings.marker_ver or 1) < g.aoh.marker_ver then
        settings.map_info = {}
        settings.count = 0
        settings.marker_ver = g.aoh.marker_ver
    end
    settings.map_info = settings.map_info or {}
    -- 旧版(end_ver 無し)は「地点に触れた回数」で依頼の終わりを決めていて、途中で聞いてしまうことがあった。
    -- そのとき立てた「聞いた」印(end_asked)が残ると今の依頼の本当の終わりで聞かなくなるので、一度だけ下ろす
    -- 以前はセクションの畳んだ状態をキャラごとに保存していた。今はセッションの間だけなので、一度だけ消す
    if settings.section_ver ~= 1 then
        for _, char in pairs(settings) do
            if type(char) == "table" then
                char.section_folded = nil
            end
        end
        settings.section_ver = 1
    end
    if settings.end_ver ~= 2 then
        settings.end_pending = nil
        settings.end_asked = nil
        settings.end_result = nil
        settings.end_ver = 2
    end
    g.aoh_settings = settings
    Archeology_helper_save_settings()
end

function archeology_helper_on_init()
    if not g.aoh_settings then
        Archeology_helper_load_settings()
    end
    if not g.aoh_settings[g.cid] then
        g.aoh_settings[g.cid] = {
            sta_check = 0
        }
        Archeology_helper_save_settings()
    end
    local old_func = g.settings.archeology_helper.old_init_func
    if _G[old_func] then
        return
    end
    if g.settings.archeology_helper.use == 0 then
        ui.DestroyFrame(addon_name_lower .. "au_map")
        -- ON の間に遺物へ番号・NEW の印を付けていたら、素に描き直してもらって消す
        -- (フックは OFF を見て素の動きだけになり、素は描き直すスロットの子を全部消す(_INV_FIXED_CLEAR_SLOT))
        if g.aoh_inventory_touched then
            g.aoh_inventory_touched = nil
            local inventory = ui.GetFrame("inventory")
            if inventory then
                INVENTORY_TOTAL_LIST_GET(inventory)
            end
        end
        return
    end
    Archeology_helper_start()
    g.setup_hook_and_event(g.addon, "TARGETSPACE_PRECHECK", "Archeology_helper_TARGETSPACE_PRECHECK", true)
    g.setup_hook(Archeology_helper_INV_ICON_SETINFO, "INV_ICON_SETINFO")
    -- インベントリはログイン時(この初期化より前)に組み立てられ、開くだけでは描き直されないので、
    -- 掛けた後に一度、描かれている遺物へ番号を付ける
    -- 2 回目以降のマップの読み込みでは、フックが掛かったまま素が描くので要らない
    if not g.aoh_relic_refreshed_once then
        g.aoh_relic_refreshed_once = true
        ReserveScript("Archeology_helper_relic_refresh()", 1.0)
    end
    -- 遺物の並べ替え・セクション分けは新しいインベントリでは止めた(Archeology_helper_relic_layout_stopped_log)
    Archeology_helper_relic_layout_stopped_log()
    -- 新しく入った遺物の NEW の印。アイテムの増減と、インベントリ全体の読み直しをメッセージで受ける。
    -- 1 個ずつの更新(ITEM_PROP_UPDATE など)は、素が同じスロットへ INV_ICON_SETINFO で描き直す
    -- (素の INV_SLOT_UPDATE)ので、番号と印はフックで付き直る
    g.register_msg("INV_ITEM_ADD", "Archeology_helper_relic_item_msg")
    g.register_msg("INV_ITEM_REMOVE", "Archeology_helper_relic_item_msg")
    g.register_msg("INV_ITEM_LIST_GET", "Archeology_helper_relic_list_msg")
    -- 鑑定した遺物の NEW の印(鑑定の結果は素の archeology_identify と同じメッセージで受ける)
    g.register_msg("ARCHEOLOGY_IDENTIFY_FINISHED", "Archeology_helper_IDENTIFY_FINISHED")
    g.register_msg("SUCCESS_ARCH_IDENTIFY", "Archeology_helper_IDENTIFY_SUCCESS")
    g.register_msg("INV_ITEM_REMOVE", "Archeology_helper_relic_new_remove")
    -- 祭壇ランク上昇の投入数を、使える最大数で始める
    g.setup_hook(Archeology_helper_EXCUTE_EXHIBITION_RANKUP, "EXCUTE_EXHIBITION_RANKUP")
    -- 遺物のツールチップの効果が長いと 1 行に収まらず切れるので折り返す
    g.setup_hook(Archeology_helper_DRAW_ARCHEOLOGY_OPTIONS_TOOLTIP, "DRAW_ARCHEOLOGY_OPTIONS_TOOLTIP")
    -- 探査ポータル(インスタンスダンジョン)の入場画面を、最近の設定で開く
    g.setup_hook(Archeology_helper_ARCH_DENTER_ON_OPEN, "ARCH_DENTER_ON_OPEN")
    -- 探査ポータルの入場画面を閉じたら、インベントリを元に戻す(閉じ方はどれもここを通る)
    g.setup_hook(Archeology_helper_ARCH_DENTER_CLOSE_UI, "ARCH_DENTER_CLOSE_UI")
    -- 遺物分解の「所持 / 獲得予定 / 分解後」が「%s %s個」のまま出ていたのは、2026-12-25 のパッチで素が
    -- 書式を訳してから使うようになった(addon.ipf/archeology_decompose/archeology_decompose.lua の
    -- ARCH_DECOMP_REWARD_SUMMARY と CONFIRM_REWARDS が dic.getTranslatedStr を通す)ので、直すフックは外した
    -- 最後の祭壇(展示画面)を開いている間は、インベントリのフィルターをアーキオロジーにする
    g.setup_hook(Archeology_helper_ARCHEOLOGY_EXHIBITION_OPEN, "ARCHEOLOGY_EXHIBITION_OPEN")
    g.setup_hook(Archeology_helper_ARCHEOLOGY_EXHIBITION_CLOSE, "ARCHEOLOGY_EXHIBITION_CLOSE")
    Archeology_helper_arrive_home()
    Archeology_helper_try_ask_end("map")
end

function Archeology_helper_start()
    if g.get_map_type() == "City" and g.aoh_settings[g.cid].sta_check == 1 then
        local inv_item = session.GetInvItemByType(640009)
        if inv_item then
            if inv_item.count <= 10 then
                local msg = g.lang == "Japanese" and "スタミナ錠が残り少ないです" or
                                "Stamina pills are running low"
                imcAddOn.BroadMsg("NOTICE_Dm_!", msg, 10)
            end
        end
    end
    g.register_msg("MAP_CHARACTER_UPDATE", "Archeology_helper_MAP_CHARACTER_UPDATE")
    -- 依頼の開始は受諾の結果で拾う。_ARCHEOLOGY_MISSION_EXECUTE は「対象マップを変えますか」の
    -- 確認を出すだけで戻る経路ができたので、そこで記録を消すと取り消したときにも消えてしまう。
    g.register_msg("ARCHEOLOGY_MISSION_ACCEPT_RESULT", "Archeology_helper_MISSION_ACCEPT_RESULT")
    g.register_msg("ARCHE_SEARCH_RESULT", "Archeology_helper_ARCHE_SEARCH_RESULT")
    g.register_msg("ARCHE_SEARCH_RESET", "Archeology_helper_ARCHE_SEARCH_RESET")
    -- 地点を見つけると開くポータルのインスタンスダンジョンの結果と、その表示が閉じたとき
    -- (addon.ipf/archeology_portal_tracker の ON_ARCHEOLOGY_PORTAL_TRACKER_RESULT / _CLOSE と同じメッセージ)
    g.register_msg("ARCHEOLOGY_PORTAL_TRACKER_RESULT", "Archeology_helper_PORTAL_RESULT")
    g.register_msg("ARCHEOLOGY_PORTAL_TRACKER_CLOSE", "Archeology_helper_PORTAL_CLOSE")
    -- 敵の位置。素のミニマップ・全体マップと同じメッセージ(addon.ipf/map/map_monpos.lua の MAP_MON_MINIMAP)
    g.register_msg("MON_MINIMAP", "Archeology_helper_MON_MINIMAP")
    g.register_msg("MON_MINIMAP_END", "Archeology_helper_MON_MINIMAP_END")
    local _nexus_addons_p = ui.GetFrame("_nexus_addons_p")
    _nexus_addons_p:RunUpdateScript("Archeology_helper_stamina_update", 2.0)
    Archeology_helper_frame_init()
end

function Archeology_helper_stamina_update(_nexus_addons_p)
    local my_handle = session.GetMyHandle()
    if g.aoh_settings[g.cid].sta_check == 1 then
        local sta_item = 640009
        local stat = info.GetStat(my_handle)
        local sta_num = math.floor(stat.Stamina / 1000)
        if sta_num <= 1 then
            local now = imcTime.GetAppTime()
            if not g.ah_last_sta_time or (now - g.ah_last_sta_time >= 10.0) then
                local inv_item = session.GetInvItemByType(sta_item)
                if inv_item then
                    INV_ICON_USE(inv_item)
                    g.ah_last_sta_time = now
                end
            end
        end
    end
    return 1
end

-- 今の依頼の対象マップ。{ index, name, complete } の並び。
function Archeology_helper_active_maps()
    local list = {}
    local acc_obj = GetMyAccountObj()
    if not acc_obj then
        return list
    end
    local count = max_archeology_map_count or 3
    if shared_archeology and shared_archeology.get_active_map_count then
        count = shared_archeology.get_active_map_count(acc_obj)
    end
    for i = 1, count do
        local map_name = TryGetProp(acc_obj, "archeology_map_" .. i, "None")
        if map_name ~= "None" and GetClass("Map", map_name) then
            list[#list + 1] = {
                index = i,
                name = map_name,
                complete = tonumber(TryGetProp(acc_obj, "archeology_map_" .. i .. "_complete", 0)) == 1
            }
        end
    end
    return list
end

-- 1 マップあたりの発掘地点の数(Lv530 以上は 4、旧 Lv470 の依頼は 3)
function Archeology_helper_point_count()
    local acc_obj = GetMyAccountObj()
    if acc_obj and shared_archeology and shared_archeology.get_point_count then
        return shared_archeology.get_point_count(acc_obj)
    end
    return max_archeology_point or 3
end

-- 試行回数と上限。上限は素の世界地図と同じく、基本値 + 探査回数のオプション。
function Archeology_helper_try_info()
    local acc_obj = GetMyAccountObj()
    local tries = acc_obj and tonumber(TryGetProp(acc_obj, "archeology_try_count", 0)) or 0
    local max_tries = 50
    if shared_archeology and shared_archeology.get_max_archeology_try_count then
        max_tries = shared_archeology.get_max_archeology_try_count()
        -- 展示のオプションを集計する重めの処理なので、転んでも基本値で表示を続ける
        if GET_CURRENT_APPLY_EFFECT_LIST then
            local ok, options = pcall(function()
                return GET_CURRENT_APPLY_EFFECT_LIST()
            end)
            if ok and type(options) == "table" then
                max_tries = max_tries + math.max(0, math.floor(tonumber(options.ARCHEOLOGY_SURVEY_ATTEMPT) or 0))
            end
        end
    end
    return tries, max_tries
end

function Archeology_helper_is_map_done(map)
    local info = g.aoh_settings.map_info[map.name]
    return map.complete or (info and (info.get_count or 0) >= Archeology_helper_point_count())
end

function Archeology_helper_in_progress()
    local maps = Archeology_helper_active_maps()
    if #maps == 0 then
        return false
    end
    local tries, max_tries = Archeology_helper_try_info()
    if tries >= max_tries then
        return false
    end
    for _, map in ipairs(maps) do
        if not Archeology_helper_is_map_done(map) then
            return true
        end
    end
    return false
end

function Archeology_helper_dist_color(dist)
    if not dist or not (shared_archeology and shared_archeology.get_survey_distance_message_key) then
        return g.aoh.default_color
    end
    local key = shared_archeology.get_survey_distance_message_key(dist)
    return g.aoh.dist_colors[key] or g.aoh.default_color
end

-- argStr は「x,y,z,距離,?,輪の大きさ,対象の地点」(素の ON_ARCHE_SEARCH_RESULT が読む並び)。
-- 空の欄で添字がずれないよう、gmatch で "[^,]+" を使わずに区切る。
function Archeology_helper_ARCHE_SEARCH_RESULT(frame, msg, arg_str, arg_num)
    if not g.aoh_settings then
        return
    end
    local fields = {}
    for field in string.gmatch((arg_str or "") .. ",", "([^,]*),") do
        fields[#fields + 1] = field
    end
    g.vlog("archeology_helper: ARCHE_SEARCH_RESULT arg_str=%s arg_num=%s", tostring(arg_str), tostring(arg_num))
    local wx, wz = tonumber(fields[1]), tonumber(fields[3])
    local dist = tonumber(fields[4])
    local draw = tonumber(fields[6]) or dist
    local target_key = fields[7] or "None"
    if target_key == "" then
        target_key = "None"
    end
    if not wx or not wz or not draw then
        g.vlog("{#FF6347}archeology_helper: 座標か距離が読めないので記録しない{/}")
        return
    end
    local map_name = session.GetMapName()
    local map_info = g.aoh_settings.map_info[map_name]
    if not map_info then
        map_info = {
            get_count = 0
        }
        g.aoh_settings.map_info[map_name] = map_info
    end
    map_info.markers = map_info.markers or {}
    -- 対象の地点が変わった = 前の地点は掘り終えた。前の地点を探した印は邪魔になるので消す。
    if map_info.target_key and map_info.target_key ~= "None" and target_key ~= "None" and map_info.target_key ~=
        target_key then
        g.vlog("archeology_helper: 対象の地点が変わった %s -> %s。%s の印 %d 個を消す", map_info.target_key,
            target_key, map_name, #map_info.markers)
        map_info.markers = {}
    end
    map_info.target_key = target_key
    -- 対象の地点は "archeology_map_1_pos_4:<時刻>" の形で届く。4 番目を探している = 3 つは掘り終えた。
    -- 地点に触れたことの検出(TARGETSPACE_PRECHECK)を取りこぼしても、ここで追い付く。
    local pos_index = tonumber(string.match(target_key, "_pos_(%d+)"))
    if pos_index and pos_index - 1 > (map_info.get_count or 0) then
        g.vlog("archeology_helper: %s の発掘数を対象の地点から補正 %d -> %d", map_name, map_info.get_count or 0,
            pos_index - 1)
        map_info.get_count = pos_index - 1
    end
    g.aoh_settings.count = (g.aoh_settings.count or 0) + 1
    local color = Archeology_helper_dist_color(dist or draw)
    table.insert(map_info.markers, {
        wx = wx,
        wz = wz,
        draw = draw,
        color = color,
        count = g.aoh_settings.count
    })
    g.aoh_settings.is_archeology = true
    g.vlog("archeology_helper: %s に印 #%d (x=%s z=%s 距離=%s 輪=%s 色=%s)", map_name, g.aoh_settings.count,
        tostring(wx), tostring(wz), tostring(dist), tostring(draw), color)
    Archeology_helper_save_settings()
    Archeology_helper_frame_init()
end

-- 依頼を終えた後、次の依頼を受けにクラペダへ戻るか聞く。試行回数(n/70)の上限では聞かない。
-- **地点を見つけた時点では聞かない。** 地点に触れるとポータルのダンジョンが始まり、依頼が終わるのはそれを終えたとき。
-- 依頼が終わったかは**ゲームの記録(アカウントの archeology_map_<n>_complete)**で見る。素の全体マップも
-- これを見ている。地点に触れた回数を数える方法は、1 つの地点で TARGETSPACE_PRECHECK が何度も来るので
-- 早く 4 に届いてしまい、途中のダンジョンの後で聞いてしまった(2026-10-12 の実機)。流れは次の 3 段:
--   1. ダンジョンの結果が届いた(ARCHEOLOGY_PORTAL_TRACKER_RESULT) → end_result にそのマップ名を控える
--   2. フィールドへ戻った(マップの読み込み)か、フィールド(レイヤー 0)で結果の表示が閉じた
--   3. 全ての対象マップが完了になっていれば聞く。なっていなければ(途中のダンジョン)控えを消して聞かない
-- 2 でフィールドかを見るのは、ダンジョンの中でクラペダへ戻ろうとしても飛べないため。
function Archeology_helper_PORTAL_RESULT(frame, msg, arg_str, arg_num)
    if not Archeology_helper_active() then
        return
    end
    g.vlog("archeology_helper: ARCHEOLOGY_PORTAL_TRACKER_RESULT arg_str=%s map=%s layer=%d end_asked=%s",
        tostring(arg_str), session.GetMapName(), world.GetLayer(), tostring(g.aoh_settings.end_asked))
    -- この依頼で既に聞いた後(次の依頼を受ける前にポータルをもう一度回したなど)は、完了の処理をやり直さない
    if g.aoh_settings.end_asked then
        return
    end
    Archeology_helper_end_wait_start()
    g.aoh_settings.end_result = session.GetMapName()
    Archeology_helper_save_settings()
end

-- 依頼の終わりの見直しを始める(控えを立てた時点)。完了の記録の遅れは時間で待ち、レイヤーは回数で待つ
function Archeology_helper_end_wait_start()
    g.aoh_end_deadline = imcTime.GetAppTime() + 4.0
    g.aoh_layer_wait = 0
end

-- 見直しの予約は 1 本だけにする。結果の表示が閉じた側(close)とマップの読み込み側(map)が
-- 別々に予約すると、待つ回数が半分の時間で尽きた
function Archeology_helper_try_ask_end_later(from, delay)
    if g.aoh_end_retry_pending then
        return
    end
    g.aoh_end_retry_pending = true
    ReserveScript(string.format("Archeology_helper_try_ask_end_retry('%s')", from), delay)
end

function Archeology_helper_try_ask_end_retry(from)
    g.aoh_end_retry_pending = nil
    Archeology_helper_try_ask_end(from)
end

-- 依頼の対象マップが全部「完了」になっているか(ゲームの記録で見る)。
-- 対象マップが空のときは完了にしない。マップの読み込み直後はアカウントの情報がまだ届いておらず空に見えるので、
-- 空を完了とすると途中のダンジョンの後で依頼を終えたことにしてしまう(完了しても対象マップは残る)
function Archeology_helper_mission_complete()
    local maps = Archeology_helper_active_maps()
    if #maps == 0 then
        return false
    end
    for _, map in ipairs(maps) do
        if not map.complete then
            return false
        end
    end
    return true
end

-- 最後の地点のダンジョンでは結果(RESULT)が届かず、表示が閉じる(CLOSE)だけだった(2026-10-12 の実機)。
-- そのため、結果を受けていなくても、閉じた時点で依頼が完了になっていれば聞く流れに乗せる
function Archeology_helper_PORTAL_CLOSE(frame, msg, arg_str, arg_num)
    if not Archeology_helper_active() then
        return
    end
    local complete = Archeology_helper_mission_complete()
    g.vlog("archeology_helper: ARCHEOLOGY_PORTAL_TRACKER_CLOSE map=%s layer=%d 完了=%s end_result=%s",
        session.GetMapName(), world.GetLayer(), tostring(complete), tostring(g.aoh_settings.end_result))
    if not g.aoh_settings.end_result and complete and not g.aoh_settings.end_asked then
        Archeology_helper_end_wait_start()
        g.aoh_settings.end_result = session.GetMapName()
        Archeology_helper_save_settings()
    end
    Archeology_helper_try_ask_end("close")
end

-- from = "map"(マップの読み込み)/ "close"(結果の表示が閉じた)
function Archeology_helper_try_ask_end(from)
    local pending = g.aoh_settings and g.aoh_settings.end_result
    if type(pending) ~= "string" then
        return
    end
    local map_name = session.GetMapName()
    -- 聞くのはフィールドか街に居るときだけ。控え(end_result)は結果を受けたマップ名なので、ダンジョンが
    -- 別マップだとダンジョンのマップ名が入り、それと比べるだけではダンジョンの中で聞いてしまう。
    -- 依頼の対象マップに居るか、マップの種類が Field / City かで見る
    local in_field = g.get_map_type() == "City" or g.get_map_type() == "Field"
    for _, map in ipairs(Archeology_helper_active_maps()) do
        in_field = in_field or map.name == map_name
    end
    if not in_field then
        g.vlog("archeology_helper: ダンジョンの結果は出たが、まだ %s(%s)に居るので聞かない", map_name,
            tostring(g.get_map_type()))
        return
    end
    -- 同じマップのままダンジョンがレイヤーで分かれている場合は、出るまで 2 秒ごとに見直す
    -- (マップを移ったら上の判定で止まり、読み込みの側で聞く)
    -- 見直しは 1 分(30 回)まで。それより長く別のレイヤーに居るなら諦め、控え(end_result)は残して
    -- マップを移ったとき(読み込みの側)に聞く
    if from ~= "map" and world.GetLayer() ~= 0 then
        g.aoh_layer_wait = (g.aoh_layer_wait or 0) + 1
        if g.aoh_layer_wait > 30 then
            g.vlog("archeology_helper: レイヤー %d から出ないので、レイヤーの見直しをやめる", world.GetLayer())
            return
        end
        g.vlog("archeology_helper: ダンジョンの結果は出たが、まだレイヤー %d に居るので待つ", world.GetLayer())
        Archeology_helper_try_ask_end_later("close", 2.0)
        return
    end
    -- 完了の記録はダンジョンの結果より少し遅れて届くことがあるので、控えを立ててから 4 秒までは 1 秒おきに見直す。
    -- マップの読み込みの側でも同じ(別マップのダンジョンから戻った直後や、ログインし直した直後)
    if not Archeology_helper_mission_complete() then
        local now = imcTime.GetAppTime()
        if not g.aoh_end_deadline then
            g.aoh_end_deadline = now + 4.0
        end
        if now < g.aoh_end_deadline then
            Archeology_helper_try_ask_end_later(from, 1.0)
            return
        end
        g.vlog("archeology_helper: ダンジョンを終えたが、依頼はまだ終わっていない(%s, map=%s)", from, map_name)
        g.aoh_settings.end_result = nil
        g.aoh_end_deadline = nil
        Archeology_helper_save_settings()
        return
    end
    g.vlog("archeology_helper: 依頼の最後のダンジョンを終えた(%s, map=%s)", from, map_name)
    g.aoh_settings.end_result = nil
    g.aoh_end_deadline = nil
    g.aoh_settings.is_archeology = false
    g.aoh_settings.count = 0
    g.aoh_settings.map_info = {}
    ui.SysMsg(g.lang == "Japanese" and "全てのMAPの発掘が完了しました" or "Archeology completed for all maps")
    Archeology_helper_save_settings()
    -- マップの読み込み直後は、確認の窓を出しても描き直しで消えることがあるので少し待つ
    ReserveScript("Archeology_helper_ask_go_home()", from == "map" and 1.5 or 0.1)
end

-- 次の依頼を受けにクラペダへ戻るか聞く。聞くのは 1 つの依頼につき 1 回だけ(end_asked。次の依頼を受けたら下ろす)。
function Archeology_helper_ask_go_home()
    if (g.aoh_settings.end_ask or 1) ~= 1 or g.aoh_settings.end_asked then
        g.vlog("archeology_helper: 全地点を掘り終えたが聞かない(end_ask=%s end_asked=%s)",
            tostring(g.aoh_settings.end_ask), tostring(g.aoh_settings.end_asked))
        return
    end
    g.vlog("archeology_helper: 全地点を掘り終えたのでクラペダへ戻るか聞く")
    g.aoh_settings.end_asked = true
    Archeology_helper_save_settings()
    local msg = g.lang == "Japanese" and "全ての地点の発掘が完了しました{nl}再度依頼を受けにクラペダへ戻りますか？" or
                    "All excavation points are done{nl}Return to Klaipeda to take the next mission?"
    ui.MsgBox(msg, "Archeology_helper_go_home()", "None")
end

-- 敵を表示するか(既定は表示する)
function Archeology_helper_mon_enabled()
    return (g.aoh_settings.mob_display or 1) == 1
end

function Archeology_helper_current_map_pic()
    local au_map = ui.GetFrame(addon_name_lower .. "au_map")
    if not au_map or not g.map_name then
        return nil
    end
    local map_pic = GET_CHILD_RECURSIVELY(au_map, "map_pic" .. g.map_name)
    if map_pic then
        AUTO_CAST(map_pic)
    end
    return map_pic
end

-- 敵 1 体を地図に置く。絵は素の全体マップと同じ選び方(GET_MAP_MON_MINIMAP_IMAGENAME)にする。
-- 小さい点(isDot)は雑魚、アイコン付きはボスなど。
function Archeology_helper_draw_mon(map_pic, handle, mon)
    local size = mon.is_dot and 6 or 16
    local mon_pic = map_pic:CreateOrGetControl("picture", "_MONPOS_" .. handle, 0, 0, size, size)
    AUTO_CAST(mon_pic)
    mon_pic:SetImage(mon.image)
    mon_pic:SetEnableStretch(1)
    mon_pic:EnableHitTest(0)
    local map_prop = session.GetCurrentMapProp()
    local pos = map_prop:WorldPosToMinimapPos(mon.x, mon.z, map_pic:GetWidth(), map_pic:GetHeight())
    mon_pic:SetOffset(pos.x - size / 2, pos.y - size / 2)
    mon_pic:ShowWindow(1)
end

function Archeology_helper_MON_MINIMAP(frame, msg, arg_str, arg_num, info)
    if not info or not g.aoh_settings or not Archeology_helper_mon_enabled() then
        return
    end
    -- type 0 はプレイヤー。対象マップ以外に居るときは描く先が無い
    if info.type == 0 then
        return
    end
    local map_pic = Archeology_helper_current_map_pic()
    if not map_pic then
        return
    end
    g.aoh_mons = g.aoh_mons or {}
    local handle = tostring(info.handle)
    local mon = g.aoh_mons[handle]
    if not mon then
        local image = "fullred"
        if GET_MAP_MON_MINIMAP_IMAGENAME then
            local ok, name = pcall(function()
                return GET_MAP_MON_MINIMAP_IMAGENAME(info)
            end)
            if ok and type(name) == "string" and name ~= "" and name ~= "None" then
                image = name
            end
        end
        if not g.aoh_mon_logged and
            g.vlog("archeology_helper: MON_MINIMAP handle=%s type=%s isDot=%s image=%s", handle,
                tostring(info.type), tostring(info.isDot), image) then
            g.aoh_mon_logged = true
        end
        mon = {
            image = image,
            is_dot = info.isDot == true
        }
        g.aoh_mons[handle] = mon
    end
    mon.x, mon.z = info.x, info.z
    Archeology_helper_draw_mon(map_pic, handle, mon)
end

function Archeology_helper_MON_MINIMAP_END(frame, msg, arg_str, handle)
    if not g.aoh_mons then
        return
    end
    handle = tostring(handle)
    g.aoh_mons[handle] = nil
    local map_pic = Archeology_helper_current_map_pic()
    if map_pic and GET_CHILD(map_pic, "_MONPOS_" .. handle) then
        map_pic:RemoveChild("_MONPOS_" .. handle)
        map_pic:Invalidate()
    end
end

-- 位置の追従と、END を取りこぼした敵の掃除(素の _MONPIC_AUTOUPDATE と同じ役)
function Archeology_helper_mon_update(map_pic)
    if not g.aoh_mons then
        return 1
    end
    local map_prop = session.GetCurrentMapProp()
    for handle, mon in pairs(g.aoh_mons) do
        local actor = world.GetActor(tonumber(handle))
        if not actor or not Archeology_helper_mon_enabled() then
            g.aoh_mons[handle] = nil
            map_pic:RemoveChild("_MONPOS_" .. handle)
        else
            local mon_pic = GET_CHILD(map_pic, "_MONPOS_" .. handle)
            if mon_pic then
                -- 位置の取り方は sub_map の Sub_map_monpic_auto_update と同じ(座標の入れ物をそのまま渡す)
                local pos = map_prop:WorldPosToMinimapPos(actor:GetPos(), map_pic:GetWidth(), map_pic:GetHeight())
                mon_pic:SetOffset(pos.x - mon_pic:GetWidth() / 2, pos.y - mon_pic:GetHeight() / 2)
            end
        end
    end
    return 1
end

-- いつ届くのかが分かっていないので、記録は消さずにログだけ出す(素は全体マップの輪を消している)。
function Archeology_helper_ARCHE_SEARCH_RESET(frame, msg, arg_str, arg_num)
    g.vlog("archeology_helper: ARCHE_SEARCH_RESET arg_str=%s arg_num=%s map=%s", tostring(arg_str),
        tostring(arg_num), session.GetMapName())
end

function Archeology_helper_TARGETSPACE_PRECHECK(my_frame, my_msg)
    local handle = g.get_event_args(my_msg)
    local actor = world.GetActor(handle)
    if not actor then
        return
    end
    local map_name = session.GetMapName()
    if not g.aoh_settings.map_info[map_name] then
        return
    end
    g.vlog("archeology_helper: TARGETSPACE_PRECHECK %s で ActorType=%s", map_name, tostring(actor:GetType()))
    if actor:GetType() == 155003 then
        local map_info = g.aoh_settings.map_info[map_name]
        map_info.markers = {}
        -- 1 つの地点で何度も来るので、回数を足さずに「いま探している地点の番号」(調査結果の target_key の
        -- _pos_<n>)へそろえる。足していたころは 2 つ目の地点で 4 に届き、途中で完了扱いになった
        local pos_index = tonumber(string.match(map_info.target_key or "", "_pos_(%d+)"))
        if pos_index and pos_index > (map_info.get_count or 0) then
            map_info.get_count = pos_index
        end
        g.vlog("archeology_helper: %s の地点に触れた (%d/%d)", map_name, map_info.get_count or 0,
            Archeology_helper_point_count())
        Archeology_helper_save_settings()
        Archeology_helper_frame_init()
        -- 依頼が終わったか(と「全てのMAPの発掘が完了しました」)は、ダンジョンを終えた後にゲームの記録で決める
        -- (Archeology_helper_try_ask_end)
    end
end

function Archeology_helper_MAP_CHARACTER_UPDATE()
    local au_map = ui.GetFrame(addon_name_lower .. "au_map")
    if not au_map then
        return
    end
    local map_pic = GET_CHILD_RECURSIVELY(au_map, "map_pic" .. g.map_name)
    local my = GET_CHILD_RECURSIVELY(au_map, "my")
    if not map_pic or not my then
        return
    end
    AUTO_CAST(map_pic)
    AUTO_CAST(my)
    Archeology_helper_char_update(my, map_pic)
end

function Archeology_helper_MISSION_ACCEPT_RESULT(frame, msg, arg_str, arg_num)
    if not Archeology_helper_active() then
        return
    end
    g.vlog("archeology_helper: ARCHEOLOGY_MISSION_ACCEPT_RESULT arg_str=%s arg_num=%s", tostring(arg_str),
        tostring(arg_num))
    if arg_str ~= "SUCCESS" then
        return
    end
    g.aoh_settings.count = 0
    g.aoh_settings.is_archeology = true
    g.aoh_settings.map_info = {}
    g.aoh_settings.end_asked = nil
    g.aoh_settings.end_pending = nil -- 旧版の控え(今は使わない)
    g.aoh_settings.end_result = nil
    -- 鑑定した遺物の NEW の印は、次の依頼を受けた時点で「もう見た」ものとして下ろす
    if next(g.aoh_settings.relic_new_guids or {}) then
        g.aoh_settings.relic_new_guids = {}
        Archeology_helper_relic_redraw_request()
    end
    Archeology_helper_save_settings()
    g.aoh_display = 0
    ui.DestroyFrame(addon_name_lower .. "au_map")
    -- 対象マップはアカウントのプロパティに後から入るので、少し待ってから描く
    local _nexus_addons_p = ui.GetFrame("_nexus_addons_p")
    _nexus_addons_p:RunUpdateScript("Archeology_helper_frame_init", 1.0)
    -- 対象マップへのトークンワープ。素の WORLDMAP2_TOKEN_WARP が確認を出すので、こちらでは聞かない。
    -- 対象マップが入るのを待つため、パネルを描き直すより少し後にする。
    if (g.aoh_settings.accept_warp or 1) == 1 then
        ReserveScript("Archeology_helper_accept_tokenwarp()", 1.5)
    end
end

-- 依頼を受けた直後に、まだ掘り終えていない最初の対象マップへトークンワープする。
-- トークンが無い利用者だと素の WORLDMAP2_TOKEN_WARP が毎回「トークン利用者だけ」と出すので、
-- 素と同じ条件(IsPremiumState(ITEM_TOKEN) / Premium_Nexon)で先に見て、黙って抜ける
function Archeology_helper_accept_tokenwarp()
    if session.loginInfo.IsPremiumState(ITEM_TOKEN) == false and
        IsBuffApplied(GetMyPCObject(), "Premium_Nexon") ~= "YES" then
        g.vlog("archeology_helper: トークンが無いので依頼の対象マップへトークンワープしない")
        return
    end
    for _, map in ipairs(Archeology_helper_active_maps()) do
        if not Archeology_helper_is_map_done(map) then
            g.vlog("archeology_helper: 依頼を受けたので %s へトークンワープする(CD=%s)", map.name,
                tostring(GET_TOKEN_WARP_COOLDOWN()))
            WORLDMAP2_TOKEN_WARP(map.name)
            return
        end
    end
    g.vlog("{#FF6347}archeology_helper: 依頼を受けたが対象マップがまだ入っていないのでトークンワープしない{/}")
end

function Archeology_helper_frame_init(_nexus_addons_p)
    g.map_name = session.GetMapName()
    -- 敵の控えは今いるマップのものだけ。マップを移ったら前のマップの敵は捨てる
    if g.aoh_mons_map ~= g.map_name then
        g.aoh_mons = {}
        g.aoh_mons_map = g.map_name
    end
    local maps = Archeology_helper_active_maps()
    g.aoh_settings.is_archeology = Archeology_helper_in_progress()
    -- 自動で畳むのは、起動して最初に描くときに依頼が無かった場合だけ。
    -- 依頼が終わった瞬間には畳まない(終わったら「クラペダへ」を押すので、畳むと開き直す手間が要る)。
    -- 描き直すたびに畳むと、開き直したパネルがマップを移るたびに勝手に閉じてしまう。
    if g.aoh_drawn_once == nil then
        g.aoh_drawn_once = true
        if not g.aoh_settings.is_archeology then
            local tries, max_tries = Archeology_helper_try_info()
            g.vlog("archeology_helper: 依頼が無いので畳んで始める(対象マップ=%d 試行=%d/%d)", #maps, tries, max_tries)
            g.aoh_display = 1
        end
    end
    -- 対象マップが 1 つの依頼(Lv530 以上)は地図を大きく出す
    -- 幅は地図に合わせる(上の 2 段の表示とボタンは地図の幅に収める)。
    -- 1 段目: ＋/− とトークンワープの CD、右端に「クラペダへ」「Base」
    -- 2 段目: 試行回数・許可証・状態
    local cell = #maps == 1 and 320 or 198
    local top = 44
    g.aoh_panel_w = math.max(#maps * (cell + 2) - 2, 320)
    g.aoh_panel_h = top + cell + 20
    local au_map = ui.CreateNewFrame("notice_on_pc", addon_name_lower .. "au_map", 0, 0, 0, 0)
    AUTO_CAST(au_map)
    au_map:SetSkinName("None")
    au_map:SetLayerLevel(94)
    au_map:EnableHittestFrame(1)
    au_map:EnableMove(1)
    au_map:ShowTitleBar(0)
    au_map:RemoveAllChild()
    au_map:SetPos(g.aoh_settings.x or 670, g.aoh_settings.y or 70)
    au_map:SetEventScript(ui.LBUTTONUP, "Archeology_helper_frame_save")
    -- 上の 2 段の下敷き。地図と同じ色で、地図と同じ幅にして 1 枚のパネルに見せる
    local header_bg = au_map:CreateOrGetControl("picture", "header_bg", 0, 0, g.aoh_panel_w, top)
    AUTO_CAST(header_bg)
    header_bg:SetImage("fullwhite")
    header_bg:SetEnableStretch(1)
    header_bg:SetColorTone("AA696969")
    header_bg:SetAlpha(50)
    header_bg:EnableHitTest(0)
    local point_count = Archeology_helper_point_count()
    local my_handle = session.GetMyHandle()
    for disp_count, map in ipairs(maps) do
        local map_name = map.name
        local map_cls = GetClass("Map", map_name)
        if not g.aoh_settings.map_info[map_name] then
            g.aoh_settings.map_info[map_name] = {
                get_count = 0
            }
        end
        local map_info = g.aoh_settings.map_info[map_name]
        local gbox = au_map:CreateOrGetControl("picture", "gbox" .. map_name, (disp_count - 1) * (cell + 2), top, cell,
            cell + 20)
        AUTO_CAST(gbox)
        gbox:SetImage("fullwhite")
        gbox:SetEnableStretch(1)
        gbox:SetColorTone("AA696969")
        gbox:SetAlpha(50)
        local title = gbox:CreateOrGetControl("richtext", "title", 5, 5)
        AUTO_CAST(title)
        title:SetText("{ol}{s13}" .. map_cls.Name)
        local got = map.complete and point_count or math.min(map_info.get_count or 0, point_count)
        for j = 0, point_count - 1 do
            local mark = gbox:CreateOrGetControl("richtext", "mark" .. j, title:GetWidth() + 15 + j * 15, 5)
            AUTO_CAST(mark)
            if got > j then
                mark:SetText("{ol}{#00FF00}●")
            else
                mark:SetText("{ol}{#808080}●")
            end
        end
        -- 輪は地図より大きくなることがある(遠いほど大きい)ので、groupbox で切り取る
        local clip = gbox:CreateOrGetControl("groupbox", "clip" .. map_name, 0, 20, cell, cell)
        AUTO_CAST(clip)
        clip:SetSkinName("None")
        clip:EnableScrollBar(0)
        clip:EnableHitTest(0)
        local map_pic = clip:CreateOrGetControl("picture", "map_pic" .. map_name, 0, 0, cell, cell)
        AUTO_CAST(map_pic)
        map_pic:SetEnableStretch(1)
        map_pic:EnableHitTest(0)
        Archeology_helper_set_minimap(map_pic, map_name)
        Archeology_helper_draw_markers(map_pic, map_name)
        if g.map_name == map_name then
            -- RemoveAllChild で消えた敵を控えから描き直し、位置の追従と消え残りの掃除を回す
            for handle, mon in pairs(g.aoh_mons or {}) do
                Archeology_helper_draw_mon(map_pic, handle, mon)
            end
            map_pic:RunUpdateScript("Archeology_helper_mon_update", 0.5)
        end
        if g.map_name == map_name then
            local my = map_pic:CreateOrGetControl("picture", "my", 0, 0, 15, 15)
            AUTO_CAST(my)
            my:ShowWindow(0)
            my:SetImage("minimap_leader")
            my:SetEnableStretch(1)
            Archeology_helper_char_update(my, map_pic)
        end
        local buff_info = info.GetBuff(my_handle, 70002)
        local image_name = ""
        if buff_info and GET_TOKEN_WARP_COOLDOWN() == 0 then
            image_name = "{img worldmap2_token_gold 30 30} {@st101lightbrown_16}"
        else
            image_name = "{img worldmap2_token_gray 30 30} {@st101lightbrown_16}"
        end
        local token = gbox:CreateOrGetControl("button", "token" .. disp_count, 0, 0, 30, 30)
        AUTO_CAST(token)
        token:SetGravity(ui.RIGHT, ui.TOP)
        token:SetSkinName("None")
        token:SetText(image_name)
        token:SetUserValue("MAP_NAME", map_name)
        token:SetEventScript(ui.LBUTTONUP, "Archeology_helper_tokenwarp")
    end
    local display = au_map:CreateOrGetControl("picture", "display", 0, 0, 20, 20)
    AUTO_CAST(display)
    display:SetEnableStretch(1)
    display:EnableHitTest(1)
    local image = ""
    if not g.aoh_display or g.aoh_display == 0 then
        g.aoh_display = 0
        au_map:Resize(g.aoh_panel_w, g.aoh_panel_h)
        au_map:SetLayerLevel(94)
        image = "btn_minus"
    elseif g.aoh_display == 1 then
        image = "btn_plus"
        au_map:Resize(20, 20)
        au_map:SetLayerLevel(11)
    end
    display:SetImage(image)
    display:SetEventScript(ui.LBUTTONDOWN, "Archeology_helper_display_down")
    display:SetEventScript(ui.LBUTTONUP, "Archeology_helper_frame_toggle")
    display:SetEventScript(ui.RBUTTONUP, "Archeology_helper_setting_frame")
    display:SetTextTooltip("{ol}left-click: Display / hide{nl}right-click: settings")
    local cool_down = au_map:CreateOrGetControl("richtext", "cool_down", 20, 0)
    AUTO_CAST(cool_down)
    local cd = GET_TOKEN_WARP_COOLDOWN()
    local minutes = math.floor(cd / 60)
    local seconds = cd % 60
    local timer = string.format("%d:%02d", minutes, seconds)
    cool_down:SetText("{ol}{#FFFFFF}TokenWarp CD: " .. timer)
    cool_down:RunUpdateScript("Archeology_helper_tokenwarp_cd", 1.0)
    local tries, max_tries = Archeology_helper_try_info()
    local count_text = au_map:CreateOrGetControl("richtext", "count_text", 0, 22)
    AUTO_CAST(count_text)
    count_text:SetText("{ol}" .. tries .. "/" .. max_tries)
    local x = count_text:GetWidth()
    local slot = au_map:CreateOrGetControl('slot', 'slot', x + 10, 22, 20, 20)
    AUTO_CAST(slot)
    local item_cls = GetClass('Item', g.aoh.permit_item)
    if item_cls then
        SET_SLOT_ITEM_CLS(slot, item_cls)
    end
    local item_count = au_map:CreateOrGetControl("richtext", "item_count", x + 35, 22)
    AUTO_CAST(item_count)
    local arc_text = au_map:CreateOrGetControl("richtext", "arc_text", x + 100, 22)
    AUTO_CAST(arc_text)
    local msg = ""
    if g.aoh_settings.is_archeology == true then
        msg = g.lang == "Japanese" and "{ol}{#FF0000}※進行中" or "{ol}{#FF0000}In Progress"
    else
        msg = g.lang == "Japanese" and "{ol}{#FF0000}※終了" or "{ol}{#FF0000}Ended"
    end
    arc_text:SetText(msg)
    local home_btn = au_map:CreateOrGetControl("button", "home_btn", g.aoh_panel_w - 117, 0, 65, 20)
    AUTO_CAST(home_btn)
    home_btn:SetText(g.lang == "Japanese" and "{ol}{s12}クラペダへ" or "{ol}{s12}Klaipeda")
    home_btn:SetTextTooltip(g.lang == "Japanese" and
                                "{ol}依頼の NPC が居るクラペダへ戻ります{nl}トークンワープは使いません(クエストワープ / ワープスクロール){nl}着いたら NPC の前へ移動します(クラペダに居るときは NPC の前へ移動だけ){nl}使うクエスト・NPC への移動は設定で選べます" or
                                "{ol}Return to Klaipeda, where the mission NPC is{nl}Does not use token warp (quest warp / warp scroll){nl}Moves to the NPC on arrival (only moves to the NPC if already in Klaipeda){nl}Quest and NPC move are configurable in settings")
    home_btn:SetEventScript(ui.LBUTTONUP, "Archeology_helper_go_home")
    local base_btn = au_map:CreateOrGetControl("button", "base_btn", g.aoh_panel_w - 50, 0, 50, 20)
    AUTO_CAST(base_btn)
    base_btn:SetText("{ol}{s12}Base")
    base_btn:SetEventScript(ui.LBUTTONUP, "Archeology_helper_frame_base_pos")
    Archeology_helper_save_settings()
    au_map:ShowWindow(1)
    return 0
end

-- 地図は霧の掛かっていない全体図(<マップ名>)を出す。"<マップ名>_fog" は踏破した所しか描かれず、
-- 行ったことのない所が抜ける。全体図は素の依頼の窓(archeology_mission.lua)と同じく
-- world.PreloadMinimap(名前, 512, false) で読み込む。読み込みは後から終わることがあるので、
-- 間に合わなければ霧の図を仮に出して、少し後に差し替える。
function Archeology_helper_set_minimap(map_pic, map_name)
    if ui.IsImageExist(map_name) == true then
        map_pic:SetImage(map_name)
        return
    end
    world.PreloadMinimap(map_name, 512, false)
    if ui.IsImageExist(map_name) == true then
        map_pic:SetImage(map_name)
        return
    end
    g.vlog("archeology_helper: %s の全体図が未読み込み。霧の図で仮に出して読み込みを待つ", map_name)
    map_pic:SetImage(map_name .. "_fog")
    map_pic:SetUserValue("AOH_MAP_NAME", map_name)
    map_pic:SetUserValue("AOH_RETRY", 0)
    map_pic:RunUpdateScript("Archeology_helper_minimap_retry", 0.3)
end

function Archeology_helper_minimap_retry(map_pic)
    local map_name = map_pic:GetUserValue("AOH_MAP_NAME")
    if ui.IsImageExist(map_name) == true then
        map_pic:SetImage(map_name)
        g.vlog("archeology_helper: %s の全体図に差し替えた", map_name)
        return 0
    end
    local retry = map_pic:GetUserIValue("AOH_RETRY") + 1
    map_pic:SetUserValue("AOH_RETRY", retry)
    if retry >= 10 then
        g.vlog("{#FF6347}archeology_helper: %s の全体図が読み込めなかった。霧の図のまま{/}", map_name)
        return 0
    end
    return 1
end

-- クラペダへ戻るときに試すクエストの並び。設定 home_quest が "auto" なら全部を順に、
-- クエスト ID なら そのクエストだけ、"none" ならクエストワープを使わない。
function Archeology_helper_home_quest_candidates()
    local setting = g.aoh_settings.home_quest or "auto"
    local list = {}
    for _, quest in ipairs(g.aoh.home_quests) do
        if setting == "auto" or tostring(quest.quest_id) == tostring(setting) then
            list[#list + 1] = quest
        end
    end
    return list
end

-- 依頼の NPC の前へ移動する。クラペダに居るときだけ。
function Archeology_helper_move_npc()
    if session.GetMapName() ~= g.aoh.home_map then
        g.vlog("archeology_helper: NPC へ移動しない(クラペダではない map=%s)", session.GetMapName())
        return
    end
    if world.GetLayer() ~= 0 then
        g.vlog("archeology_helper: NPC へ移動しない(レイヤー %d)", world.GetLayer())
        ui.SysMsg(ScpArgMsg("ThisLocalUseNot"))
        return
    end
    local name = g.lang == "Japanese" and "考古学者アイリーネ" or "Archeologist Airine"
    g.vlog("archeology_helper: NPC へ移動する dialog=%s", g.aoh.home_npc_dialog)
    FullScreenMenuMoveNpc(name, "NO", g.aoh.home_map, g.aoh.home_npc_dialog, "None", "YES")
end

-- マップを読み込むたびに呼ぶ。「クラペダへ」で出発してクラペダに着いたときだけ NPC へ移動する。
-- 着いた場所に関係なく印は 1 回で消す(途中で別のマップへ寄ったら、もう NPC へは動かさない)。
function Archeology_helper_arrive_home()
    local pending = g.aoh_npc_pending
    if not pending then
        return
    end
    g.aoh_npc_pending = nil
    local elapsed = imcTime.GetAppTime() - pending
    local map_name = session.GetMapName()
    g.vlog("archeology_helper: 「クラペダへ」の後のマップ読み込み map=%s 経過=%.1f 秒", map_name, elapsed)
    if map_name ~= g.aoh.home_map or elapsed > g.aoh.home_npc_wait then
        return
    end
    -- 読み込み直後はまだ移動を受け付けないことがあるので少し待つ
    ReserveScript("Archeology_helper_move_npc()", 1.5)
end

function Archeology_helper_go_home()
    local to_npc = (g.aoh_settings.home_npc or 1) == 1
    if session.GetMapName() == g.aoh.home_map then
        if to_npc then
            Archeology_helper_move_npc()
            return
        end
        ui.SysMsg(g.lang == "Japanese" and "既にクラペダに居ます" or "You are already in Klaipeda")
        return
    end
    local pc = GetMyPCObject()
    if ENABLE_WARP_CHECK(pc) == false then
        ui.SysMsg(ScpArgMsg("WarpBanBountyHunt"))
        return
    end
    for _, quest in ipairs(Archeology_helper_home_quest_candidates()) do
        local quest_cls = GetClassByType("QuestProgressCheck", quest.quest_id)
        if quest_cls then
            local result = SCR_QUEST_CHECK_C(pc, quest_cls.ClassName)
            local state = GET_QUEST_NPC_STATE(quest_cls, result)
            g.vlog("archeology_helper: クラペダへ クエスト %d result=%s state=%s", quest.quest_id, tostring(result),
                tostring(state))
            if result == quest.result and state == quest.state then
                g.aoh_npc_pending = to_npc and imcTime.GetAppTime() or nil
                QUESTION_QUEST_WARP(nil, nil, nil, quest.quest_id)
                return
            end
        end
    end
    if (g.aoh_settings.home_item or 1) == 1 then
        local inv_item = session.GetInvItemByType(g.aoh.home_item)
        if inv_item then
            local item_obj = GetIES(inv_item:GetObject())
            g.vlog("archeology_helper: クラペダへ ワープスクロールを使う(残り %d)", inv_item.count)
            g.aoh_npc_pending = to_npc and imcTime.GetAppTime() or nil
            if TRY_TO_USE_WARP_ITEM(inv_item, item_obj) ~= 1 then
                INV_ICON_USE(inv_item)
            end
            return
        end
    end
    ui.SysMsg(g.lang == "Japanese" and "トークン以外でクラペダへ戻る方法がありません" or
                  "There is no way to return to Klaipeda without token warp")
end

function Archeology_helper_home_quest_setting(value)
    g.aoh_settings.home_quest = value
    Archeology_helper_save_settings()
end

-- 設定の窓のチェック(アカウント共通の ON/OFF)。チェックの名前 = 設定のキー。
-- 切り替えた後にインベントリへ反映が要るものだけ、表(g.aoh.setting_after)で後処理を引く
--   relabel = 描かれている遺物の番号・NEW の印を付け直す(OFF にしたときは消す)
function Archeology_helper_setting_check(frame, ctrl)
    local key = ctrl:GetName()
    g.aoh_settings[key] = ctrl:IsChecked()
    Archeology_helper_save_settings()
    if g.aoh.setting_after[key] == "relabel" then
        Archeology_helper_relic_refresh(true)
    end
end

-- 描かれている遺物の番号・NEW の印を付け直す(Archeology_helper_relic_relabel)。
-- 新しいインベントリは固定の位置へ 1 スロットずつ描くので、印だけならインベントリ全体を描き直さなくてよい。
-- force = 設定を切り替えたとき(OFF にしたときも、出ている番号を消すために付け直す)
function Archeology_helper_relic_refresh(force)
    -- 番号・NEW の印のどちらも OFF なら、ログイン直後に付け直す必要は無い
    if not force and (g.aoh_settings.relic_slot or 1) ~= 1 and (g.aoh_settings.relic_new or 1) ~= 1 then
        return
    end
    if not Archeology_helper_active() then
        return
    end
    local count = Archeology_helper_relic_relabel()
    g.vlog("archeology_helper: 遺物の番号と NEW の印を付け直した (%d か所 / 番号=%s NEW=%s)", count,
        tostring(g.aoh_settings.relic_slot or 1), tostring(g.aoh_settings.relic_new or 1))
end

function Archeology_helper_setting_frame(au_map, display)
    local setting = ui.CreateNewFrame("notice_on_pc", addon_name_lower .. "archeology_helper_setting", 0, 0, 0, 0)
    setting:SetSkinName("test_frame_low")
    setting:EnableHittestFrame(1)
    setting:EnableHitTest(1)
    setting:SetLayerLevel(999)
    setting:RemoveAllChild()
    local title_text = setting:CreateOrGetControl('richtext', 'title_text', 20, 15, 50, 30)
    AUTO_CAST(title_text)
    title_text:SetText("{ol}Archeology Helper Config")
    local close = setting:CreateOrGetControl("button", "close", 0, 0, 20, 20)
    AUTO_CAST(close)
    close:SetImage("testclose_button")
    close:SetGravity(ui.RIGHT, ui.TOP)
    close:SetEventScript(ui.LBUTTONUP, "Archeology_helper_setting_frame_close")
    local gbox = setting:CreateOrGetControl("groupbox", "gbox", 10, 40, setting:GetWidth() - 20,
        setting:GetHeight() - 50) -- 945
    AUTO_CAST(gbox)
    gbox:EnableScrollBar(0)
    gbox:SetSkinName("test_frame_midle_light")
    local sta_check = gbox:CreateOrGetControl('checkbox', "sta_check", 10, 10, 30, 30)
    AUTO_CAST(sta_check)
    if not g.aoh_settings[g.cid] then
        g.aoh_settings[g.cid] = {
            sta_check = 0
        }
        Archeology_helper_save_settings()
    end
    sta_check:SetCheck(g.aoh_settings[g.cid].sta_check)
    sta_check:SetText(g.lang == "Japanese" and
                          "{ol}チェックするとスタミナ錠自動使用{nl}設定はキャラ毎です" or
                          "{ol}If checked, it will automatically use stamina pills{nl}Settings are per character")
    sta_check:SetEventScript(ui.LBUTTONUP, "Archeology_helper_setting_change")
    -- クラペダへ戻るときのクエストワープ
    local home_text = gbox:CreateOrGetControl('richtext', 'home_text', 10, 60)
    AUTO_CAST(home_text)
    home_text:SetText(g.lang == "Japanese" and "{ol}「クラペダへ」で使うクエストワープ" or
                          "{ol}Quest warp for the Klaipeda button")
    local home_list = gbox:CreateOrGetControl('droplist', 'home_list', 10, 85, 330, 20)
    AUTO_CAST(home_list)
    home_list:SetSkinName('droplist_normal')
    home_list:EnableHitTest(1)
    home_list:SetTextAlign("center", "center")
    local selected = 0
    home_list:AddItem(0, g.lang == "Japanese" and "{ol}自動(使えるものを順に)" or "{ol}Auto (first usable)", 0,
        "Archeology_helper_home_quest_setting('auto')")
    for i, quest in ipairs(g.aoh.home_quests) do
        local quest_cls = GetClassByType("QuestProgressCheck", quest.quest_id)
        local name = quest_cls and quest_cls.Name or tostring(quest.quest_id)
        local when = quest.state == "Start" and (g.lang == "Japanese" and "受注可能なとき" or "when acceptable") or
                         (g.lang == "Japanese" and "完了可能なとき" or "when completable")
        home_list:AddItem(i, "{ol}" .. name .. " (" .. when .. ")", 0,
            string.format("Archeology_helper_home_quest_setting('%d')", quest.quest_id))
        if tostring(g.aoh_settings.home_quest) == tostring(quest.quest_id) then
            selected = i
        end
    end
    local none_index = #g.aoh.home_quests + 1
    home_list:AddItem(none_index, g.lang == "Japanese" and "{ol}使わない" or "{ol}Do not use", 0,
        "Archeology_helper_home_quest_setting('none')")
    if g.aoh_settings.home_quest == "none" then
        selected = none_index
    end
    home_list:SelectItem(selected)
    -- アカウント共通の ON/OFF(既定はどれも ON)。名前 = 設定のキー。切り替えは Archeology_helper_setting_check
    local width = math.max(sta_check:GetWidth(), 330)
    local y = 115
    for _, def in ipairs(g.aoh.setting_checks) do
        local check = gbox:CreateOrGetControl('checkbox', def.key, 10, y, 30, 30)
        AUTO_CAST(check)
        check:SetCheck(g.aoh_settings[def.key] or 1)
        check:SetText("{ol}" .. (g.lang == "Japanese" and def.jp or def.en))
        check:SetEventScript(ui.LBUTTONUP, "Archeology_helper_setting_check")
        width = math.max(width, check:GetWidth())
        y = y + 35
    end
    setting:Resize(width + 50, y + 60)
    gbox:Resize(setting:GetWidth() - 20, y + 10)
    setting:SetPos(g.settings_frame_pos(setting:GetWidth(), setting:GetHeight()))
    setting:ShowWindow(1)
    g.block_click_through(setting)
    g.esc_register_destroy(addon_name_lower .. "archeology_helper_setting")
end

function Archeology_helper_setting_change()
    g.aoh_settings[g.cid].sta_check = 1 - g.aoh_settings[g.cid].sta_check
    Archeology_helper_save_settings()
end

function Archeology_helper_setting_frame_close(setting)
    ui.DestroyFrame(setting:GetName())
end

function Archeology_helper_display_down(au_map, display)
    g.aoh_down_x, g.aoh_down_y = au_map:GetX(), au_map:GetY()
end

function Archeology_helper_frame_toggle(au_map, display)
    -- ＋/− をつかんでパネルを動かしたときも、離した瞬間にここへ来る。動いていたら移動として扱い、
    -- 開閉はしない(つかんで動かすと畳まれてしまう)。
    if g.aoh_down_x and (au_map:GetX() ~= g.aoh_down_x or au_map:GetY() ~= g.aoh_down_y) then
        g.vlog("archeology_helper: ＋/− をつかんで動かしただけなので開閉しない")
        g.aoh_down_x, g.aoh_down_y = nil, nil
        Archeology_helper_frame_save(au_map)
        return
    end
    g.aoh_down_x, g.aoh_down_y = nil, nil
    g.vlog("archeology_helper: ＋/− を押した(%s)", (not g.aoh_display or g.aoh_display == 1) and "開く" or "畳む")
    if not g.aoh_display or g.aoh_display == 1 then
        display:SetImage("btn_minus")
        g.aoh_display = 0
        au_map:Resize(g.aoh_panel_w or 620, g.aoh_panel_h or 240)
    else
        display:SetImage("btn_plus")
        g.aoh_display = 1
        au_map:Resize(20, 20)
    end
end

function Archeology_helper_frame_save(au_map)
    g.aoh_settings.x = au_map:GetX()
    g.aoh_settings.y = au_map:GetY()
    Archeology_helper_save_settings()
end

function Archeology_helper_frame_base_pos(au_map, base_btn)
    g.aoh_settings.x = 670
    g.aoh_settings.y = 70
    Archeology_helper_save_settings()
    Archeology_helper_frame_init()
end

-- 輪の絵は素の全体マップと同じもの(大きさに応じて解像度を選ぶ)。無いクライアントでは旧来の丸。
function Archeology_helper_ring_image(size)
    local name = "archeology_survey_ring_1024"
    if size <= 128 then
        name = "archeology_survey_ring_128"
    elseif size <= 256 then
        name = "archeology_survey_ring_256"
    elseif size <= 512 then
        name = "archeology_survey_ring_512"
    end
    if ui.IsImageExist(name) == false then
        return "questmap"
    end
    return name
end

-- 調べた位置を中心に、素の全体マップと同じ大きさの輪を描く
-- (直径 = 輪の大きさ * MINIMAP_LOC_MULTI * 地図の幅 / WORLD_SIZE。map.lua の DRAW_ARCHEOLOGY_SURVEY_CIRCLES)。
function Archeology_helper_draw_markers(map_pic, map_name)
    local map_info = g.aoh_settings.map_info[map_name]
    local markers = map_info and map_info.markers or {}
    if #markers == 0 then
        return
    end
    local map_prop = geMapTable.GetMapProp(map_name)
    if not map_prop then
        return
    end
    local w, h = map_pic:GetWidth(), map_pic:GetHeight()
    local loc_multi = MINIMAP_LOC_MULTI or 4
    local world_size = WORLD_SIZE or 10240
    for _, m in ipairs(markers) do
        if m.wx and m.wz and m.draw then
            local pos = map_prop:WorldPosToMinimapPos(m.wx, m.wz, w, h)
            local range_x = m.draw * loc_multi * w / world_size
            local range_y = m.draw * loc_multi * h / world_size
            local ring = map_pic:CreateOrGetControl('picture', "circle" .. m.count, pos.x - range_x / 2,
                pos.y - range_y / 2, range_x, range_y)
            AUTO_CAST(ring)
            ring:SetImage(Archeology_helper_ring_image(math.max(range_x, range_y)))
            ring:SetEnableStretch(1)
            ring:SetColorTone(m.color)
            ring:SetAlpha(65)
            ring:EnableHitTest(0)
            ring:ShowWindow(1)
            local text_color = string.sub(m.color, 3)
            local marker_text = map_pic:CreateOrGetControl('richtext', "text" .. m.count, 0, 0)
            AUTO_CAST(marker_text)
            marker_text:SetText("{ol}{#" .. text_color .. "}{s14}" .. m.count)
            marker_text:SetOffset(pos.x - (marker_text:GetWidth() / 2), pos.y - (marker_text:GetHeight() / 2))
            marker_text:EnableHitTest(0)
        end
    end
end

-- 依頼の状態(各マップの完了・試行回数)を 1 つの文字列にする。サーバーが後から書き換えるので、
-- 変わったら描き直すための比較に使う。
function Archeology_helper_state_key()
    local acc_obj = GetMyAccountObj()
    if not acc_obj then
        return ""
    end
    local parts = {tostring(TryGetProp(acc_obj, "archeology_try_count", 0))}
    for _, map in ipairs(Archeology_helper_active_maps()) do
        parts[#parts + 1] = map.name .. "=" .. (map.complete and "1" or "0")
    end
    return table.concat(parts, ";")
end

function Archeology_helper_tokenwarp_cd(cool_down)
    -- 最後の地点を掘ったときなど、完了の印はサーバーから少し遅れて届く。届いたら描き直す
    -- (この更新処理の持ち主ごと作り直すので、その場では呼ばずに予約する)。
    local state_key = Archeology_helper_state_key()
    if g.aoh_state_key and g.aoh_state_key ~= state_key then
        g.vlog("archeology_helper: 依頼の状態が変わった %s -> %s。描き直す", g.aoh_state_key, state_key)
        g.aoh_state_key = state_key
        ReserveScript("Archeology_helper_frame_init()", 0.01)
        return 0
    end
    g.aoh_state_key = state_key
    local cd = GET_TOKEN_WARP_COOLDOWN()
    local minutes = math.floor(cd / 60)
    local seconds = cd % 60
    local timer = string.format("%d:%02d", minutes, seconds)
    cool_down:SetText("{ol}{#FFFFFF}TokenWarp CD: " .. timer)
    local my_handle = session.GetMyHandle()
    local au_map = cool_down:GetTopParentFrame()
    for i = 1, (max_archeology_map_count or 3) do
        local buff_info = info.GetBuff(my_handle, 70002)
        local image_name = ""
        if buff_info and GET_TOKEN_WARP_COOLDOWN() == 0 then
            image_name = "{img worldmap2_token_gold 30 30} {@st101lightbrown_16}"
        else
            image_name = "{img worldmap2_token_gray 30 30} {@st101lightbrown_16}"
        end
        local token = GET_CHILD_RECURSIVELY(au_map, "token" .. i)
        if token then
            AUTO_CAST(token)
            token:SetText(image_name)
        end
    end
    local slot = GET_CHILD(au_map, "slot")
    local icon = slot:GetIcon()
    if not icon then
        icon = CreateIcon(slot)
    end
    local item_count = GET_CHILD(au_map, "item_count")
    local inv_item = session.GetInvItemByName(g.aoh.permit_item)
    if inv_item then
        icon:SetColorTone('FFFFFFFF')
        item_count:SetText("{ol}(" .. inv_item.count .. ")")
    else
        icon:SetColorTone('FFFF0000')
        item_count:SetText("{ol}(0)")
    end
    return 1
end

function Archeology_helper_char_update(my, map_pic)
    local my_handle = session.GetMyHandle()
    local pos = info.GetPositionInMap(my_handle, map_pic:GetWidth(), map_pic:GetHeight())
    my:SetOffset(pos.x - my:GetWidth() / 2, pos.y - my:GetHeight() / 2)
    local map_prop = session.GetCurrentMapProp()
    local angle = info.GetAngle(my_handle) - map_prop.RotateAngle
    my:SetAngle(angle)
    my:ShowWindow(1)
    map_pic:Invalidate()
end

function Archeology_helper_tokenwarp(frame, ctrl)
    local map_name = ctrl:GetUserValue("MAP_NAME")
    if map_name ~= "None" then
        WORLDMAP2_TOKEN_WARP(map_name)
    end
end
-- 遺物 1 つが入る展示のスロット(g.aoh.exhibit_slots の 1 件)。遺物でなければ nil。
-- 遺物の ClassName は「系統名 + 等級(_N / _M / _R)」で、系統名から archeology_base_list の行を引く
-- (素の GET_ARCEX_SLOT_INFO_BY_ITEM_CLASS と同じ引き方)。
function Archeology_helper_relic_slot_of(class_name)
    if type(class_name) ~= "string" or string.sub(class_name, 1, 4) ~= "Arc_" then
        return nil
    end
    if not (shared_archeology and shared_archeology.get_base_profile and GET_ARCHEOLOGY_RELIC_FAMILY_CLASS_NAME) then
        return nil
    end
    local profile = shared_archeology.get_base_profile(GET_ARCHEOLOGY_RELIC_FAMILY_CLASS_NAME(class_name))
    return profile and g.aoh.exhibit_slots[profile.exhibitSlotType or "None"]
end

-- 鑑定した遺物の左上に NEW の印(N)を出す。番号と同じく、使い回されたスロットでは消す。
function Archeology_helper_relic_new_label(slot, inv_item)
    local name = "aoh_relic_new"
    local is_new = (g.aoh_settings.relic_new or 1) == 1 and inv_item and
                       (g.aoh_settings.relic_new_guids or {})[inv_item:GetIESID()]
    if not is_new then
        if GET_CHILD(slot, name) then
            DESTROY_CHILD_BYNAME(slot, name)
        end
        return
    end
    local label = slot:CreateOrGetControl("richtext", name, 0, 0, 16, 16)
    AUTO_CAST(label)
    label:SetGravity(ui.LEFT, ui.TOP)
    -- 新しいインベントリは左上に素の印(NEW / 装備を外した 等。_INV_FIXED_SET_SLOT_BADGE の invSlotState)を
    -- 出すので、出ているときはその下に置く(INV_ICON_SETINFO の後に付けるので、素の印はもう描かれている)
    local badge = GET_CHILD(slot, "invSlotState")
    local top = (badge and badge:IsVisible() == 1) and (badge:GetY() + badge:GetHeight()) or 2
    label:SetMargin(4, top, 0, 0)
    label:EnableHitTest(0) -- 掴む・右クリックはスロットへ通す
    label:SetText("{ol}{s16}{#FFFF33}N")
    g.aoh_inventory_touched = true
end

-- 鑑定が終わった遺物(素の ON_ARCHEOLOGY_IDENTIFY_FINISHED と同じく、3 つ目に GUID が来る)。
-- 鑑定はアイテムを作り直さず同じ GUID の遺物に効果を足すので、GUID で覚える
function Archeology_helper_IDENTIFY_FINISHED(frame, msg, guid)
    if not Archeology_helper_active() then
        return
    end
    g.vlog("archeology_helper: ARCHEOLOGY_IDENTIFY_FINISHED guid=%s", tostring(guid))
    if type(guid) ~= "string" or guid == "" or guid == "None" then
        return
    end
    g.aoh_settings.relic_new_guids = g.aoh_settings.relic_new_guids or {}
    if not g.aoh_settings.relic_new_guids[guid] then
        g.aoh_settings.relic_new_guids[guid] = true
        Archeology_helper_save_settings()
    end
    Archeology_helper_relic_redraw_request()
end

-- 鑑定の成功(素の ON_SUCCESS_ARCH_IDENTIFY と同じメッセージ)。GUID は載らないので、
-- 鑑定の窓に置いている遺物(素が ITEM_GUID に控えている)を印の対象にする。
-- ARCHEOLOGY_IDENTIFY_FINISHED だけでは実機で一度も届かなかったので、こちらでも拾う
function Archeology_helper_IDENTIFY_SUCCESS(frame, msg, arg_str, arg_num)
    if not Archeology_helper_active() then
        return
    end
    local identify = ui.GetFrame("archeology_identify")
    local guid = identify and identify:GetUserValue("ITEM_GUID")
    g.vlog("archeology_helper: SUCCESS_ARCH_IDENTIFY guid=%s", tostring(guid))
    Archeology_helper_IDENTIFY_FINISHED(frame, msg, guid)
end

-- 展示・分解・売却などでインベントリから無くなった遺物は印の控えからも消す
function Archeology_helper_relic_new_remove(frame, msg, guid)
    if not Archeology_helper_active() then
        return
    end
    local guids = g.aoh_settings.relic_new_guids
    if guids and type(guid) == "string" and guids[guid] then
        guids[guid] = nil
        Archeology_helper_save_settings()
    end
end

-- 遺物の表示(番号・NEW の印・並び)を描き直す。鑑定は続けて行うので、まとめて 1 回にする
function Archeology_helper_relic_redraw_request()
    if g.aoh_relic_redraw_pending then
        return
    end
    g.aoh_relic_redraw_pending = true
    ReserveScript("Archeology_helper_relic_redraw()", 0.5)
end

function Archeology_helper_relic_redraw()
    g.aoh_relic_redraw_pending = nil
    Archeology_helper_relic_refresh(true)
end

-- 祭壇ランク上昇の窓は、使用数を 1 で開く(素の EXCUTE_EXHIBITION_RANKUP)。素が開いた後に、
-- 素が窓に出した「使用可能数: 1〜<最大>」(rankup_range の max)を読んで入れ直す。
-- 式やコインのアイテム ID を写すと、パッチで変わったときに黙って効かなくなるので、素の計算結果を使う
function Archeology_helper_EXCUTE_EXHIBITION_RANKUP(frame, ctrl, arg_str, arg_num)
    local results = {g.FUNCS["EXCUTE_EXHIBITION_RANKUP"](frame, ctrl, arg_str, arg_num)}
    if not Archeology_helper_active() then
        return table.unpack(results)
    end
    local ok, err = pcall(function()
        local exhibition = ui.GetFrame("archeology_exhibition")
        local dialog = exhibition and GET_CHILD_RECURSIVELY(exhibition, "rankup_overlay")
        if not dialog or dialog:IsVisible() == 0 then
            return
        end
        local range = GET_CHILD_RECURSIVELY(dialog, "rankup_range")
        local maximum = range and range:IsVisible() == 1 and tonumber(range:GetTextByKey("max")) or 0
        g.vlog("archeology_helper: 祭壇ランク上昇の使用数を最大へ → %s", tostring(maximum))
        if maximum < 1 then
            return
        end
        local count = GET_CHILD_RECURSIVELY(dialog, "rankup_count")
        -- 素は SetTextByKey で書式の控えを入れ直しているが、それでは欄の表示は変わらない
        -- (実機で 0 のままだった)。素の EXHIBITION_RANKUP_UPDATE は欄の GetText を読むので、欄へ直接書く
        count:SetTextByKey("count", "")
        count:SetTextByKey("count", tostring(maximum))
        AUTO_CAST(count)
        count:SetText(tostring(maximum))
        g.vlog("archeology_helper: 祭壇ランク上昇の欄 = %s", tostring(count:GetText()))
        EXHIBITION_RANKUP_UPDATE()
    end)
    if not ok then
        g.vlog("{#FF6347}archeology_helper: 祭壇ランク上昇の使用数を入れられなかった %s{/}", tostring(err))
    end
    return table.unpack(results)
end

-- インベントリのスロットの右上に、遺物が入る展示スロットの番号を出す。
-- スロットは別のアイテムへ使い回されるので、遺物でないときは前の番号を消す。
function Archeology_helper_relic_label(slot, inv_item)
    Archeology_helper_relic_new_label(slot, inv_item)
    local name = "aoh_relic_slot"
    local exhibit = nil
    if (g.aoh_settings.relic_slot or 1) == 1 and inv_item then
        local item_cls = GetClassByType("Item", inv_item.type)
        local class_name = item_cls and item_cls.ClassName
        exhibit = Archeology_helper_relic_slot_of(class_name)
        -- 判断材料は 1 回ずつだけ出す(インベントリの全スロットぶん通るので)
        if exhibit and not g.aoh_relic_logged then
            g.aoh_relic_logged = true
            g.vlog("archeology_helper: 遺物に番号を付けた 例 %s → %d", class_name, exhibit.index)
        elseif not exhibit and type(class_name) == "string" and string.sub(class_name, 1, 4) == "Arc_" and
            not g.aoh_relic_miss_logged then
            g.aoh_relic_miss_logged = true
            g.vlog("archeology_helper: Arc_ だが展示スロットが引けなかった 例 %s", class_name)
        end
    end
    if not exhibit then
        if GET_CHILD(slot, name) then
            DESTROY_CHILD_BYNAME(slot, name)
        end
        return
    end
    local label = slot:CreateOrGetControl("richtext", name, 0, 0, 16, 16)
    AUTO_CAST(label)
    label:SetGravity(ui.RIGHT, ui.TOP)
    -- 新しいインベントリはロックの印(itemlock)を右上に出す(素の INV_ICON_SETINFO)ので、出ているときはその下に置く
    local lock = GET_CHILD(slot, "itemlock")
    local top = (lock and lock:IsVisible() == 1) and (lock:GetY() + lock:GetHeight()) or 2
    label:SetMargin(0, top, 4, 0)
    label:EnableHitTest(0) -- 掴む・右クリックはスロットへ通す
    label:SetText(string.format("{ol}{s16}{#%s}%d", exhibit.color, exhibit.index))
    g.aoh_inventory_touched = true
end

-- 素の INV_ICON_SETINFO(インベントリの 1 スロットにアイテムを置く)の後に番号を足す。
-- インベントリを描くたびに全スロットぶん通るので、遺物でなければ ClassName の先頭だけ見て抜ける。
-- こちらで転ぶとインベントリの描画ごと止まるので pcall で包む。
-- 2026-12-25 のパッチで 7 つ目に描画の文脈(ctx。素の _INV_DRAW_CTX)が増えた。素が後からまた足しても
-- 落とさないよう、4 つ目以降はそのまま素へ渡す
function Archeology_helper_INV_ICON_SETINFO(frame, slot, inv_item, ...)
    local results = {g.FUNCS["INV_ICON_SETINFO"](frame, slot, inv_item, ...)}
    if not Archeology_helper_active() then
        return table.unpack(results)
    end
    local ok, err = pcall(Archeology_helper_relic_label, slot, inv_item)
    if not ok and not g.aoh_relic_label_err then
        g.aoh_relic_label_err = true -- スロットの数だけ出ないよう 1 回だけ
        g.vlog("{#FF6347}archeology_helper: 遺物のスロット番号を出せなかった %s{/}", tostring(err))
    end
    return table.unpack(results)
end
-- ===== インベントリの遺物(番号・NEW の印) =====
-- 2026-12-25 のパッチでインベントリがツリー型(カテゴリ → 区切り → slotset)から**固定の位置のバッグ型**に
-- 作り直された(addon.ipf/inventory/inventory.lua の冒頭「고정 칸」)。アイテムの位置(invIndex)がそのまま
-- バッグ(タブ)の何番目のスロットかを決め(INV_FIXED_TAB_OF_INDEX)、ドラッグで置いた先のスロットから
-- 位置を逆に引いて移動をサーバーへ送る(INV_FIXED_INDEX_OF_SLOT / INV_FIXED_MOVE)。
-- そのため、以前の「表示だけ並べ替える」「遺物を展示スロットごとのセクションに分ける」は、
-- 置いたスロットと実際の位置が食い違ってドラッグ・右クリックが別のアイテムに効いてしまうので移せない
-- (区切りを足す tree もない)。この 2 つは止めて、Archeology_helper_relic_layout_stopped_log で 1 回だけ知らせる。
-- 並びを変えたいときは、素の「整理」(INV_ORGANIZE_CHOOSE。実際に位置を動かす)を使ってもらう。
-- 番号と NEW の印は、素が 1 スロットずつ描く INV_ICON_SETINFO の後に足す形のまま使える。

-- 並べ替え・セクション分けを止めたことを 1 回だけ出す(以前の設定が ON のままでも OFF でも出す。
-- 設定の窓からチェックを外したので、利用者からは止まったことが見えないため)
function Archeology_helper_relic_layout_stopped_log()
    if g.aoh_layout_stopped_logged then
        return
    end
    g.aoh_layout_stopped_logged = true
    g.vlog(
        "{#FF6347}archeology_helper: 2026-12-25 のインベントリ刷新(固定の位置のバッグ型)で、遺物の並べ替えとセクション分けは使えなくなったので止めた(以前の設定 並べ替え=%s セクション=%s){/}",
        tostring(g.aoh_settings.relic_sort or 1), tostring(g.aoh_settings.relic_section or 1))
end

-- 遺物か(ClassName が Arc_ で始まる)
function Archeology_helper_is_relic(inv_item)
    if not inv_item then
        return false
    end
    local obj = GetIES(inv_item:GetObject())
    local class_name = TryGetProp(obj, "ClassName", "None")
    return type(class_name) == "string" and string.sub(class_name, 1, 4) == "Arc_"
end

-- インベントリに描かれている遺物のスロットに、番号と NEW の印を付け直す(素の描き直しは通さない)。
-- 印はこちらの子コントロール(aoh_relic_slot / aoh_relic_new)だけなので、素のスロットの中身には触らない。
-- only を渡すと、その GUID の遺物だけ(新しく入った遺物に印を付けるとき)。付け直したスロットの数を返す
function Archeology_helper_relic_relabel(only)
    local inventory = ui.GetFrame("inventory")
    if not inventory then
        return 0
    end
    local list = session.GetInvItemList()
    local guids = list:GetGuidList()
    local count = 0
    for i = 0, guids:Count() - 1 do
        local guid = guids:Get(i)
        if not only or only[guid] then
            local inv_item = list:GetItemByGuid(guid)
            if Archeology_helper_is_relic(inv_item) then
                -- 素の INV_GET_SLOT_BY_ITEMGUID は位置から引いたスロットを返す。まだ描かれていない
                -- (インベントリを組み立てる前)スロットに印を付けないよう、置かれているアイコンの GUID も見る
                local slot = INV_GET_SLOT_BY_ITEMGUID(guid, inventory)
                local icon = slot and slot:GetIcon()
                local info = icon and icon:GetInfo()
                if info and info:GetIESID() == guid then
                    Archeology_helper_relic_label(slot, inv_item)
                    count = count + 1
                end
            end
        end
    end
    return count
end

-- NEW の印を付け直す依頼。アイテムの増減は続けて来るので、まとめて 1 回にする
function Archeology_helper_relic_update_request()
    if not Archeology_helper_active() then
        return
    end
    -- 足し引きの結果が一覧へ反映されるのが遅れることがあるので、1.5 秒後にもう 1 回だけ見る
    if not g.aoh_relic_followup_pending then
        g.aoh_relic_followup_pending = true
        ReserveScript("Archeology_helper_relic_followup()", 1.5)
    end
    if g.aoh_relic_update_pending then
        return
    end
    g.aoh_relic_update_pending = true
    ReserveScript("Archeology_helper_relic_update()", 0.3)
end

-- アイテムの増減(INV_ITEM_ADD は 4 つ目に位置、INV_ITEM_REMOVE は 3 つ目に GUID)。
-- 遺物と関係ないアイテムの増減では見に行かない(拾う・使うたびに一覧を全部見るとカクつく)。
-- 以前は位置からインベントリの区分(GET_BASEID_CLS_BY_INVINDEX の TreeGroup)を引いていたが、
-- 区分は新しい素から消えた。素のフィルターと同じ INV_GET_ITEM_TAG(shared.ipf/script/inventory_item_tags.lua。
-- MarketCategory が Archeology_* なら 'Archeology')で見分ける
function Archeology_helper_relic_item_msg(frame, msg, arg_str, arg_num)
    if not Archeology_helper_active() then
        return
    end
    local relevant = false
    if msg == "INV_ITEM_ADD" then
        local inv_item = tonumber(arg_num) and session.GetInvItem(tonumber(arg_num))
        local obj = inv_item and GetIES(inv_item:GetObject())
        relevant = obj ~= nil and INV_GET_ITEM_TAG ~= nil and INV_GET_ITEM_TAG(obj) == "Archeology"
    else
        local char = g.aoh_settings[g.cid]
        relevant = char ~= nil and type(char.relic_known) == "table" and char.relic_known[arg_str] ~= nil
    end
    if relevant then
        Archeology_helper_relic_update_request()
    end
end

-- インベントリ全体の読み直し(素の INVENTORY_ON_MSG の INV_ITEM_LIST_GET。素はこの後 INV_FIXED_DRAW_ALL で
-- 全スロットを描き直す)。街へ戻ったときの報酬の精算など、1 個ずつの INV_ITEM_ADD で来ない増え方を拾う
function Archeology_helper_relic_list_msg(frame, msg, arg_str, arg_num)
    if not Archeology_helper_active() then
        return
    end
    Archeology_helper_relic_update_request()
end

function Archeology_helper_relic_followup()
    g.aoh_relic_followup_pending = nil
    if not g.aoh_relic_update_pending then
        Archeology_helper_relic_update()
    end
end

-- 足し引きの後の処理。新しく増えた遺物に NEW の印を付ける。
-- ReserveScript から呼ばれるので、転んでもエラーが見えない。pcall で包んでログへ出す
function Archeology_helper_relic_update()
    g.aoh_relic_update_pending = nil
    if not Archeology_helper_active() then
        return
    end
    local ok, added = pcall(Archeology_helper_relic_detect_new)
    if not ok then
        g.vlog("{#FF6347}archeology_helper: NEW の印 で失敗 %s{/}", tostring(added))
        return
    end
    if type(added) == "table" then
        local labeled = Archeology_helper_relic_relabel(added)
        g.vlog("archeology_helper: 新しく入った遺物のスロットに NEW の印を描いた (%d か所)", labeled)
    end
end

-- 素のインベントリが表示するアイテムか(素の INV_FIXED_DRAW_ALL と同じく個数が 1 以上・
-- MarketCategory が None でない(INV_IS_HIDDEN_ITEM の条件の 1 つ))。祭壇に展示した遺物は一覧に
-- 個数 0 で残ることがあり、これを数えると展示した遺物を新しいものと取り違える(2026-10-12 の実機)
function Archeology_helper_inv_item_shown(inv_item)
    if not inv_item or (inv_item.count or 0) <= 0 then
        return false
    end
    local obj = GetIES(inv_item:GetObject())
    return obj ~= nil and TryGetProp(obj, "MarketCategory", "None") ~= "None"
end

-- 新しくインベントリへ入った遺物を NEW にする。
-- 遺物はダンジョンの報酬として保管され、街へ戻ったときの精算でインベントリへ届く
-- (archeology_reward_vault)。精算のメッセージには GUID が無いので、**前に見た遺物の GUID の控え**
-- (キャラごとの relic_known)と比べて、無かったものを新しい遺物とする。
-- 控えが無い最初の 1 回は、今ある遺物を控えるだけで印は付けない(全部 NEW になってしまうので)。
-- 一覧は素の INV_FIXED_DRAW_ALL と同じく session.GetInvItemList() の GUID の一覧から引く
-- (以前の session.BuildInvItemSortedList は新しい素のどこからも使われなくなった)。
-- 印を付けた GUID の表を返す(付けなければ nil)
function Archeology_helper_relic_detect_new()
    local char = g.aoh_settings[g.cid]
    if not char then
        return nil
    end
    local list = session.GetInvItemList()
    local guid_list = list:GetGuidList()
    local now = {}
    for i = 0, guid_list:Count() - 1 do
        local inv_item = list:GetItemByGuid(guid_list:Get(i))
        if Archeology_helper_inv_item_shown(inv_item) then
            local obj = GetIES(inv_item:GetObject())
            local class_name = TryGetProp(obj, "ClassName", "None")
            if string.sub(class_name, 1, 4) == "Arc_" and GetClass("archeology_exhibition_item", class_name) then
                now[inv_item:GetIESID()] = true
            end
        end
    end
    local known = char.relic_known
    local added = {}
    local added_count = 0
    -- 祭壇を開いている間に入ったものは、展示から外して戻った遺物(戻るときに GUID が変わる)なので印を付けない
    local exhibition = ui.GetFrame("archeology_exhibition")
    local from_exhibition = exhibition ~= nil and exhibition:IsVisible() == 1
    if type(known) == "table" and (g.aoh_settings.relic_new or 1) == 1 and not from_exhibition then
        g.aoh_settings.relic_new_guids = g.aoh_settings.relic_new_guids or {}
        for guid in pairs(now) do
            if not known[guid] and not g.aoh_settings.relic_new_guids[guid] then
                g.aoh_settings.relic_new_guids[guid] = true
                added[guid] = true
                added_count = added_count + 1
            end
        end
    end
    -- 控えに足す遺物(控えに無い = 初めて見た)。控えは消えた遺物も残すので、消えた側は
    -- このセッションで前に見たインベントリ(g.aoh_relic_prev_now)と比べてログにだけ出す
    local plus = 0
    if type(known) == "table" then
        for guid in pairs(now) do
            if not known[guid] then
                plus = plus + 1
            end
        end
    end
    local changed = type(known) ~= "table" or plus > 0
    local prev = g.aoh_relic_prev_now
    if prev then
        local appeared, gone = {}, {}
        for guid in pairs(now) do
            if not prev[guid] then
                appeared[#appeared + 1] = guid
            end
        end
        for guid in pairs(prev) do
            if not now[guid] then
                gone[#gone + 1] = guid
            end
        end
        if #appeared > 0 or #gone > 0 then
            g.vlog("archeology_helper: 遺物の増減 +%d [%s] -%d [%s] 祭壇=%s", #appeared, table.concat(appeared, " "),
                #gone, table.concat(gone, " "), tostring(from_exhibition))
        end
    end
    g.aoh_relic_prev_now = now
    -- 控えには、無くなった遺物も残す(倉庫・取引・郵便から同じ GUID で戻ったときに NEW にしないため)。
    -- 増え続けないよう、2000 件を超えたら今ある遺物だけに戻す
    if changed then
        local merged = now
        if type(known) == "table" then
            merged = {}
            local size = 0
            for guid in pairs(known) do
                merged[guid] = true
                size = size + 1
            end
            for guid in pairs(now) do
                if not merged[guid] then
                    merged[guid] = true
                    size = size + 1
                end
            end
            if size > 2000 then
                merged = now
            end
        end
        char.relic_known = merged
        Archeology_helper_save_settings()
    end
    if added_count > 0 then
        g.vlog("archeology_helper: 新しく入った遺物 %d 個に NEW の印を付けた", added_count)
        return added
    end
    return nil
end

-- ===== 遺物のツールチップの効果を折り返す =====
-- 素の DRAW_ARCHEOLOGY_OPTIONS_TOOLTIP は効果を 1 行ずつ controlset(archeology_tooltip_option_row)に
-- 入れるが、折り返さないので長い効果(「探査ポータルクリア時、色褪せた記録の破片の追加獲得…」など)が
-- ツールチップの端で切れる。素の旧版(DRAW_ARCHEOLOGY_LEGACY_OPTIONS_TOOLTIP の前身)は SetTextFixWidth(1) で
-- 折り返していたので、素が描いた後に同じく折り返し、行を詰め直して、増えた高さを返り値の ypos に足す
-- (素の ITEM_TOOLTIP_ARCHEOLOGY が返り値でツールチップの高さを決める)
--
-- 5 個目以降はそのまま素へ渡す。素は後から argStr(マーケットの出品なら "market"。基本値も出す)を
-- 足しており、4 個で決め打ちするとマーケットのツールチップから基本値が消える。
function Archeology_helper_DRAW_ARCHEOLOGY_OPTIONS_TOOLTIP(tooltipframe, invitem, ypos, mainframename, ...)
    local end_y = g.FUNCS["DRAW_ARCHEOLOGY_OPTIONS_TOOLTIP"](tooltipframe, invitem, ypos, mainframename, ...)
    if not Archeology_helper_active() or type(end_y) ~= "number" then
        return end_y
    end
    local ok, result = pcall(function()
        local gbox = GET_CHILD(tooltipframe, mainframename, "ui::CGroupBox")
        if not gbox then
            return end_y
        end
        local y = nil
        local old_bottom = nil
        -- 名前は使い回されるので、今回描いた範囲(ypos 〜 end_y)にある行だけを見る
        for i = 1, 20 do
            local row = GET_CHILD(gbox, "archeology_option_text_" .. i)
            if row and row:GetY() >= ypos and row:GetY() < end_y then
                local text = GET_CHILD_RECURSIVELY(row, "text")
                if text then
                    AUTO_CAST(text)
                    y = y or row:GetY()
                    old_bottom = row:GetY() + row:GetHeight()
                    local width = gbox:GetWidth() - row:GetX() - text:GetX() - 10
                    row:Resize(gbox:GetWidth() - row:GetX() - 10, row:GetHeight())
                    text:SetTextFixWidth(1)
                    text:SetMaxWidth(width)
                    text:Resize(width, text:GetHeight())
                    text:SetText(text:GetText()) -- 折り返しの幅で測り直す
                    local height = math.max(row:GetHeight(), text:GetY() + text:GetHeight() + 2)
                    row:SetOffset(row:GetX(), y)
                    row:Resize(row:GetWidth(), height)
                    y = y + height
                end
            end
        end
        if not y or not old_bottom then
            return end_y
        end
        local delta = y - old_bottom
        -- 今回の範囲で行より下にある他の部品(区切り線など)も、伸びたぶんだけ下げる
        if delta ~= 0 then
            for i = 0, gbox:GetChildCount() - 1 do
                local child = gbox:GetChildByIndex(i)
                if child and not string.find(child:GetName(), "archeology_option_text_", 1, true) and
                    child:GetY() >= old_bottom and child:GetY() < end_y then
                    child:SetOffset(child:GetX(), child:GetY() + delta)
                end
            end
        end
        return end_y + delta
    end)
    if not ok then
        g.vlog("{#FF6347}archeology_helper: 遺物のツールチップを折り返せなかった %s{/}", tostring(result))
        return end_y
    end
    return result
end

-- ===== 探査ポータルの入場画面を「最近の設定」で開く =====
-- 素の入場画面(archeology_dungeon_enter)は、入場するたびに難易度と入れたアイテムを config の
-- ARCHEOLOGY_DUNGEON_ENTER_LAST_SETTING に控え、「最近の設定」ボタン(素の ARCH_DENTER_APPLY_LAST)で戻せる。
-- 開いた直後にそのボタンと同じ処理を呼ぶ。控えが無いと素が「最近の設定がありません」と出すので、
-- 控えがあるときだけ呼ぶ(アイテムが足りないときの「一部だけ入れた」の通知は素のまま出る)
function Archeology_helper_ARCH_DENTER_ON_OPEN(frame, msg, arg_str, arg_num)
    local results = {g.FUNCS["ARCH_DENTER_ON_OPEN"](frame, msg, arg_str, arg_num)}
    -- 素はこの中でインベントリを開くので、祭壇と同じくアーキオロジーだけにする
    if Archeology_helper_active() and (g.aoh_settings.exhibit_focus or 1) == 1 then
        ReserveScript("Archeology_helper_exhibit_focus()", 0.3)
    end
    if not Archeology_helper_active() or (g.aoh_settings.denter_last or 1) ~= 1 then
        return table.unpack(results)
    end
    local ok, err = pcall(function()
        local saved = config.GetConfig("ARCHEOLOGY_DUNGEON_ENTER_LAST_SETTING", "")
        g.vlog("archeology_helper: 探査ポータルの入場画面を開いた 最近の設定=%s", tostring(saved))
        if saved == nil or saved == "" or saved == "None" then
            return
        end
        -- 素はボタンの親から GetTopParentFrame で入場画面を引くので、入場画面そのものを渡せばよい
        ARCH_DENTER_APPLY_LAST(frame, nil)
    end)
    if not ok then
        g.vlog("{#FF6347}archeology_helper: 最近の設定を入れられなかった %s{/}", tostring(err))
    end
    return table.unpack(results)
end

-- 探査ポータルの入場画面を閉じたとき(素の ARCH_DENTER_CLOSE_UI。× / ESC / 入場 / ポータルが消えたとき)
function Archeology_helper_ARCH_DENTER_CLOSE_UI(keep_confirm)
    local results = {g.FUNCS["ARCH_DENTER_CLOSE_UI"](keep_confirm)}
    local ok, err = pcall(Archeology_helper_exhibit_unfocus)
    if not ok then
        g.vlog("{#FF6347}archeology_helper: インベントリを元に戻せなかった %s{/}", tostring(err))
    end
    return table.unpack(results)
end

-- アーキオロジーだけにする窓(最後の祭壇か、探査ポータルの入場画面)が開いているか
function Archeology_helper_focus_window_open()
    for _, name in ipairs({"archeology_exhibition", "archeology_dungeon_enter"}) do
        local frame = ui.GetFrame(name)
        if frame and frame:IsVisible() == 1 then
            return true
        end
    end
    return false
end

-- ===== 最後の祭壇・探査ポータルの入場画面を開いている間は、インベントリをアーキオロジーだけにする =====
-- 2026-12-25 のインベントリ刷新で「その他」タブとカテゴリの tree が無くなり、代わりに素のフィルター
-- (インベントリ下の「フィルター」ボタン。addon.ipf/inventory/inventory.lua の INV_SELECT_QUICK_FILTER /
-- INV_SELECT_FILTER_DETAIL)が入った。フィルターに合わないアイテムは薄く表示され、選ぶと当たりのある
-- 最初のバッグへ切り替わる(_INV_UPDATE_SEARCH_TABS の goFirst)。これを素の関数のまま使う。
-- * 祭壇 … 「アーキオロジー」(INV_GET_ITEM_TAG の 'Archeology')
-- * 探査ポータルの入場画面 … さらに細目を「探査・ポータル」('Portal'。入れるアイテムがある)
-- 閉じたら、切り替える前のフィルター・細目・バッグに戻す。ただし開いている間に利用者が自分で
-- フィルターを変えていたら、そちらを残す(戻すのは、こちらが入れたフィルターのままのときだけ)。
function Archeology_helper_ARCHEOLOGY_EXHIBITION_OPEN(frame)
    local results = {g.FUNCS["ARCHEOLOGY_EXHIBITION_OPEN"](frame)}
    if Archeology_helper_active() and (g.aoh_settings.exhibit_focus or 1) == 1 then
        -- 素はこの中でインベントリを開くので、開き終わってから切り替える
        ReserveScript("Archeology_helper_exhibit_focus()", 0.3)
    end
    return table.unpack(results)
end

function Archeology_helper_ARCHEOLOGY_EXHIBITION_CLOSE(frame)
    local results = {g.FUNCS["ARCHEOLOGY_EXHIBITION_CLOSE"](frame)}
    local ok, err = pcall(Archeology_helper_exhibit_unfocus)
    if not ok then
        g.vlog("{#FF6347}archeology_helper: インベントリを元に戻せなかった %s{/}", tostring(err))
    end
    return table.unpack(results)
end

-- 素のフィルターの今の値(素の _INV_QUICK_FILTER と同じく、未設定は 'All')
function Archeology_helper_inventory_filter(inventory)
    local filter = inventory:GetUserValue("INV_QUICK_FILTER")
    local detail = inventory:GetUserValue("INV_FILTER_DETAIL")
    if filter == nil or filter == "" or filter == "None" then
        filter = "All"
    end
    if detail == nil or detail == "" or detail == "None" then
        detail = "All"
    end
    return filter, detail
end

-- 素のフィルター関数へ渡すボタン。素は UI 選択モード(キーボード操作)のときだけ、渡したボタンへ
-- フォーカスを移す(UI_KEYBOARD_FOCUS_CONTROL)。nil を渡さないよう、素がフィルターを閉じたときに
-- フォーカスを戻す先と同じ「フィルター」ボタン(inventory_option)を渡す
function Archeology_helper_inventory_filter_button(inventory)
    return GET_CHILD_RECURSIVELY(inventory, "inventory_option")
end

function Archeology_helper_exhibit_focus()
    local inventory = ui.GetFrame("inventory")
    if not Archeology_helper_focus_window_open() or not inventory or inventory:IsVisible() == 0 then
        return
    end
    if not INV_SELECT_QUICK_FILTER or not INV_SELECT_FILTER_DETAIL then
        if not g.aoh_focus_missing_logged then
            g.aoh_focus_missing_logged = true
            g.vlog("{#FF6347}archeology_helper: 素のインベントリのフィルター(INV_SELECT_QUICK_FILTER)が無いので、アーキオロジーだけにできない{/}")
        end
        return
    end
    local denter = ui.GetFrame("archeology_dungeon_enter")
    local want_detail = (denter and denter:IsVisible() == 1) and "Portal" or "All"
    local filter, detail = Archeology_helper_inventory_filter(inventory)
    local tab = GET_CHILD_RECURSIVELY(inventory, "inventype_Tab")
    if tab then
        AUTO_CAST(tab)
    end
    -- 戻す先は最初に切り替えたときだけ控える(祭壇から入場画面へ続けて開いたときは控え直さない)
    if not g.aoh_exhibit_saved then
        g.aoh_exhibit_saved = {
            filter = filter,
            detail = detail,
            tab = tab and tab:GetSelectItemIndex() or nil
        }
    end
    local button = Archeology_helper_inventory_filter_button(inventory)
    if filter ~= "Archeology" then
        INV_SELECT_QUICK_FILTER(inventory, button, "Archeology")
    end
    if want_detail ~= "All" and detail ~= want_detail then
        INV_SELECT_FILTER_DETAIL(inventory, button, want_detail)
    end
    g.aoh_exhibit_saved.applied_filter = "Archeology"
    g.aoh_exhibit_saved.applied_detail = (want_detail ~= "All") and want_detail or
                                             (filter == "Archeology" and detail or "All")
    local new_filter, new_detail = Archeology_helper_inventory_filter(inventory)
    g.vlog(
        "archeology_helper: 祭壇か入場画面を開いたのでインベントリのフィルターをアーキオロジーにした(%s/%s → %s/%s、バッグ %s → %s)",
        filter, detail, new_filter, new_detail, tostring(g.aoh_exhibit_saved.tab),
        tostring(tab and tab:GetSelectItemIndex()))
end

function Archeology_helper_exhibit_unfocus()
    local saved = g.aoh_exhibit_saved
    if not saved then
        return
    end
    g.aoh_exhibit_saved = nil
    local inventory = ui.GetFrame("inventory")
    if not inventory or not INV_SELECT_QUICK_FILTER then
        return
    end
    local filter, detail = Archeology_helper_inventory_filter(inventory)
    if filter ~= saved.applied_filter or detail ~= saved.applied_detail then
        g.vlog("archeology_helper: 開いている間にフィルターが変わった(%s/%s)ので、そのまま残す", filter, detail)
        return
    end
    local button = Archeology_helper_inventory_filter_button(inventory)
    if saved.filter == "All" then
        INV_RESET_QUICK_FILTER(inventory)
    else
        INV_SELECT_QUICK_FILTER(inventory, button, saved.filter)
        if saved.detail ~= "All" then
            INV_SELECT_FILTER_DETAIL(inventory, button, saved.detail)
        end
    end
    -- フィルターを選ぶと素が当たりのあるバッグへ切り替えるので、開く前のバッグへ戻す
    local tab = GET_CHILD_RECURSIVELY(inventory, "inventype_Tab")
    if tab and saved.tab and saved.tab >= 0 then
        AUTO_CAST(tab)
        if tab:GetSelectItemIndex() ~= saved.tab then
            tab:SelectTab(saved.tab)
        end
    end
    local new_filter, new_detail = Archeology_helper_inventory_filter(inventory)
    g.vlog("archeology_helper: 祭壇か入場画面を閉じたのでインベントリのフィルターを戻した(→ %s/%s、バッグ %s)",
        new_filter, new_detail, tostring(saved.tab))
end
-- archeology_helper ここまで

