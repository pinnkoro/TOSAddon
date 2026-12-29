-- Nexus Addons P
-- norisan さんの Nexus Addons (v1.1.13 時点) を元にした派生版。
-- アドオン名 / 保存フォルダ / グローバル関数名をすべて `_nexus_addons_p` 系にリネームし、
-- 本家とは別系列として配布する。バージョンは本家と独立して 1.0.0 から採番する。
-- 本家の更新履歴は https://github.com/ajinorisan/TOSAddon-public を参照。
--
-- 1.0.0 本家 v1.1.13 からフォーク。本家と同時インストール時は自動で全機能を停止し、
--       本家の設定(../addons/_nexus_addons/<AID>/)を自分側へ引き継ぐ処理を追加。
local addon_name = "_NEXUS_ADDONS_P"
local addon_name_lower = string.lower(addon_name)
local author = "norisan"
local ver = "2.35.0"

_G["ADDONS"] = _G["ADDONS"] or {}
_G["ADDONS"][author] = _G["ADDONS"][author] or {}
_G["ADDONS"][author][addon_name] = _G["ADDONS"][author][addon_name] or {}
local g = _G["ADDONS"][author][addon_name]
-- 素の名前でも本体テーブルを引けるようにしておく。
--
-- **_G["ADDONS"] は全アドオン共有なので、他アドオンに作り直されうる。** 作法は
-- `_G["ADDONS"] = _G["ADDONS"] or {}` だが、素で `= {}` と書くアドオンや、
-- 再読み込み機能を持つアドオンが居ると、ここに入れた本体テーブルごと失われる。
-- そうなると **後から読まれる _nexus_addons_p_conclude.lua が別の空テーブルを掴み**、
-- そこに入っている mini_addons / market_favorite_rebuild が丸ごと動かなくなる
-- (詳細は conclude_header.lua)。main 側はこの local g を上位値として持ち続けるので
-- 気付けず、「一部のアドオンだけ無反応」という分かりにくい形だけが残る。
_G["_nexus_addons_p_core_g"] = g
-- 詳細ログ(共通部品 shared/src/20_vlog.lua)がチャットへ出すときの印
g.vlog_tag = "NAP"
-- ESC の割り込み先(共通部品 shared/src/40_esc.lua が ui.SetEscapeScp へ渡す)。
-- **購読しているグローバルと同じ名前にすること。**
g.esc_scp_call = "_nexus_addons_p_ESCAPE_PRESSED()"
-- スタックに閉じるものが無いときだけ畳むもの(Addons Menu の一覧と設定画面)。
-- 閉じたら true を返す約束。共通部品からは名前で引く
g.esc_extra_close = "addons_menu_on_escape"
local json = require("json")

local function ts(...)
    local num_args = select('#', ...)
    if num_args == 0 then
        print("ts() -- 引数がありません")
        return
    end
    local string_parts = {}
    for i = 1, num_args do
        local arg = select(i, ...)
        local arg_type = type(arg)
        local is_success, value_str = pcall(tostring, arg)
        if not is_success then
            value_str = "[tostringでエラー発生]"
        end
        table.insert(string_parts, string.format("(%s) %s", arg_type, value_str))
    end
    print(table.concat(string_parts, "   |   "))
end

local function print_all_child(ctrl, prefix)
    prefix = prefix or ""
    local count = ctrl:GetChildCount()
    for i = 0, count - 1 do
        local child = ctrl:GetChildByIndex(i)
        local name = child:GetName()
        local class_name = child:GetClassName()
        local w = child:GetWidth()
        local h = child:GetHeight()
        print(string.format("%sName: %s | Class: %s | Size: %dx%d", prefix, name, class_name, w, h))
        if child:GetChildCount() > 0 then
            print_all_child(child, prefix .. "  ")
        end
    end
end

-- フォルダを作る。作成済みを示すマーカーファイルが読めるときは何もしない。
-- os.execute は cmd.exe を同期起動する(コンソール窓が一瞬出ることもある)ので、
-- 起動のたびに空振りさせないためのガード。フォルダを作る箇所はすべてここを通すこと。
--
-- folder_path はそのまま cmd へ渡す。区切り文字の扱いは呼び出し側の既存挙動を

function g.mkdir_new_folder()
    g.create_folder(string.format("../addons/%s", addon_name_lower),
        string.format("../addons/%s/mkdir.txt", addon_name_lower))
    g.create_folder(string.format("../addons/%s/%s", addon_name_lower, g.active_id),
        string.format("../addons/%s/%s/mkdir.txt", addon_name_lower, g.active_id))
end

-- ===== 本家 Nexus Addons(_nexus_addons)との関係 =====
-- 本アドオンは本家をリネームした派生版なので、両方が同時にインストールされていると
-- 同じフレームが二重に出たり、同じバニラ関数を両方がフックして壊れる。そこで起動時に
--   A: 本家を検出したら自分の機能を一切初期化せず、削除を促すメッセージだけ出す
--   B: 自分側の設定がまだ無く本家の設定が残っていれば、それを丸ごと引き継ぐ
-- の 2 つを行う(呼び出しは core/20_lifecycle.lua の ON_INIT / GAME_START)。
local origin_name = "_NEXUS_ADDONS"
local origin_name_lower = string.lower(origin_name)

-- A: 本家 bundle が読み込まれているか。
-- ON_INIT の呼び出し順は保証されないため、ON_INIT で初めて存在する _ON_INIT 関数だけでなく、
-- bundle のファイル読み込み時点で作られる _G.ADDONS[author][origin_name] も判定材料にする。
function g.detect_origin_addon()
    if type(_G[origin_name .. "_ON_INIT"]) == "function" then
        return true
    end
    local addons = _G["ADDONS"]
    if type(addons) == "table" and type(addons[author]) == "table" and type(addons[author][origin_name]) == "table" then
        return true
    end
    return false
end

-- 1 ファイルをバイナリコピーする。xcopy が使えなかったときの最後の手段として、
-- 本家からの引き継ぎ(下)と設定のバックアップ/復元(core/30_maintenance.lua)から使う。

-- 利用者へ 1 行チャットで知らせる。**vlog だけで済ませてよいのは調査用の情報だけ。**
-- 詳細ログは既定 OFF なので、設定の引き継ぎ失敗のように「黙って既定値に戻ったように
-- 見える」ことは、これで必ず表に出すこと。
-- 表示役は 1 通ずつ取り出して流す更新スクリプト(20_lifecycle.lua の
-- _nexus_addons_p_chat_system)。空になると 0 を返して自分で外れるので、掛け直しても増えない。
function g.queue_message(text)
    g.pending_messages = g.pending_messages or {}
    table.insert(g.pending_messages, text)
    local frame = g.frame or ui.GetFrame(addon_name_lower)
    if frame then
        frame:RunUpdateScript("_nexus_addons_p_chat_system", 0.5)
    end
end

-- B: 本家(_nexus_addons)の設定を引き継ぐ。戻り値は "copied" / "partial" / "failed" / nil(何もしない)。
-- 引き継ぎ単位は AID フォルダ丸ごと。
--
-- コピーは xcopy ではなく io で 1 ファイルずつ行う(core/30_maintenance.lua のバックアップと
-- 同じ方針。os.execute は GUI プロセスから呼ぶと必ずコンソール窓を作るため)。
-- 何をコピーするかはバックアップと同じ g.settings_file_names() から取る。本家は
-- このアドオンのフォーク元なので設定ファイルの名前は同じで、可変名の
-- monster_kill_count/<map_id>.json も同じ手(コピー元の monster_kill_count.json が持つ
-- map_ids から組み立てる)で拾える。一覧に無いファイルは引き継がれないが、その一覧は
-- docs/tests/test_core.lua [17] が bundle 内のパス文字列と突き合わせて守っている。
--
-- 実行条件は「自分側に settings.json が無い」= 実質初回起動時のみ。既に自分の設定が
-- あるときに走らせると本家の古い設定で上書きしてしまうため、この条件は必ず守ること。
function g.migrate_from_origin()
    local dst_dir = string.format("../addons/%s/%s", addon_name_lower, g.active_id)
    local dst_settings = dst_dir .. "/settings.json"
    local dst_file = io.open(dst_settings, "r")
    if dst_file then
        dst_file:close()
        return nil
    end
    local src_dir = string.format("../addons/%s/%s", origin_name_lower, g.active_id)
    local src_settings = src_dir .. "/settings.json"
    local src_file = io.open(src_settings, "r")
    if not src_file then
        return nil
    end
    src_file:close()
    local names = g.settings_file_names(src_dir)
    -- 引き継ぐマップ記録があるときだけサブフォルダを作りに行く(cmd が出るのはここだけ)
    g.ensure_settings_subfolder(dst_dir, names)
    local copied, failed = g.copy_settings_files(src_dir, dst_dir, names)
    -- 結果は文字列にして持ち越し、GAME_START で vlog へ出す。ここは ON_INIT の中で、
    -- 設定を読む前なので g.vlog がまだ黙る(g.settings が無い)。
    g.migrate_summary = string.format("migrate_from_origin: %s -> %s (%d 件, 失敗 %d 件)", src_dir, dst_dir,
        copied, failed)
    if copied == 0 then
        g.migrate_summary = "{#FF6347}" .. g.migrate_summary .. " 1 件もコピーできなかった{/}"
        return "failed"
    end
    -- 主たる設定が入ったかどうかで copied / partial を分ける
    -- (g.migrate_individual_addon_settings と同じ考え方)。
    local main_ok = io.open(dst_settings, "r")
    if main_ok then
        main_ok:close()
    end
    if not main_ok or failed > 0 then
        return "partial"
    end
    return "copied"
end

-- 個別配布版アドオンの設定を、同梱版の保存先へ引き継ぐ。
--
-- 同梱にあたって addon_name に _P を付けた結果、保存先が個別版と別フォルダに分かれる
-- （例: ../addons/mini_addons/ → ../addons/mini_addons_p/）。放っておくと、個別版から
-- 乗り換えた利用者の設定が全部消えたように見えるので、初回だけ中身を引き継ぐ。
--
-- **実行条件は「自分側にまだ無いとき」だけ**。これは g.migrate_from_origin と同じ思想で、
-- 既に自分の設定があるときに走らせると個別版の古い設定で上書きしてしまう。必ず守ること。
--
-- 個別版と同梱版はコードが同一なので設定のスキーマも同一。よってフォルダを丸ごと
-- コピーすれば済む（キーの詰め替えは要らない）。ここが、スキーマの器が異なる
-- 既存 39 アドオンの引き継ぎ（docs/INDIVIDUAL_ADDON_COEXIST_DESIGN.md §2-3）と違う点。
--
-- files には {src = ..., dst = ...} を並べる。
--   src … 個別版のフォルダ(../addons/<individual_lower>/)からの相対パス
--   dst … まとめ版の AID フォルダ(../addons/_nexus_addons_p/<AID>/)からの相対パス
-- **1 つ目は主たる設定ファイルにすること**。引き継ぎ済みかの判定にこれを使う。
-- src と dst で名前が変わるのは、個別版の置き方がばらばら（mini_addons は "<AID>_1.json"、
-- market_favorite_rebuild は "<AID>/settings.json"）なのに対し、同梱版では他の 48 アドオンと
-- 同じ "<アドオン名>.json" に揃えているため。
--
-- コピーは xcopy ではなく io で 1 ファイルずつ行う。os.execute は GUI プロセスから
-- 呼ぶと必ずコンソール窓を作り、ゲーム画面が一瞬点滅するため（CLAUDE.md「CMD をなるべく
-- 出さない」/ core/30_maintenance.lua のバックアップと同じ方針）。
-- その代償として「何をコピーするか」を呼び出し側が知っている必要がある。Lua には
-- ディレクトリ列挙が無く、列挙する唯一の手段が cmd だからここは避けられない。
--
-- コピー先のフォルダは、個別版由来のコード自身が読み込み時に作っている前提。
-- 無ければ io.open が失敗するだけで、設定は次回に持ち越される（実害は無い）。
-- 戻り値: nil=何もしなかった / "copied" / "partial" / "failed"
-- 結果は**呼び出し側が戻り値を捨てても伝わるよう、この中でチャットへも出す**。
-- display_name は案内に出す表示名(省略時は individual_lower)。
-- 「引き継ぎ元が見つからない」を報告済みかどうか。個別版を使っていない人では
-- 見つからないのが普通なので、アドオンごとに 1 回だけ出す(この関数はマップ移動の
-- たびに呼ばれる)。
g.migrate_probe_logged = g.migrate_probe_logged or {}

-- **"<名前>_p" のフォルダを引き継ぎ元にしてはいけない。**
-- 例えば ../addons/mini_addons_p/ は個別版のものではなく、**まとめ版自身が昔使っていた**
-- フォルダ(同梱 mini_addons の addon_name_lower が "MINI_ADDONS_P" で、ボスレ
-- ランキングの log.dat を置いていた。今は AID フォルダへ移し、旧パスからの引き継ぎは
-- Mini_addons_migrate_boss_rank_log が個別に行う)。個別版は "mini_addons" のまま。
-- ここを引き継ぎ元に含めると、自分が置いた古いファイルを個別版の設定と誤認して
-- 取り込むことになる。探すのは個別版のフォルダ名だけにすること。
function g.migrate_individual_addon_settings(individual_lower, files, display_name)
    display_name = display_name or individual_lower
    local dst_dir = string.format("../addons/%s/%s", addon_name_lower, g.active_id)
    local dst_main = string.format("%s/%s", dst_dir, files[1].dst)
    local dst_file = io.open(dst_main, "r")
    if dst_file then
        dst_file:close()
        return nil
    end
    -- **見つからなかったことを黙って返さないこと。** 引き継ぎ元のフォルダ名が
    -- 想定と違うと、ここで何も言わずに抜けて既定値で始まる。利用者から見ると
    -- 「設定が引き継がれない」だけで、原因を追う手掛かりが一切残らない
    -- (実際に mini_addons のフォルダ名違いで発生した)。探した先まで残す。
    local src_dir = string.format("../addons/%s", individual_lower)
    local src_main = string.format("%s/%s", src_dir, files[1].src)
    local src_file = io.open(src_main, "r")
    if not src_file then
        if not g.migrate_probe_logged[individual_lower] and
            g.vlog("migrate: %s の個別版設定が見つからないので引き継がない (%s)", individual_lower, src_main) then
            g.migrate_probe_logged[individual_lower] = true
        end
        return nil
    end
    src_file:close()

    local copied, found = 0, 0
    for _, entry in ipairs(files) do
        local src_path = string.format("%s/%s", src_dir, entry.src)
        local probe = io.open(src_path, "r")
        if probe then
            probe:close()
            found = found + 1
            if g.copy_file(src_path, string.format("%s/%s", dst_dir, entry.dst)) then
                copied = copied + 1
            end
        end
    end

    if copied == 0 then
        g.vlog("{#FF6347}migrate: %s FAILED{/}", individual_lower)
        g.queue_message(g.lang == "Japanese" and
            string.format("{ol}{#FF6347}[Nexus Addons P] %s: 個別版の設定を引き継げませんでした（既定の設定で始めます）",
                display_name) or
            string.format("{ol}{#FF6347}[Nexus Addons P] %s: Could not carry over the standalone settings (starting from defaults)",
                display_name))
        return "failed"
    end
    -- 主たる設定が入ったかどうかで copied / partial を分ける。副次ファイル
    -- (mini_addons の buffs.json など)が元から無いのは正常なので partial にしない。
    local main_ok = io.open(dst_main, "r")
    if not main_ok then
        g.vlog("migrate: %s (partial, %d files)", individual_lower, copied)
        g.queue_message(g.lang == "Japanese" and
            string.format("{ol}{#FF6347}[Nexus Addons P] %s: 個別版の設定を一部しか引き継げませんでした", display_name) or
            string.format("{ol}{#FF6347}[Nexus Addons P] %s: Only part of the standalone settings could be carried over",
                display_name))
        return "partial"
    end
    main_ok:close()
    g.vlog("migrate: %s -> %s/ (copied, %d/%d files)", src_dir, addon_name_lower, copied, found)
    g.queue_message(g.lang == "Japanese" and
        string.format("{ol}{#00BFFF}[Nexus Addons P] %s: 個別版の設定を引き継ぎました", display_name) or
        string.format("{ol}{#00BFFF}[Nexus Addons P] %s: Settings were carried over from the standalone version",
            display_name))
    return "copied"
end

-- ===== メッセージの多重配信(ここから) =====
--
-- addon:RegisterMsg は **1 メッセージにつき 1 ハンドラしか持てない**。まとめ版は 1 つの
-- addon オブジェクトを全アドオンで共有しているので、同じメッセージを 2 か所から登録すると
-- 後勝ちで潰し合い、負けた側の機能が黙って死ぬ。エラーも出ないので気付けない。
--
-- 実際 mini_addons を同梱したときに GAME_START / GAME_START_3SEC / FPS_UPDATE /
-- BUFF_ADD / BUFF_UPDATE / DIALOG_CHANGE_SELECT / REQ_PLAYER_CONTENTS_RECORD の
-- 7 種が衝突し、mini_addons の初期化(登録とフック 72 個)がまるごと走っていなかった。
--
-- そこで購読はメッセージごとに 1 本だけにして、配信役から登録済みの各ハンドラへ配る。
--
-- **アドオン側で addon:RegisterMsg を直接呼ばないこと。必ず g.register_msg を通すこと。**
-- 直接呼ぶと配信役の購読ごと潰してしまい、そのメッセージに登録した全アドオンが停止する。
-- (自己完結型として同梱している mini_addons / market_favorite_rebuild は自分の g を
--  持っているので、そちらからは core_g.register_msg を呼ぶ)
g.msg_handlers = g.msg_handlers or {}
-- 今回の ON_INIT でもう購読を張ったメッセージ。ON_INIT ごとに 20_lifecycle.lua が空にする。
g.msg_registered_cycle = g.msg_registered_cycle or {}
-- 直近に購読を張ったときの addon オブジェクト(差し替わったときにログを出すためだけ)
g.msg_registered_addon = g.msg_registered_addon or {}
-- 配信で転んだ (メッセージ, ハンドラ) の組。同じ組を何度も報告しないための印。
g.msg_failed = g.msg_failed or {}
-- on_init が見つからなかったアドオン。報告済みの印(初期化はマップ移動のたびに走るので、
-- 絞らないと同じ行が毎回流れる)。詳細は core/20_lifecycle.lua の safe_call。
g.missing_init_logged = g.missing_init_logged or {}

function g.register_msg(msg, func_name)
    if type(msg) ~= "string" or type(func_name) ~= "string" then
        return
    end
    -- 配信役はメッセージごとに 1 つだけ作る。RegisterMsg はグローバル関数の「名前」を
    -- 取る仕様なので、名前を持つ実体をここで作ってから登録する。
    local dispatch_name = "_nexus_addons_p_msg_" .. msg
    local list = g.msg_handlers[msg]
    if not list then
        list = {}
        g.msg_handlers[msg] = list
        -- 受けた引数は数を決め打ちせず、そのまま流す。ゲーム側には 5 個目以降を渡す
        -- メッセージがある(MON_MINIMAP は 5 個目に info を渡し、素の
        -- MAP_MON_MINIMAP(frame, msg, argStr, argNum, info) が info.handle / info.x を使う)。
        -- 4 個で決め打ちすると、そこを使うハンドラが nil 参照で転び、下の pcall が握るので
        -- 「静かに機能だけ死ぬ」形になる(sub_map のボス表示がこれで出なくなった)。
        _G[dispatch_name] = function(...)
            -- 実行中に register_msg が呼ばれても壊れないよう、その都度引き直す。
            for _, name in ipairs(g.msg_handlers[msg] or {}) do
                local func = _G[name]
                if type(func) == "function" then
                    -- 1 つが転んでも後続へ配り続ける。潰し合いを直すのが目的なので、
                    -- ここで巻き添えにしては元も子もない。
                    local ok, err = pcall(func, ...)
                    if not ok then
                        -- 報告は on_init の safe_call と同じ 3 経路。vlog だけだと既定 OFF の
                        -- 利用者には無音で、不具合報告用の debug_log.txt にも残らない。
                        -- ただし FPS_UPDATE のように毎フレーム来る経路があるので、同じ
                        -- (メッセージ, ハンドラ)の組では 1 回だけにする(CLAUDE.md「出しすぎない」)。
                        local failed_key = msg .. "/" .. name
                        if not g.msg_failed[failed_key] then
                            g.msg_failed[failed_key] = true
                            local err_msg = string.format("Error during msg '%s' of '%s': %s", msg, name,
                                tostring(err))
                            ts(err_msg)
                            g.log_to_file(err_msg)
                            g.vlog("{#FF6347}msg %s: %s FAILED{/} %s (以降このハンドラの失敗は出さない)", msg,
                                name, tostring(err))
                        end
                    end
                end
            end
        end
    end
    -- 購読はハンドラ登録とは別に、ON_INIT ごとに 1 メッセージ 1 回ずつ張り直す。
    -- 置き換える前は各呼び出し元が ON_INIT のたびに addon:RegisterMsg を打ち直していて、
    -- g.REGISTER を ON_INIT ごとに空にしているのもそのためだった。ここで「初回だけ」に
    -- してしまうと、g.addon が別物に差し替わったときに購読が死んだオブジェクトへ
    -- 残り続け、そのメッセージが以降一切届かなくなる。
    if g.addon then
        if not g.msg_registered_cycle[msg] then
            g.msg_registered_cycle[msg] = true
            g.addon:RegisterMsg(msg, dispatch_name)
            -- 張り直しは毎回のことなので黙って行う。**前に張った addon と別物だったとき**
            -- だけは「前回の購読が死んでいた」ことになるので、判断材料として残す。
            -- 初回(前回値が無い)は死んだ購読が存在しないので出さない。出すと起動のたびに
            -- メッセージの数だけ(実測 129 行)流れて、肝心の行が埋もれる。
            local prev_addon = g.msg_registered_addon[msg]
            g.msg_registered_addon[msg] = g.addon
            if prev_addon ~= nil and prev_addon ~= g.addon then
                g.vlog("register_msg: %s を新しい addon で購読し直した", msg)
            end
        end
    else
        -- g.addon は ON_INIT の 1 行目で入るので、通常ここには来ない。
        g.vlog("{#FF6347}register_msg: g.addon がまだ無い (%s){/}", msg)
    end
    -- on_init は ON/OFF 切り替えや再初期化で何度も呼ばれるので、二重登録を弾く。
    for _, name in ipairs(list) do
        if name == func_name then
            return
        end
    end
    table.insert(list, func_name)
    -- 潰し合いが直ったかを実機で確かめるための材料。どのメッセージに何本ぶら下がったかを出す。
    -- 起動時に 1 回ずつしか通らない経路なので、毎フレーム流れる心配はない。
    g.vlog("register_msg: %s <- %s (%d本目)", msg, func_name, #list)
end

-- 名前の頭が一致するハンドラを配信先からすべて外す。機能 OFF にされたアドオンが
-- 自分の購読を畳むために使う(ハンドラ名をアドオンごとの接頭辞で揃えてあるので、
-- 一覧を持たなくても自分の分だけを外せる)。
-- 購読(addon:RegisterMsg)自体は残す。他のアドオンが同じメッセージに乗っているし、
-- 配信先が空でも配信役が何もせず返るだけで害がないため。
function g.unregister_msg_by_prefix(prefix)
    local removed = 0
    for _, list in pairs(g.msg_handlers) do
        for i = #list, 1, -1 do
            if string.sub(list[i], 1, string.len(prefix)) == prefix then
                table.remove(list, i)
                removed = removed + 1
            end
        end
    end
    -- setup_hook_and_event の「登録済み」印も落とす。ここを残すと、同じ ON_INIT の中で
    -- もう一度 ON にされたとき(設定画面のトグル)に register_msg が呼ばれず、外した購読が
    -- 次のマップ移動まで戻らない。印のキーは グローバル名 .. ハンドラ名 なので接頭辞で引く。
    for key in pairs(g.REGISTER or {}) do
        if string.find(key, prefix, 1, true) then
            g.REGISTER[key] = nil
        end
    end
    g.vlog("unregister_msg: %s* を %d 本外した", prefix, removed)
    return removed
end
-- ===== メッセージの多重配信(ここまで) =====

-- ===== フックの管理表 =====
-- g.hook_owner[グローバル名]  … そのグローバルへ自分たち(まとめ版と同梱アドオン)が
--                               入れた置換方式フックを、掛けた順の並びで持つ。
--                               「今 _G に居るのは味方か」の判定に使う。味方なら、
--                               そいつは自分のラッパを呼ぶ形で連鎖している。
--   **単一スロットにしてはいけない。** 同じグローバルに味方が 2 つ乗る場合がある
--   (CHAT_SYSTEM = まとめ版 + mini_addons)。単一スロットだと後から掛けた側しか覚えられず、
--   知らない誰かの割り込みからまとめ版が復帰したときスロットがまとめ版で埋まり、手前に
--   居た mini_addons が「味方が手前に居る」と誤判定して張り直しを飛ばす。結果 mini 側の
--   フックがチェーンから外れたまま黙って死ぬ(CHAT_SYSTEM のフィルタが効かなくなる)。
--   並びで持てば「current は自分より後に掛けた=手前の味方か」を正しく判定できる。
--   掛けた順が連鎖の順でもある(控えは一度きりなので、後から掛けた方が必ず手前)。
-- g.core_hooks[グローバル名]  … まとめ版自身が入れた置換方式のフック(入れ済みかの判定用)
-- g.EVENT_HOOKS[グローバル名] … 掛け済みのイベント用ラッパ
g.hook_owner = g.hook_owner or {}
g.core_hooks = g.core_hooks or {}
g.EVENT_HOOKS = g.EVENT_HOOKS or {}
g.EVENT_HOOK_BOOL = g.EVENT_HOOK_BOOL or {}

-- func をそのグローバルの味方一覧の末尾へ足す(既に居れば触らない=掛けた順を保つ)。
function g.hook_owner_add(origin_func_name, func)
    local list = g.hook_owner[origin_func_name]
    if not list then
        list = {}
        g.hook_owner[origin_func_name] = list
    end
    for i = 1, #list do
        if list[i] == func then
            return
        end
    end
    list[#list + 1] = func
end

-- func が味方一覧の何番目か(掛けた順)。居なければ nil。
function g.hook_owner_index(origin_func_name, func)
    local list = g.hook_owner[origin_func_name]
    if not list then
        return nil
    end
    for i = 1, #list do
        if list[i] == func then
            return i
        end
    end
    return nil
end

-- current が my_func の「手前の味方」か。手前 = 掛けた順が後(index が大きい)。
-- current が味方でない/自分より先に掛けた側なら false(連鎖が切れているので張り直す)。
function g.hook_owner_in_front(origin_func_name, current, my_func)
    local ci = g.hook_owner_index(origin_func_name, current)
    if not ci then
        return false
    end
    local mi = g.hook_owner_index(origin_func_name, my_func)
    if not mi then
        return false
    end
    return ci > mi
end

-- func を味方一覧から外す(機能 OFF の後始末で使う)。
function g.hook_owner_remove(origin_func_name, func)
    local list = g.hook_owner[origin_func_name]
    if not list then
        return
    end
    for i = #list, 1, -1 do
        if list[i] == func then
            table.remove(list, i)
        end
    end
end

-- グローバル関数をラップして、呼ばれたら同名メッセージを配信する。
--
-- ラッパを掛け直すかどうかは、今 _G に入っているものを見て決める。
--   * 自分のラッパのまま         → 何もしない(掛け直す意味がない)
--   * 自分たちの置換方式フックが手前 → 触らない。掛け直すと相手を落としてしまう。
--     相手は自分のラッパを呼ぶ形で連鎖しているので、これで両方生きている。
--     (設定画面でどれか 1 つを ON にしただけで、無関係なアドオンのフックが次の
--      マップ移動まで外れる、という形で出ていた)
--   * それ以外(知らない誰かが差し替えた) → 連鎖が切れているので掛け直す
-- 連鎖の相手(元の関数)は「掛けた時点で _G に入っていた実体」。置換方式のフックが先に
-- 掛かっていればそれを呼ぶので、両方式が同じグローバルに乗っても潰し合わない。
-- ===== フック点検 =====
-- IMC のパッチで素の関数が消える / 改名されると、こちらのフックは**エラーも出さずに
-- 何もしなくなる**(掛け先が nil でも読み込みは通り、素が呼ばれないので発火もしない)。
-- 2026-12-25 の UI 刷新で多数踏んだので、掛けるたびに掛け先の有無を控え、
-- 初期化の終わりに「どのアドオンの、どのフックが素に無いか」をまとめて詳細ログへ出す。
--   hook点検: … 掛け先が素に無い(赤字。セッションで 1 回だけ)
--   hook発火: … イベント方式(setup_hook_and_event)のフックが初めて呼ばれた(セッションで 1 回だけ)
--   hook点検[...] 集計 … 掛けた件数と、素に無いものの一覧
-- who(どのアドオンか)は、まとめ版の初期化ループが g.hook_audit_current に入れる。
-- 置換方式(setup_hook)の発火は記録しない。発火を取るには my_func を包む必要があり、
-- 包むと「掛け済みか」の同一性判定(installed_map / hook_owner)が崩れるため。
g.hook_audit = g.hook_audit or {}
g.hook_audit_logged = g.hook_audit_logged or {}
g.hook_audit_fired = g.hook_audit_fired or {}

function g.hook_audit_record(origin_func_name, who, origin_func)
    local ok = type(origin_func) == "function"
    who = who or g.hook_audit_current or "?"
    g.hook_audit[origin_func_name] = {who = who, ok = ok}
    if not ok and not g.hook_audit_logged[origin_func_name] then
        g.hook_audit_logged[origin_func_name] = true
        g.vlog("{#FF6347}hook点検: %s の掛け先 %s が素に無い(パッチで消えた / 改名された)。このフックは動かない{/}",
            who, origin_func_name)
    end
end

-- tag はどの時点の集計か(init / mini_addons など)。filter を渡すと who が一致するものだけ数える。
function g.hook_audit_report(tag, filter)
    local total, missing = 0, {}
    for name, rec in pairs(g.hook_audit) do
        if not filter or rec.who == filter then
            total = total + 1
            if not rec.ok then
                missing[#missing + 1] = rec.who .. ":" .. name
            end
        end
    end
    table.sort(missing)
    if #missing == 0 then
        g.vlog("hook点検[%s] 集計: 掛けた %d 件 / 素に無い 0 件", tag, total)
    else
        g.vlog("{#FF6347}hook点検[%s] 集計: 掛けた %d 件 / 素に無い %d 件: %s{/}", tag, total, #missing,
            table.concat(missing, ", "))
    end
end

function g.setup_hook_and_event(my_addon, origin_func_name, my_func_name, bool)
    g.FUNCS = g.FUNCS or {}
    local installed = g.EVENT_HOOKS[origin_func_name]
    local current = _G[origin_func_name]
    -- 自分のラッパのまま、または自分たちの置換方式フックが手前に居るなら触らない。
    -- 知らない誰か(クライアント側の再定義など)に差し替えられていたら連鎖が切れているので、
    -- 従来どおり掛け直す。
    local keep = installed ~= nil and
        (current == installed or g.hook_owner_index(origin_func_name, current) ~= nil)
    if not keep then
        if installed then
            g.vlog("{#FF6347}setup_hook_and_event: %s のラッパが外れていたので掛け直す{/}", origin_func_name)
        end
        local origin_func = current
        if not g.FUNCS[origin_func_name] then
            g.FUNCS[origin_func_name] = origin_func
        end
        local function hooked_function(...)
            if not g.hook_audit_fired[origin_func_name] then
                g.hook_audit_fired[origin_func_name] = true
                g.vlog("hook発火: %s -> %s", origin_func_name, my_func_name)
            end
            local original_results
            if bool == true then
                original_results = {origin_func(...)}
            end
            g.ARGS = g.ARGS or {}
            g.ARGS[origin_func_name] = {...}
            imcAddOn.BroadMsg(origin_func_name)
            if original_results then
                return table.unpack(original_results)
            else
                return
            end
        end
        g.EVENT_HOOKS[origin_func_name] = hooked_function
        g.EVENT_HOOK_BOOL[origin_func_name] = bool
        _G[origin_func_name] = hooked_function
    else
        if g.EVENT_HOOK_BOOL[origin_func_name] ~= bool then
            -- 元の関数を呼ぶ/呼ばないが呼び出し元で食い違っている。今の実装では
            -- 先に掛けた側の指定が残る。現状そんな組み合わせは無いが、増えたら気付けるように。
            g.vlog("{#FF6347}setup_hook_and_event: %s の bool が食い違う(先の %s を維持){/}", origin_func_name,
                tostring(g.EVENT_HOOK_BOOL[origin_func_name]))
        end
        if current ~= installed then
            -- 自分たちの置換方式フックが手前に居る。張り直すとそれを落とすので触らない。
            g.vlog("setup_hook_and_event: %s は手前に別のフックが居るので張り直さない", origin_func_name)
        end
    end
    -- 掛け先の素の実体は、最初に掛けたときに g.FUNCS へ控えたもの(掛け直し後の _G は自分のラッパ)
    g.hook_audit_record(origin_func_name, nil, g.FUNCS[origin_func_name])
    if not g.REGISTER[origin_func_name .. my_func_name] then -- g.REGISTERはON_INIT内で都度初期化
        g.REGISTER[origin_func_name .. my_func_name] = true
        g.register_msg(origin_func_name, my_func_name)
    end
end

function g.get_event_args(origin_func_name)
    local args = g.ARGS[origin_func_name]
    if args then
        return table.unpack(args)
    end
    return nil
end

-- 控えを取り終えたグローバル名(replace_name)の印。
-- **「_G[replace_name] が nil かどうか」で判定してはいけない。** 掛けようとしたグローバルが
-- 走っているクライアントに存在しないと(IMC の改名など)控えは nil のままになり、次の
-- ON_INIT で「まだ控えていない」と見えてしまう。そのとき _G[origin] に入っているのは
-- **自分のラッパ**なので、それを元の関数として控えることになり、g.FUNCS[origin] 経由の
-- 呼び出しが自分自身へ戻って無限再帰する。控えたかどうかは値と別に持つこと。
g.hook_captured = g.hook_captured or {}

-- 置換方式のフック。my_func を _G へ直接入れ、元の実体は g.FUNCS から呼べるようにする。
-- 戻り値は控えた元の実体(呼び出し元が自分の g.FUNCS へ写すのに使う)。
--
-- 掛け直すかどうかは、今 _G に入っているものを見て決める(setup_hook_and_event と同じ規則)。
--   * 自分のラッパのまま           → 何もしない
--   * 自分たちのフックが手前に居る  → 触らない。相手は自分を呼ぶ形で連鎖しているので両方生きている。
--   * それ以外(知らない誰かが連鎖しない形で差し替えた) → 連鎖が切れているので掛け直す
-- 3 つ目を「掛け済みなら何もしない」で済ませていたため、他アドオンに上書きされると
-- セッション中ずっと外れたままになっていた(CHAT_SYSTEM のフィルタが黙って死ぬ等)。
--
-- owner は呼び出し元ごとの管理表。同梱アドオン(mini_addons)が同じ規則を自前で書き写すと
-- 直しを 2 箇所へ入れることになるので、実装はここ 1 本にして表だけ差し替える。
--   owner.installed … 掛けた実体の控え(まとめ版は g.core_hooks)
--   owner.funcs     … 元の実体を書き戻す先(呼び出し元の g.FUNCS)。**まとめ版のものを
--                     共有してはいけない**。まとめ版が先に掛けていると、まとめ版の
--                     g.FUNCS[origin] がまとめ版自身のラッパになり無限再帰する。
--   owner.prefix    … 控えのグローバル名の接頭辞。ここを共有すると、どちらが先に掛けたかで
--                     相手のフックを落としてしまうので必ず分けること。
--   owner.label     … ログの頭
function g.setup_hook(my_func, origin_func_name, owner)
    g.FUNCS = g.FUNCS or {}
    local installed_map = (owner and owner.installed) or g.core_hooks
    local funcs_map = (owner and owner.funcs) or g.FUNCS
    local prefix = (owner and owner.prefix) or string.upper(addon_name)
    local label = (owner and owner.label) or "setup_hook"
    -- **nil を掛けにいったら、素を消さずに何もしない。** 渡す側は自分のグローバル関数を
    -- 名前で書くので、定義を消した / 綴りを間違えたときにここへ nil が来る。そのまま
    -- 進むと _G[素の名前] が nil になり、**素の機能ごと死ぬ**(実際に破片化の
    -- FRAGMENTATION_SHOW_TARGETS_FROM_INV を消して素の窓が開かなくなった)。
    -- 構文チェックも前方参照チェックも通り抜けるので、ここで受け止めてログに出す
    if type(my_func) ~= "function" then
        g.vlog("{#FF6347}%s: %s へ掛ける関数が無い(nil)ので、素はそのままにする{/}", label, origin_func_name)
        return _G[origin_func_name]
    end
    local replace_name = prefix .. "_REPLACE_" .. origin_func_name
    if not g.hook_captured[replace_name] then
        g.hook_captured[replace_name] = true
        _G[replace_name] = _G[origin_func_name]
    end
    local origin_func = _G[replace_name]
    funcs_map[origin_func_name] = origin_func
    -- 控えた素の実体が nil なら、掛け先が素に無い(owner.label があればそれを who にする)
    g.hook_audit_record(origin_func_name, owner and owner.label or nil, origin_func)
    local current = _G[origin_func_name]
    if current == my_func then
        g.hook_owner_add(origin_func_name, my_func)
        return origin_func
    end
    if installed_map[origin_func_name] == my_func then
        -- 掛け済み。今 _G に居るのが「自分より後に掛けた味方(=手前で自分を呼ぶ)」か、
        -- イベント用ラッパなら、相手が自分を呼ぶ形で連鎖しているので触らない。
        -- **単一スロット比較にしてはいけない**(理由は g.hook_owner の宣言コメント)。
        -- 自分より先に掛けた味方が手前に居るのは連鎖が壊れた印なので、張り直しへ回す。
        if g.hook_owner_in_front(origin_func_name, current, my_func) or
            current == g.EVENT_HOOKS[origin_func_name] then
            g.vlog("%s: %s は手前に別のフックが居るので張り直さない", label, origin_func_name)
            return origin_func
        end
        g.vlog("{#FF6347}%s: %s が知らない誰かに差し替えられていたので掛け直す{/}", label, origin_func_name)
    end
    _G[origin_func_name] = my_func
    installed_map[origin_func_name] = my_func
    g.hook_owner_add(origin_func_name, my_func)
    return origin_func
end


function g.save_lua(path, tbl)
    local function serialize(o)
        if type(o) == "number" then
            return tostring(o)
        elseif type(o) == "string" then
            return string.format("%q", o)
        elseif type(o) == "boolean" then
            return tostring(o)
        elseif type(o) == "table" then
            local parts = {"{\n"}
            for k, v in pairs(o) do
                parts[#parts + 1] = "[" .. serialize(k) .. "]=" .. serialize(v) .. ",\n"
            end
            parts[#parts + 1] = "}"
            return table.concat(parts)
        else
            return "nil"
        end
    end
    local ok_s, content = pcall(function() return "return " .. serialize(tbl) end)
    if not ok_s or not content then
        if ts then ts("Save Lua Serialize Error:", tostring(content)) end
        return
    end
    local tmp_path = path .. ".tmp"
    local file, err = io.open(tmp_path, "w")
    if file then
        local ok_w, w_err = file:write(content)
        file:close()
        if ok_w then
            local ok_r, r_err = g.atomic_replace(tmp_path, path)
            if not ok_r and ts then ts("Save Lua Rename Error:", tostring(r_err)) end
        else
            if ts then ts("Save Lua Write Error:", tostring(w_err)) end
        end
    else
        if ts then ts("Save Lua Error:", err) end
    end
end

function g.load_lua(path)
    local chunk, err = loadfile(path)
    if chunk then
        local status, result = pcall(chunk)
        if status then
            return result
        end
    end
    local tmp_path = path .. ".tmp"
    local tmp_chunk = loadfile(tmp_path)
    if tmp_chunk then
        local status, result = pcall(tmp_chunk)
        if status then
            g.atomic_replace(tmp_path, path)
            return result
        end
    end
    return nil
end



-- 呼び出し箇所が 50 を超えており、FPS_UPDATE 経由で毎フレーム走る経路もある。
-- GetClass は IES 引きで重い一方、MapType は同じマップなら不変なので、
-- マップ名をキーにメモ化する。マップが変われば引き直すので意味は変わらない。
--
-- キャッシュするのは引けたときだけ。nil を覚えると、ロード中などに一度でも nil を
-- 掴んだ時点でそのマップに居る間ずっと nil が返り続け(無効化する契機が無い)、
-- guild_event_warp の移動可否チェックが素通りする等、呼び出し側の判定が全部壊れる。
-- 引けなかったマップは毎回引き直す = メモ化前と同じ挙動なので、退行にはならない。
function g.get_map_type()
    local map_name = session.GetMapName()
    if g.map_type_cache_name == map_name then
        return g.map_type_cache
    end
    local map_cls = GetClass("Map", map_name)
    -- 未知/インスタンスマップでは GetClass が nil を返しうるので nil ガード。
    -- 呼び出し側はいずれも文字列比較(== "Dungeon" 等)なので nil で問題ない。
    if not map_cls then
        -- 失敗はキャッシュしない = 毎フレームここへ来るので、ログはマップごとに 1 回だけ。
        -- (絞らないと FPS_UPDATE 経由でシステムメッセージが毎フレーム流れる)
        -- 印は出力できたときだけ立てる(g.vlog のコメント参照)。OFF の間に立ててしまうと
        -- 後からログを ON にしても、そのマップに居る限りこの行が出ない。
        if g.map_type_failed_name ~= map_name and
            g.vlog("MapType 取得失敗: %s (キャッシュせず次回引き直す)", tostring(map_name)) then
            g.map_type_failed_name = map_name
        end
        return nil
    end
    local map_type = map_cls.MapType
    if map_type == nil or map_type == "" then
        -- クラスは引けたが MapType が空。これも「引けなかった」と同じ扱いにする。
        -- ここでキャッシュすると無効化する契機が無く、そのマップに居る間ずっと
        -- nil が返り続けてしまう(上のコメントと同じ理由)。
        if g.map_type_failed_name ~= map_name and
            g.vlog("MapType が空: %s (キャッシュせず次回引き直す)", tostring(map_name)) then
            g.map_type_failed_name = map_name
        end
        return nil
    end
    g.map_type_failed_name = nil
    g.map_type_cache_name = map_name
    g.map_type_cache = map_type
    -- ここを通るのは「マップが変わった」ときだけなので、移動のたびに 1 行出る。
    g.vlog("MapType: %s = %s", tostring(map_name), tostring(map_type))
    return map_type
end

-- 何度も直値で出てくるマップ ID。同じ ID が 4 アドオン 6 箇所に散っていて、
-- 説明のコメント(-- 11244 聖域3F ...)まで丸ごとコピーされていた。名前を付けて 1 箇所に集める。
g.MAP_SANCTUARY_3F = 11244 -- 未知の聖域3F
g.MAP_SPLIT = 11227 -- 分裂
g.MAP_VELNIKE = 8022 -- ヴェルニケ

-- 現在のマップの Keyword に、指定のキーワードが含まれるか。
--   true  … 含まれる
--   false … 含まれない
--   nil   … Map クラスを引けなかった(= 判定できなかった)
-- **false と nil を混ぜないこと。** 「該当しない」と「引けなかった」を同じ false で
-- 返すと、呼び出し側は判定できなかったことに気付けず、ログにも差が出ないので
-- 「なぜ動かないのか」を実機ログから追えなくなる(g.get_map_type と同じ理由)。
--
-- Keyword は ";" 区切りの並び。素の string.find だと "WeeklyBossMapEntrance" のような
-- 別キーワードにも部分一致してしまうので、前後を ";" で挟んでトークン単位で当てる。
-- GetClass は IES 引きで重いのでマップ名でメモ化する。失敗はキャッシュしない
-- = 次回引き直す(g.get_map_type と同じ理由)。
function g.map_has_keyword(keyword)
    local map_name = session.GetMapName()
    if g.map_keyword_cache_name ~= map_name then
        local map_cls = GetClass("Map", map_name)
        local kw = map_cls and TryGetProp(map_cls, "Keyword", "None")
        if type(kw) ~= "string" then
            if g.map_keyword_failed_name ~= map_name and
                g.vlog("Map Keyword 取得失敗: %s (キャッシュせず次回引き直す)", tostring(map_name)) then
                g.map_keyword_failed_name = map_name
            end
            return nil
        end
        g.map_keyword_failed_name = nil
        g.map_keyword_cache_name = map_name
        g.map_keyword_cache = ";" .. kw .. ";"
        g.vlog("Map Keyword: %s = %s", tostring(map_name), kw)
    end
    return string.find(g.map_keyword_cache, ";" .. keyword .. ";", 1, true) ~= nil
end

-- 共有フレーム(_nexus_addons_p)に載せたタイマーを止める。
--
-- 一度 Start したタイマーは、明示的に Stop しない限りそのマップに居る間ずっと
-- 回り続ける。止め忘れは実際に何度も出ており
-- (dungeon_rp_charger / boss_direction / party_marker)、各アドオンが
-- 「GetFrame → GET_CHILD → AUTO_CAST → Stop」を手で書くと nil ガードや AUTO_CAST の
-- 抜けが毎回入り込む。止める経路は必ずここを通すこと。
--
-- 止める判定は g 側のフラグに頼らない。フラグが落ちていてもタイマーは生きている
-- ことがある(タイマーはフレームに載っているので g より寿命が長い)ため、
-- 見つけたら必ず Stop する。
--
-- 戻り値は 3 通り。**"止めた/止めていない" の 2 値にしないこと。**
--   true      … 見つけて止めた
--   false     … 共有フレームは在るが、そのタイマーは載っていなかった
--   nil       … 共有フレームそのものが無い
-- false と nil を混ぜると「タイマーが元から無い」のか「フレームごと作り直された」のかが
-- 実機ログから切り分けられない。**この 2 つは意味がまるで違う**。
--
-- ===== 実機で確認した事実(2026-07-29) — 同じ調査を繰り返さないこと =====
-- **共有フレームの子タイマーはマップ移動をまたがない。**
--   * フィールドで boss_direction_timer を Start した 8〜11 秒後に街へ移動すると、
--     街の on_init での g.stop_timer が **false**(= フレームは在るがタイマーは無い)を返す。
--     これが 3 回のマップ移動で毎回再現した。
--   * 一方、同じマップ内では確実に止まる: quickslot_operate のマップ監視は
--     打ち切りログが**マップごとに 1 行**しか出ない。止まっていなければ 3 秒ごとに
--     出続けるので、GET_CHILD + Stop 自体は効いている。
-- つまり「一度 Start すると**クライアントを落とすまで**回り続ける」は誤り。
-- 正しくは「**そのマップに居る間は**回り続ける」。マップを離れれば道連れに消える。
-- したがって各アドオンの Stop が効くのは、
--   * 同じマップに居るまま設定を OFF にした / 条件が変わった …… **意味がある**
--   * マップを移動した …………………………………………………… 念のための保険
-- という位置づけになる。前者は実在するので Stop は残すこと。
function g.stop_timer(timer_name)
    local _nexus_addons_p = ui.GetFrame("_nexus_addons_p")
    if not _nexus_addons_p then
        return nil
    end
    local timer = GET_CHILD(_nexus_addons_p, timer_name)
    if not timer then
        return false
    end
    AUTO_CAST(timer)
    timer:Stop()
    return true
end

-- 同じエラーを何度も出さないログ。周期タイマーの中で落ちると、そのままでは
-- 同じ行が毎秒何本も流れて肝心の行が埋もれる(CLAUDE.md「出しすぎない」)。
--   key … アドオンごとの識別子。この単位で「直前と同じか」を憶える
--   msg … 出す本文
-- vlog は既定 OFF なので利用者の手元には何も残らない。debug_log.txt にも出す。
-- 直前と違うメッセージなら出し直すので、原因が変わったことには気付ける。
-- 成功したら g.clear_error_once(key) を呼んで印を落とすこと(次の失敗をまた出せる)。
g.error_logged = g.error_logged or {}

function g.log_error_once(key, msg)
    if g.error_logged[key] == msg then
        return false
    end
    g.error_logged[key] = msg
    g.vlog("%s", msg)
    g.log_to_file(msg)
    return true
end

function g.clear_error_once(key)
    g.error_logged[key] = nil
end


-- スクロールできる groupbox の、今のスクロール位置を返す。
--
-- **GetScrollPos ではない。あれはクライアントに無い。**
-- 素のクライアント(`_client/jp/**`)での使用は GetScrollPos が 0 件、SetScrollPos が 71 件。
-- 対になっていると思い込みやすく、しかも無い関数を pcall で握ると黙って 0 が返るので、
-- 「作り直すたびに一覧の先頭へ戻る」という形でしか表に出ない(実際に一度踏んだ)。
-- 正しくは GetScrollCurPos(素のクライアントも another_warehouse もこちらを使う)。
--
-- pcall で包むのは残すが、**黙って 0 を返さない**。使えなかったことを verbose_log へ
-- 1 回だけ出して、次に同じ症状が出たときログから切り分けられるようにする。
--
-- 中身を作り直した後に位置を戻すときは、**先に InvalidateScrollBar() を呼ぶこと**。
-- 順番が逆だと、作り直す前の範囲で丸められて先頭に貼り付く。
function g.scroll_cur_pos(gbox)
    local ok, pos = pcall(function()
        return gbox:GetScrollCurPos()
    end)
    if ok and type(pos) == "number" then
        return pos
    end
    if not g.scroll_api_failed then
        g.scroll_api_failed = true
        g.vlog("GetScrollCurPos が使えない(%s)。スクロール位置は引き継げない", tostring(pos))
    end
    return 0
end


-- ===== 調査用: ESC で開くシステムメニューの正体を掴む =====
--
-- ESC のシステムメニューへ Addons Menu の導線を足せるかを判断するには、
--   (1) そのフレーム名は何か
--   (2) 子コントロールは何という名前で、どの種類か(= イベントを付けられるか)
-- が要る。クライアントにフレームを列挙する API は無い(ui.GetFrame は名前引きのみ)ので、
-- 候補名を総当たりして「実在したもの」だけ出す。当たらなかったときのために、
-- グローバルに居る ESC/メニュー系の名前も併せて出して次の候補のヒントにする。
--
-- 右上のアイコン列 "sysmenu" とは別物なので混同しないこと(あちらは実在確認済み)。
-- 候補が当たったらこの一覧を実名 1 つに絞れる。調査が終わってもこの経路のログは
-- 残す方針だが、候補総当たりの部分は絞ってよい。
-- 実機の調査で確定: ESC のシステムメニューは **フレーム "apps"**。
-- 右上アイコン列 sysmenu の "system" ボタン(コレクションの右隣)が
-- ui.ToggleFrame('apps') を呼んでおり、ESC で開くものと同じ。
-- 総当たりしていた候補名(mainmenu / systemmenu / …)はすべて外れだったので消した。
-- APPS_TRY_LEAVE を購読している characters_item_serch と同じ "apps" のこと。
g.esc_probe_candidates = {"apps"}
-- 1 起動あたりの実行回数。1 回で 30 行以上出るうえ、vlog は 1 行ごとに
-- ファイル書き込みとチャットへのシステムメッセージを行う。ESC のたびに走らせていたときは
-- それだけで ESC の反応が悪くなったので、起動後 1 回に絞る(CLAUDE.md「出しすぎない」)。
g.esc_probe_max = 1

-- 子ツリーを深さ制限付きで出す。GetX/GetY はコントロール種別によって
-- 持っていないことがあるので、print_all_child と同じく名前/種別/サイズだけにする。
local function esc_probe_dump_children(ctrl, prefix, depth)
    if depth > 3 then
        return
    end
    local count = ctrl:GetChildCount()
    if not count or count <= 0 then
        return
    end
    for i = 0, count - 1 do
        local child = ctrl:GetChildByIndex(i)
        if child then
            -- GetWidth/GetHeight を持たない種別で転んでも残りを出し続けられるよう、
            -- esc_probe_dump_sysmenu の pos と同じく個別に握る(probe 全体が pcall の中なので、
            -- 握らないと途中で打ち切られ、g.esc_probe_max = 1 の一発を空振りで消費する)。
            local ok_size, size = pcall(function()
                return string.format("%dx%d", child:GetWidth(), child:GetHeight())
            end)
            g.vlog("%s%s | class=%s | size=%s", prefix, tostring(child:GetName()), tostring(child:GetClassName()),
                ok_size and size or "?")
            esc_probe_dump_children(child, prefix .. "  ", depth + 1)
        end
    end
end

-- グローバル名の総当たり出力(esc_probe_dump_globals)は、フレーム名 "apps" を
-- 突き止めるのに使って役目を終えたので消した。1 回あたり 5 行 x 20 件出るうえ、
-- 得られる情報は「クライアントにこの関数が居る」だけで、毎回見る価値がない。
-- 同じ手が要るときは pairs(_G) を名前で絞って出すだけなので、書き直しは容易。

-- 右上のアイコン列 sysmenu を出す。ESC のシステムメニューは
-- 「コレクション(F11)の右隣のボタン」から開くものと同じなので、その子ボタンが
-- 何という名前で、どのクライアント関数を呼んでいるかが分かれば、開く先のフレーム名を
-- 手繰れる。イベントスクリプト名を読む API は名前が定かでないので、
-- 在りそうなものを順に pcall で試して、通ったものだけ出す。
local function esc_probe_dump_sysmenu()
    local sysmenu = ui.GetFrame("sysmenu")
    if not sysmenu then
        g.vlog("esc_probe: sysmenu が取れない")
        return
    end
    g.vlog("esc_probe: sysmenu visible=%s size=%dx%d child=%d", tostring(sysmenu:IsVisible()), sysmenu:GetWidth(),
        sysmenu:GetHeight(), sysmenu:GetChildCount())
    for i = 0, sysmenu:GetChildCount() - 1 do
        local child = sysmenu:GetChildByIndex(i)
        if child then
            local script = nil
            for _, getter in ipairs({"GetEventScriptName", "GetEventScript", "GetEventScriptArgString"}) do
                local ok, value = pcall(function()
                    return child[getter](child, ui.LBUTTONUP)
                end)
                if ok and value and value ~= "" then
                    script = string.format("%s=%s", getter, tostring(value))
                    break
                end
            end
            -- GetX/GetY を持たないコントロール種別があるので、ここで転んでも
            -- 残りの子を出し続けられるよう個別に握る(probe 全体が pcall の中なので、
            -- 握らないと途中で打ち切られて肝心の子が出ない)。
            local ok_pos, pos = pcall(function()
                return string.format("%d,%d", child:GetX(), child:GetY())
            end)
            g.vlog("  sysmenu[%d] %s | class=%s | pos=%s | %s", i, tostring(child:GetName()),
                tostring(child:GetClassName()), ok_pos and pos or "?", script or "script=読めない")
        end
    end
end

-- 開閉音の名前を実機から読む調査(esc_probe_dump_sounds)は消した。
-- GetPushSound / GetSound / GetUserConfig のいずれでも読めないことが確認できたため
-- (実機ログ: esc_probe: sound sysmenu/system -> 読めない)。同じ調査を繰り返さないこと。
-- 音の名前が要るときは、クライアントのデータを直接見るほうが速い:
--   * 使えるイベント名の一覧 … sound.ipf の R1.txt
--   * フレームが鳴らす音     … ui.ipf の fixframe/<名前>/<名前>.xml の <sound .../>
--   * Lua で作られるボタン   … 定義ファイルが無いので、候補を鳴らして選ぶしかない

function g.probe_esc_menu()
    -- 詳細ログ OFF のときは vlog が黙るだけでツリー走査は走ってしまうので、ここで止める。
    if not g.settings or g.settings.verbose_log ~= 1 then
        return
    end
    g.esc_probe_count = (g.esc_probe_count or 0) + 1
    if g.esc_probe_count > g.esc_probe_max then
        return
    end
    g.vlog("===== esc_probe [%d/%d] ESC 後のフレームを調べる =====", g.esc_probe_count, g.esc_probe_max)
    local found = 0
    for _, name in ipairs(g.esc_probe_candidates) do
        local frame = ui.GetFrame(name)
        if frame then
            found = found + 1
            -- IsVisible() は ESC による非表示を反映しないことがある(g.esc_sync_scp のコメント参照)。
            -- 実在するかどうかの判断材料であって、開いているかの証明ではない点に注意。
            g.vlog("esc_probe: frame '%s' visible=%s size=%dx%d", name, tostring(frame:IsVisible()),
                frame:GetWidth(), frame:GetHeight())
            esc_probe_dump_children(frame, "  ", 1)
        end
    end
    g.vlog("esc_probe: 候補 %d 件中 %d 件が実在", #g.esc_probe_candidates, found)
    -- sysmenu 側も出す。"apps" を開いているのがどのボタンかは、ここの
    -- GetEventScript(= ui.ToggleFrame('apps')) を見れば確認できる。
    -- 他アドオンがボタンを足すと並びも中身も変わるので、実機で毎回見られるようにしておく。
    pcall(esc_probe_dump_sysmenu)
end

-- ===== 検索欄のインクリメンタル検索と「×」 =====
--
-- 素のクライアントの検索欄は、打鍵のたびに 0.3 秒遅らせて検索し直す作りになっている。
--   inventory.xml : <edit name="ItemSearch" ... typingscp="SEARCH_ITEM_INVENTORY_KEY"/>
--   inventory.lua : SEARCH_ITEM_INVENTORY_KEY が CancelReserveScript / ReserveScript(0.3) で先送りする
-- ワールドマップの検索欄(worldmap2_mainmap.xml)も同じ。**素には検索欄をクリアするボタンが
-- どこにも無い**が、これは「文字を消せばその場で戻るので要らない」というだけで、
-- 消す手段そのものを否定しているわけではない。こちらは素に合わせて打鍵で検索し直す
-- ようにしたうえで、入力があるときだけ「×」を出す(一般的な検索窓と同じ)。
--
-- 素は frame:CancelReserveScript で前の予約を取り消すが、**グローバルの ReserveScript には
-- 取り消しが無い**(素もフレーム側でしか呼んでいない)。フレーム側の予約は「フレームごとに
-- 関数名 1 つ」なので、同じフレームに検索欄が複数ある作り(battle_ritual など)だと
-- 打ち消し合ってしまう。そこで検索欄ごとに世代番号を持ち、**最後の打鍵の分だけ実行して
-- 残りは捨てる**。捨てる側は数値比較で戻るだけなので、余分に起きても実害が無い。
g.search_typing_delay = 0.3

-- 「×」ボタンの名前。検索欄の子として作るので、検索欄ごとに 1 つ。
g.search_clear_name = "nap_search_clear"

-- 打鍵から検索関数を呼んでいる間だけ真。**その検索がキーボード操作から来たのかを
-- アドオン側で見分けるためのもの。** 見分けが要るのは Focus() の扱いで、一覧の作り直しで
-- 検索欄ごと作り直す作り(characters_item_serch)が、入力位置を戻してよいかの判断に使う。
--
-- **「打鍵以外を弾く」向きにすること。** 検索関数には打鍵のほかに Enter・虫眼鏡ボタン・
-- 「×」から入ってくる。マウス操作(虫眼鏡 /「×」)では入力位置がそもそも無いので、
-- 戻すと ESC の 1 回目を食って窓が閉じなくなる。「×から来たか」だけを見る作りにすると
-- 虫眼鏡ボタン経由を取りこぼす(レビューで実際に指摘された)。
g.search_typing_running = false

-- [key] = {frame=, name=, handler=, arg_num=, delay=, seq=, last=, incremental=}
-- key は handler 名と引数の組。**検索欄そのものを持たない**のは、打鍵から実行までの
-- 0.3 秒の間に × ボタンで窓を閉じられると、破棄済みのコントロールを掴んだままになるため。
-- 実行時に名前から引き直す(素も esc_top も同じやり方)。
g.search_typing = g.search_typing or {}

-- 検索欄の入力を消す「×」の出し入れだけを行う。**打鍵のたびに呼ばれる**ので、
-- ここでは表示以外の状態を触らないこと(g.search_clear_sync の注意書きを参照)。
--
-- **位置決めを作成時ではなく最初に出すときに行う。** 虫眼鏡ボタン(search_btn)は
-- どのアドオンでも検索欄より後に作られる = 登録を呼ぶ時点ではまだ幅を読めないため。
-- 出すのは利用者が 1 文字打った後なので、そのときには必ず在る。
local function search_clear_btn_sync(edit)
    if edit == nil then
        return
    end
    local ok, err = pcall(function()
        local btn = GET_CHILD_RECURSIVELY(edit, g.search_clear_name)
        if btn == nil then
            return
        end
        AUTO_CAST(btn)
        local text = edit:GetText() or ""
        if text == "" then
            btn:ShowWindow(0)
            return
        end
        if btn:GetUserValue("NAP_PLACED") ~= "1" then
            -- **虫眼鏡ボタンがまだ無いうちは位置を確定させない。** ここは検索欄の文字を
            -- コードから入れた直後(まだ虫眼鏡ボタンを作っていない)にも通るので、
            -- 確定させてしまうと左隣ではなく右端に置いたまま固定される。
            local search_btn = GET_CHILD_RECURSIVELY(edit, "search_btn")
            if search_btn ~= nil then
                btn:SetMargin(0, 0, search_btn:GetWidth() + 4, 0)
                btn:SetUserValue("NAP_PLACED", "1")
            end
        end
        btn:ShowWindow(1)
    end)
    if not ok then
        -- 打鍵のたびに通るが、log_error_once が同じ内容を 1 回だけに絞るので流れない。
        g.log_error_once("search_clear_btn_sync",
            string.format("incremental_search: 「×」の出し入れに失敗(%s)", tostring(err)))
    end
end

-- **検索欄の文字をコードから変えたときに呼ぶ。**「×」の出し入れを合わせ、あわせて
-- 「前回この語で検索した」の記録(entry.last)を捨てる。
--
-- **記録を捨てるのを忘れないこと。** _nexus_addons_p_search_fire は entry.last と同じ語なら
-- 検索を飛ばすので、捨てないと「コードで空へ戻す → 利用者が同じ語を打ち直す」経路で
-- 検索が一度も走らなくなる(another_warehouse でタブを切り替えてから同じ語を入れると再現した)。
-- 打鍵のたびに走る側から呼ぶのは search_clear_btn_sync のほう。こちらを毎打鍵で呼ぶと
-- 重複除外が常に無効になる。
function g.search_clear_sync(edit)
    if edit == nil then
        return
    end
    search_clear_btn_sync(edit)
    pcall(function()
        local key = edit:GetUserValue("NAP_SEARCH_KEY")
        local entry = key ~= nil and g.search_typing[key] or nil
        if entry ~= nil then
            entry.last = nil
            -- **世代番号も進めること。** 予約済みの検索を無効にする手段はこれしかない
            -- (グローバルの ReserveScript に取り消しが無い)。進めないと、打鍵から
            -- 実行までの間にコードが検索欄を空へ戻した場合でも古い予約がそのまま発火する。
            -- 実例: another_warehouse は打鍵の 0.5 秒以内にタブを切り替えると、後から
            -- 発火した検索が Another_warehouse_tab_change をタブ 1 固定で呼び直し、
            -- 利用者が選んだタブを無言で巻き戻していた。
            entry.seq = entry.seq + 1
        end
    end)
end

-- 検索欄に打鍵の受け取りと「×」を仕込む共通処理。
--   incremental が true なら打鍵のたびに検索し直す。false のときは「×」を出すためだけに
--   打鍵を受け取り、検索は Enter と虫眼鏡ボタンのままにする(tavern_of_soul のように
--   全件を走査する検索は 1 文字ごとに走らせられないため)。
local function setup_search_edit(edit, handler, arg_num, delay, incremental)
    if edit == nil or handler == nil or handler == "" then
        return
    end
    local key = string.format("%s#%s", handler, tostring(arg_num or 0))
    local ok, err = pcall(function()
        local frame = edit:GetTopParentFrame()
        local entry = g.search_typing[key] or {}
        entry.frame = frame:GetName()
        entry.name = edit:GetName()
        entry.handler = handler
        entry.arg_num = arg_num or 0
        entry.delay = delay or g.search_typing_delay
        entry.incremental = incremental and true or false
        entry.seq = entry.seq or 0
        -- 窓を開き直したときに前回の検索語を引きずらない(引きずると、同じ語を打ち直しても
        -- 「変わっていない」と見なして検索が走らない)。
        entry.last = nil
        g.search_typing[key] = entry
        edit:SetUserValue("NAP_SEARCH_KEY", key)
        edit:SetTypingScp("_nexus_addons_p_search_typing")

        local clear_btn = edit:CreateOrGetControl("button", g.search_clear_name, 0, 0, 22, 22)
        AUTO_CAST(clear_btn)
        clear_btn:SetImage("testclose_button")
        clear_btn:SetGravity(ui.RIGHT, ui.CENTER_VERT)
        clear_btn:SetTextTooltip(g.lang == "Japanese" and "{ol}入力を消して元の一覧に戻す" or g.lang == "kr" and
                                     "{ol}입력을 지우고 원래 목록으로" or "{ol}Clear the search box")
        clear_btn:SetEventScript(ui.LBUTTONUP, "_nexus_addons_p_search_clear")
        -- 作り直した窓では「置いた」印も作り直させる(虫眼鏡ボタンの幅を測り直すため)。
        clear_btn:SetUserValue("NAP_PLACED", "0")
        clear_btn:ShowWindow(0)
        g.search_clear_sync(edit)
    end)
    if not ok then
        -- 打鍵を受け取れないクライアントに当たっても、ENTERKEY と虫眼鏡ボタンは
        -- そのまま残るので検索自体は使える。1 回だけ残して以後は黙る。
        g.log_error_once("search_typing:" .. key,
            string.format("incremental_search: %s の打鍵登録に失敗(%s)", key, tostring(err)))
    end
end

-- 検索欄を素と同じインクリメンタル検索にし、入力中は「×」を出す。
-- **ui.ENTERKEY の割り当ての直後に呼ぶこと。**
--   edit    : 検索欄(AUTO_CAST 済みの ui::CEditControl)
--   handler : ui.ENTERKEY に割り当てたのと同じグローバル関数名
--   arg_num : ui.ENTERKEY へ SetEventScriptArgNumber で渡しているのと同じ値(無ければ省略)
--   delay   : 打鍵から検索までの秒数(省略時 g.search_typing_delay)。一覧の作り直しが
--             重いものはここを伸ばす
-- ENTERKEY と虫眼鏡ボタンは**そのまま残すこと**。押しても同じ検索がもう一度走るだけで
-- 害が無く、「Enter で検索する」と思っている利用者の手を止めないため。
function g.setup_incremental_search(edit, handler, arg_num, delay)
    setup_search_edit(edit, handler, arg_num, delay, true)
end

-- 検索は Enter と虫眼鏡ボタンのままにし、「×」だけを付ける。
-- **全件を走査して一致したぶんだけコントロールを作る検索**は 1 文字ごとに走らせられない
-- (空文字や 1 文字で数千〜数万件に当たる)ので、そういう検索はこちらを使う。
--   reset_handler : 「×」を押したときに呼ぶグローバル関数名。**空文字で検索し直す処理では
--                   なく、検索前の姿へ戻す(中身を捨てて畳む)処理を渡すこと。**
--                   呼び出しの並びは検索関数と同じ (frame, ctrl, argStr, argNum)。
function g.setup_enter_search(edit, reset_handler, arg_num)
    setup_search_edit(edit, reset_handler, arg_num, nil, false)
end

-- 打鍵のたびに呼ばれる(SetTypingScp の呼び出し規約は素の CHECK_EDIT_LENGTH と同じ (parent, ctrl))。
-- 「×」の出し入れはここで即座に行い、検索そのものは _nexus_addons_p_search_fire へ先送りする。
function _nexus_addons_p_search_typing(parent, ctrl)
    local ok, err = pcall(function()
        local key = ctrl:GetUserValue("NAP_SEARCH_KEY")
        local entry = key ~= nil and g.search_typing[key] or nil
        if entry == nil then
            return
        end
        search_clear_btn_sync(ctrl)
        if not entry.incremental then
            return
        end
        entry.seq = entry.seq + 1
        ReserveScript(string.format("_nexus_addons_p_search_fire(%q, %d)", key, entry.seq), entry.delay)
    end)
    if not ok then
        g.log_error_once("search_typing_reserve",
            string.format("incremental_search: 打鍵の予約に失敗(%s)", tostring(err)))
    end
end

-- 検索欄と登録を名前から引き直す。**参照を持ち回さない**理由は g.search_typing のコメント参照。
-- 窓が閉じていれば nil を返す(ここで作り直すと、閉じたはずの窓が打鍵の残りで開き直る)。
local function search_edit_of(entry)
    local frame = ui.GetFrame(entry.frame)
    if frame == nil or frame:IsVisible() ~= 1 then
        return nil, nil
    end
    local edit = GET_CHILD_RECURSIVELY(frame, entry.name)
    if edit == nil then
        return nil, nil
    end
    AUTO_CAST(edit)
    return frame, edit
end

-- 登録した検索関数を、ui.ENTERKEY から呼ばれるときと同じ並び (frame, ctrl, argStr, argNum) で呼ぶ。
local function search_run(entry, frame, edit, text)
    local func = _G[entry.handler]
    if type(func) ~= "function" then
        g.log_error_once("search_typing_func:" .. tostring(entry.handler),
            string.format("incremental_search: %s が見つからない", tostring(entry.handler)))
        return
    end
    entry.last = text
    func(frame, edit, text, entry.arg_num)
    g.vlog("incremental_search: %s(frame=%s text=%q arg=%s)", entry.handler, entry.frame, text,
        tostring(entry.arg_num))
end

-- 予約した検索を実行する。seq が最新でなければ、続けて打鍵された分なので捨てる。
function _nexus_addons_p_search_fire(key, seq)
    local entry = g.search_typing[key]
    if entry == nil or entry.seq ~= seq then
        return
    end
    local ok, err = pcall(function()
        local frame, edit = search_edit_of(entry)
        if edit == nil then
            return
        end
        local text = edit:GetText() or ""
        if entry.last == text then
            return
        end
        g.search_typing_running = true
        search_run(entry, frame, edit, text)
    end)
    -- pcall が失敗した経路でも必ず戻す(戻し忘れると以後ずっと「打鍵から来た」扱いになる)。
    g.search_typing_running = false
    if not ok then
        g.log_error_once("search_typing_fire:" .. key,
            string.format("incremental_search: %s の実行に失敗(%s)", key, tostring(err)))
    end
end

-- 「×」を押したとき。入力を消して、登録した検索関数を空文字で呼ぶ = 元の一覧へ戻す。
-- **入力欄へ Focus() は戻さない。** キーボードフォーカスが入力欄にあると ESC の 1 回目が
-- 「入力欄から抜ける」に使われて窓が閉じなくなるため(CLAUDE.md の ESC の節を参照)。
function _nexus_addons_p_search_clear(parent, ctrl)
    local ok, err = pcall(function()
        local edit = ctrl:GetParent()
        if edit == nil then
            return
        end
        AUTO_CAST(edit)
        local key = edit:GetUserValue("NAP_SEARCH_KEY")
        local entry = key ~= nil and g.search_typing[key] or nil
        if entry == nil then
            return
        end
        edit:SetText("")
        -- 打鍵で予約済みの検索の無効化(世代番号を進める)も search_clear_sync が行う。
        g.search_clear_sync(edit)
        local frame, live_edit = search_edit_of(entry)
        if live_edit == nil then
            return
        end
        search_run(entry, frame, live_edit, "")
    end)
    if not ok then
        g.log_error_once("search_clear", string.format("incremental_search: × の処理に失敗(%s)", tostring(err)))
    end
end

-- ===== 初回ロードの分割実行(スロットル) =====
--
-- ログイン直後は、登録されている全アドオンの on_init を **1 tick あたり数個ずつ**に
-- 割って走らせる(core/20_lifecycle.lua の _nexus_addons_p_async_safe_call)。
-- その「1 回あたりの件数」を利用者が変えられるようにしたのがここ。設定画面
-- (Addons Menu の設定 → 共通タブ)の「初期化の速さ」から入る。
--
-- **待ち時間は処理の重さと無関係に積む。** 従来は 0.1 秒ごとに 2 件だったので、
-- 51 個なら実際の処理が 0 秒でも 2.5 秒かかる。登録の末尾に来るアドオンほど遅れて
-- 有効になり、market_favorite_rebuild は実測で GAME_START の 5 秒後だった
-- (addons/market_favorite_rebuild のコメント参照)。
-- そこで tick 間隔は 0.05 秒に固定し、**件数だけ**を可変にする。
-- 件数 1 なら従来と同じ約 2.5 秒、既定の 4 で約 0.65 秒、上限 12 で約 0.2 秒。
--
-- **tick 間隔を 0.01 秒(素の作法)まで詰めないこと。** 素のクライアントは「止めずに
-- できるだけ速く」を 0.01 か 0(毎フレーム)で書く(_PROCESS_MOVE_FRAME /
-- _PROCESS_RESIZE_FRAME / UPDATE_TABKEY_VISIBLE など 23 箇所)。ただし 0.01 は
-- フレーム時間(60fps で 16.7ms)で頭打ちになるので、実質「毎フレーム N 件」= fps 依存に
-- なる。設定画面に所要秒数を出している以上、fps で倍違うのは説明と食い違う。
-- 0.05 なら 20fps でも表示どおりの wall-clock になる。
--
-- **大きくするほど 1 フレームの取り分が増える**ので上限を置く。時間予算(time_limit)も
-- 件数に連れて上げるが、こちらは **16ms = 60fps の 1 フレーム**で頭打ちにする。
-- 素のクライアントには「1 フレームの時間予算」という考え方が無く
-- (imcTime.GetAppTimeMS() は全体で 6 ファイル、どれも経過時間の表示)、意図して
-- 1 フレーム以上を使う処理も見当たらない。1 フレーム分で切り上げるのが素の感覚に沿う。
-- 予算を見るのは「次の 1 件へ進む前」だけなので、1 件で 100ms かかるアドオンは
-- どの設定でもその tick を丸ごと使う。予算は軽い init をどこまで詰め込むかの上限でしかない。
g.INIT_BATCH_MIN = 1
g.INIT_BATCH_MAX = 12
g.INIT_BATCH_DEFAULT = 4
g.INIT_TICK_SEC = 0.05
-- 1 tick の時間予算の上限(ms)。60fps の 1 フレーム分。
g.INIT_TIME_LIMIT_MAX = 16

-- 設定値から、実際に使う (件数, 時間予算 ms) を出す。
-- **数字でない / 範囲外は既定とクランプで正す。** 設定ファイルは利用者が手で書き
-- 換えられるので、0 や負数が入ると while が 1 件も進まないまま毎 tick 回り続ける
-- (初期化が永久に終わらない)。ここを通す限りその形にはならない。
-- 純ロジックなので docs/tests/test_core.lua から検査できる。
function g.init_throttle(batch)
    batch = tonumber(batch)
    if not batch then
        batch = g.INIT_BATCH_DEFAULT
    end
    batch = math.floor(batch)
    if batch < g.INIT_BATCH_MIN then
        batch = g.INIT_BATCH_MIN
    elseif batch > g.INIT_BATCH_MAX then
        batch = g.INIT_BATCH_MAX
    end
    -- 従来は 2 件 / 6ms = 1 件あたり 3ms。同じ比で伸ばし、16ms(60fps の 1 フレーム)で止める。
    local time_limit = batch * 3
    if time_limit < 6 then
        time_limit = 6
    elseif time_limit > g.INIT_TIME_LIMIT_MAX then
        time_limit = g.INIT_TIME_LIMIT_MAX
    end
    return batch, time_limit
end

-- 件数 count のアドオンを初期化し終えるまでの目安(秒)。設定画面の説明文で使う。
function g.init_estimate_sec(count, batch)
    local per_tick = (g.init_throttle(batch))
    count = tonumber(count) or 0
    if count <= 0 then
        return 0
    end
    return math.ceil(count / per_tick) * g.INIT_TICK_SEC
end


-- ===== Addons Menu のショートカット設定 =====
--
-- アドオン一覧の行に置く☆(core/20_lifecycle.lua)と、Addons Menu の一覧
-- (core/90_addons_menu.lua)の両方が読み書きするので、触り方をここへ集約する。
-- **90_addons_menu.lua は読み込み時ガードの外に居る**ので、あちらから呼べるように
-- 置き場所はこのファイル(ガードの外)であること。
--
-- 保存先は settings.json のトップレベル menu_shortcuts。
--   menu_shortcuts = { ["addon:another_warehouse"] = { show = 1, icon = "..." }, ... }
--
-- **キーは名前空間を分けること。** Nexus Addons P のアドオン(registry のキー)と、
-- 他アドオンが相乗りで入れてくる項目(_G["norisan"]["MENU"] のキー)は別の出どころで、
-- 綴りがぶつかる保証が無い。前者は "addon:"、後者は "menu:" を付けて区別する。
--
-- **知らないキーを消さないこと。** 相乗り側は自分の GAME_START で登録するので、
-- そのアドオンを外している起動ではキーが存在しない。掃除すると入れ直したときに
-- 設定が失われるので、「今のテーブルに無いものは出さない」だけにする。
g.MENU_SHORTCUT_DEFAULT_ICON = "config_button_normal"

function g.menu_shortcut_key(kind, key)
    return tostring(kind) .. ":" .. tostring(key)
end

-- 設定を読む。無ければ nil(既定値の判断は呼び元が行う。既定は出どころで違う:
-- registry のアドオンは「出さない」、相乗り項目は「出す」)。
function g.menu_shortcut_cfg(key)
    if not (g.settings and g.settings.menu_shortcuts) then
        return nil
    end
    local cfg = g.settings.menu_shortcuts[key]
    if type(cfg) ~= "table" then
        return nil
    end
    return cfg
end

-- 出すかどうか。default_show は設定がまだ無いときの既定。
function g.menu_shortcut_shown(key, default_show)
    local cfg = g.menu_shortcut_cfg(key)
    if cfg == nil or cfg.show == nil then
        return default_show and true or false
    end
    return cfg.show == 1
end

-- 設定を書いて保存する。value が nil のときはその項目だけ消す
-- (アイコンを既定へ戻すときに使う。エントリ自体は show を持つので残す)。
--
-- defer = true のときは保存しない。**まとめて書き換える処理はこれを使うこと**
-- (並べ替えは一覧全体へ番号を振り直すので、そのまま呼ぶと 1 回の押下で
--  設定ファイルを項目数ぶん書くことになる)。呼び元が最後に 1 回保存すること。
function g.menu_shortcut_set(key, field, value, defer)
    if not g.settings then
        return false
    end
    g.settings.menu_shortcuts = g.settings.menu_shortcuts or {}
    local cfg = g.settings.menu_shortcuts[key]
    if type(cfg) ~= "table" then
        cfg = {}
        g.settings.menu_shortcuts[key] = cfg
    end
    cfg[field] = value
    if not defer and type(_G["_nexus_addons_p_save_settings"]) == "function" then
        _nexus_addons_p_save_settings()
    end
    g.vlog("menu_shortcut: %s の %s を %s にした", tostring(key), tostring(field), tostring(value))
    return true
end

function g.debug_print_table(tbl, indent)
    indent = indent or ""
    for key, value in pairs(tbl) do
        local key_str = indent .. "[" .. tostring(key) .. "] ="
        if type(value) == "table" then
            print(key_str .. "{")
            g.debug_print_table(value, indent .. "  ")
            print(indent .. "}")
        else
            print(key_str .. tostring(value))
        end
    end
end

function g.log_to_file(message)
    local log_file_path = string.format('../addons/%s/debug_log.txt', addon_name_lower)
    local file, err = io.open(log_file_path, "a")
    if file then
        local timestamp = os.date("[%Y-%m-%d %H:%M:%S] ")
        file:write(timestamp .. tostring(message) .. "\n")
        file:close()
    end
end


-- ===== 更新のお知らせ(NEW / Update の印) =====
--
-- 「機能を足したのに気付かれない」を減らすための仕掛け。出口は 2 つ。
--   * 一覧(core/20_lifecycle.lua)の行と Mini Addons の設定行に付く NEW / Update の印
--   * 印のツールチップ(何が変わったか。updated_note_jp / _en)
--
-- **更新内容そのものはゲーム内に持たない。** 全文は README の更新履歴が持っており、
-- ゲーム内に二重に持つと必ず食い違う(かつては帯 + 全文の窓を出していたが、
-- README と同じ内容を長々と並べるだけになったので畳んだ)。印は「どこが変わったか」を
-- 指すところまでを受け持つ。
--
-- 既読の記録は settings.json のトップレベル 2 つ。**valid_keys への追加が要る**
-- (書き忘れると毎回プルーニングで消える。_nexus_addons_p_load_settings 参照)。
--   seen_ver        …… 印を出す基準。「この版までは知っている」
--   list_opened_ver …… アドオン一覧を開いた版
--
-- **一覧を開いた瞬間に seen_ver を進めないこと。** 印は「どこが新しいのか探す」ための
-- ものなので、開いた瞬間に全部消えると探しに行けない(そもそも印が出る前に消える)。
-- 開いた版は list_opened_ver に控えるだけにして、seen_ver を進めるのは**次の起動**
-- (_nexus_addons_p_load_settings)。つまり「一度一覧を開いたら、次の起動で消える」。
--
-- **seen_ver が無いときは 0.0.0 扱い**にする(= since / updated が付いている項目は全部出る)。
-- 既に使っている人が更新したときにここが空になるので、ver で埋めてしまうと
-- 「印を導入した版の新着が誰にも出ない」ことになる。初回インストールのときだけ ver を入れる。

-- 今の最上位のガディス装備 / ガディスイコルの段。**Lv 上限が上がったらここだけ直す**
-- ([docs/LEVEL_CAP_UPDATE.md](../../../docs/LEVEL_CAP_UPDATE.md) の手順に入れてある)。
--
-- * `ICOR_TOP_LV` … アイテムの `UseLv`(イコル本体・肩/ベルトなどの装備に入っている)
-- * `ICOR_TOP_EP` … `ClassName` / `StringArg` に入る接頭辞。**かけら(piece_*)は
--   `UseLv` が 1 なので、そちらはこの EP 名でしか段を判別できない**
--
-- **段を決め打ちで書かないこと。** 「EP17 なら最新」「名前に 540 が入っていれば最新」と
-- 書いた箇所が Lv560 で全部取り残され、最新のイコルが「格下」表示になった(実際に報告された)。
g.ICOR_TOP_LV = 560
g.ICOR_TOP_EP = "EP18"

-- まだ採番していない版を指す印。**main へ入れる PR では版を上げない**(CLAUDE.md の
-- 「バージョン情報はリリース時にだけ上げる」)ので、開発中の since / updated はこれを書く。
-- どの版よりも新しいものとして扱われるため、採番するまでは必ず印が出る。
-- release-prep/vX.Y.Z で実際の版へ置き換える(置き換え忘れは docs/verify_ipf.py が落とす)。
g.VER_NEXT = "next"

-- "2.1.0" のような版を数値の並びにする。VER_NEXT と数字を含まない文字列は nil を返し、
-- 呼び元(g.ver_cmp)がそれぞれ「無限大」「0.0.0」として扱う。
local function ver_parts(v)
    if v == g.VER_NEXT then
        return nil
    end
    local parts = {}
    for n in string.gmatch(tostring(v or ""), "%d+") do
        parts[#parts + 1] = tonumber(n)
    end
    return parts
end

-- 版の比較。a < b なら -1、同じなら 0、a > b なら 1。
-- 桁数が違っても比べられる("2.1" と "2.1.0" は同じ)。数字が 1 つも無いものは 0.0.0 扱い
-- (設定ファイルは手で書き換えられるので、変な値が入っても比較が壊れないようにする)。
function g.ver_cmp(a, b)
    local pa, pb = ver_parts(a), ver_parts(b)
    if pa == nil or pb == nil then
        if pa == nil and pb == nil then
            return 0
        end
        return (pa == nil) and 1 or -1
    end
    local n = math.max(#pa, #pb)
    for i = 1, n do
        local x, y = pa[i] or 0, pb[i] or 0
        if x ~= y then
            return (x < y) and -1 or 1
        end
    end
    return 0
end

-- 行に出す印を決める。def は since / updated を持つテーブルなら何でもよい
-- (core/10_registry.lua のエントリでも、mini_addons の設定定義でも同じ形で使う)。
-- 戻り値は "new" / "upd" / nil。
--
-- **NEW を優先する。** 追加した版で中身も直したときに両方出ると読み手が混乱するので、
-- 「追加された」ほうだけを見せる(そもそも追加時に updated は書かない運用)。
function g.badge_of(def)
    if type(def) ~= "table" then
        return nil
    end
    local seen = g.settings and g.settings.seen_ver
    if def.since ~= nil and g.ver_cmp(def.since, seen) > 0 then
        return "new"
    end
    if def.updated ~= nil and g.ver_cmp(def.updated, seen) > 0 then
        return "upd"
    end
    return nil
end

-- 印の表示文字列。**言語によらず英字にする。** 一覧に並ぶアドオン名がすべて英字なので、
-- そこだけ「更新」と混ざると行の中で浮く。
function g.badge_text(badge)
    if badge == "new" then
        return "{ol}{s14}{#FF6347}NEW"
    elseif badge == "upd" then
        return "{ol}{s14}{#FFCC33}Update"
    end
    return nil
end

-- 行そのものではなく「その行の中身」に新着があることがある。Mini Addons は 1 行の裏に
-- 80 以上の設定項目を抱えており、設定を 1 つ足しても一覧の行は何も変わらないので、
-- **一覧を見ているだけでは気付けない**。子の定義をここへ預けてもらい、行の印に集約する。
--
-- 預ける側は addons/mini_addons/settings/definitions.lua（読み込み時ガードの中）。
-- **core 側から子を直接見に行かないこと**: あちらは conclude スコープの local なので
-- 見えないし、本家が居るときは定義そのものが存在しない。
g.badge_children = g.badge_children or {}

-- 定義の表示名。registry のエントリ(data.name)と mini_addons の設定定義(text_jp など)の
-- どちらも同じ呼び方で引けるようにする。
function g.badge_label(def)
    if type(def) ~= "table" then
        return ""
    end
    if def.data and def.data.name then
        return def.data.name
    end
    if g.lang == "Japanese" and def.text_jp then
        return def.text_jp
    elseif g.lang == "kr" and def.text_kr then
        return def.text_kr
    end
    return def.text_en or def.text_jp or def.name or ""
end

-- 一覧の行に出す印。自分の since / updated を先に見て、無ければ子の新着を集める。
-- 戻り値は (印, 新着の子の件数)。子から来た印のときだけ件数が 1 以上になる。
function g.badge_row(entry)
    local own = g.badge_of(entry)
    if own then
        return own, 0
    end
    local children = g.badge_children[entry.key]
    if type(children) ~= "table" then
        return nil, 0
    end
    local badge, count = nil, 0
    for _, def in ipairs(children) do
        local b = g.badge_of(def)
        if b then
            count = count + 1
            -- **NEW を優先する。** g.badge_of と同じ理由(追加と改修が混ざったときに
            -- 「増えた」ほうを見せる)。件数は数え続けるので break しない。
            if b == "new" then
                badge = "new"
            elseif badge == nil then
                badge = "upd"
            end
        end
    end
    return badge, count
end

-- 子から来た印のツールチップ。**何が新しいのかを名前で出すこと**: 行の印だけでは
-- 「設定画面のどこか」までしか分からず、80 以上ある項目から探すことになる。
-- 長くなりすぎないよう 5 件で打ち切って残りは件数で示す。
function g.badge_children_tooltip(entry, count)
    local ja = g.lang == "Japanese"
    local lines = {ja and string.format("{ol}設定に %d 件の新着があります", count) or
        string.format("{ol}%d new or updated settings", count)}
    local shown = 0
    for _, def in ipairs(g.badge_children[entry.key] or {}) do
        local b = g.badge_of(def)
        if b then
            if shown >= 5 then
                lines[#lines + 1] = ja and string.format("ほか %d 件", count - shown) or
                                        string.format("and %d more", count - shown)
                break
            end
            shown = shown + 1
            lines[#lines + 1] = string.format("・%s [%s]", g.badge_label(def), b == "new" and "NEW" or "Update")
        end
    end
    return table.concat(lines, "{nl}")
end

-- 印のツールチップ。**「この版で変わりました」のような前置きを付けないこと。**
-- 印が出ている時点で「変わった」ことは伝わっているので前置きは何も足さないうえ、
-- 印は seen_ver より新しいものを全部出す = **今の版とは限らない**ので、
-- 「この版で」と書くと嘘になる(v2.0.1 の項目にも出て実際に食い違った)。
-- 出すのは updated_note だけにする。
function g.badge_tooltip(def, badge)
    local ja = g.lang == "Japanese"
    if badge == "new" then
        return ja and "{ol}新しく追加されました" or "{ol}Newly added"
    end
    local note = ja and def.updated_note_jp or def.updated_note_en or def.updated_note_jp
    if note and note ~= "" then
        return "{ol}" .. note
    end
    -- 注記の書き忘れ。**印だけ出して中身が無い**状態なので、そうと分かる形にしておく
    -- (CLAUDE.md は updated_note_jp を省かないことにしている)。
    return ja and "{ol}更新されました" or "{ol}Updated"
end

-- ===== チーム倉庫へ入れる先(PutItemToWarehouse の goal)=====
-- 2026-11-10 の JP パッチで、チーム倉庫は「アイテムの番号(invIndex)= 置いてあるスロット」になった
-- (素の accountwarehouse.lua の resolve_put_goal。倉庫内でドラッグして並べ替えられる)。
-- サーバーも goal を検査するようになり、**アイテムがあるスロットを goal に渡すと格納を断る**
-- (ETC_20261109_083467「すでにアイテムがあるスロットには入れられません」)。
-- 以前のように「タブの件数 + 1 番目が空いているはず」と数えると、途中に空きがあるだけで外れる。
--
-- 番号の空間は素と同じ: タブ t は t*70 〜 t*70+69。0 番タブは GetAccountWarehouseSlotCount() 未満だけ、
-- 追加タブはトークン中だけ使える。全体の大きさは GET_ACCOUNT_WAREHOUSE_TOTAL_SLOT_COUNT()。
-- この番号の空間はパッチ前から同じ(パッチ前の素の get_valid_index も「タブ t = t*70〜」の中で
-- 使われていない invIndex を探していた)。変わったのは「描画がその番号のスロットに置く」ことと「サーバーの検査」。

-- タブあたりのスロット数。素(accountwarehouse.lua の max_slot_per_tab)と同じ関数から取る。
function g.warehouse_slot_per_tab()
    if account_warehouse ~= nil and type(account_warehouse.get_max_slot_per_tab) == "function" then
        return account_warehouse.get_max_slot_per_tab()
    end
    return 70
end
-- 送った goal を使用中と見なしておく秒数。手元の在庫が減ってから倉庫の一覧(GetEtcItemList)へ
-- 反映されるまでには時間差があり、その間に次のアイテムの goal を数えると**同じスロットをもう一度指して**断られる。
g.WAREHOUSE_RESERVE_SEC = 3.0
-- [invIndex] = {at = 送った時刻, cls = ClassID}
g.warehouse_reserved = g.warehouse_reserved or {}

-- 空きを探すタブの順。cc_helper / another_warehouse は以前から追加タブの後ろから埋めていたので、その順を守る。
-- タブの数は固定にしない(番号の空間の大きさから決める。追加タブが増えても探し漏らさない)。
function g.warehouse_tab_order(total)
    local order = {}
    local last_tab = math.ceil(total / g.warehouse_slot_per_tab()) - 1
    for tab = last_tab, 0, -1 do
        order[#order + 1] = tab
    end
    return order
end

-- 純ロジック(docs/tests/test_core.lua で検査する)。
--   used         … [invIndex] = true のテーブル(倉庫に今あるもの + 送ったばかりのもの)
--   stack_index  … 重ねられる同じアイテムが倉庫にあればその番号。無ければ nil
--   tab_order    … 空きを探すタブの順
--   total        … 番号の空間の大きさ
--   can_put      … function(index) そのスロットへ入れられるか
-- 戻り値: goal の番号。入れる先が無ければ nil。
function g.warehouse_pick_goal(used, stack_index, tab_order, total, can_put)
    if stack_index ~= nil then
        return stack_index
    end
    local per_tab = g.warehouse_slot_per_tab()
    for _, tab in ipairs(tab_order) do
        local start_index = tab * per_tab
        for index = start_index, math.min(start_index + per_tab, total) - 1 do
            if not used[index] and can_put(index) then
                return index
            end
        end
    end
    return nil
end

-- insert_obj … 入れるアイテムの IES(GetIES(inv_item:GetObject()))。
-- 戻り値: goal の番号。倉庫に入れる先が無ければ nil。
-- nil のときは素の resolve_put_goal と同じく CannotPutBecauseMaxSlot をここで出す
-- (呼び出し側はメッセージを出さずに打ち切るだけでよい)。
function g.warehouse_goal_index(insert_obj)
    local per_tab = g.warehouse_slot_per_tab()
    local total
    if type(GET_ACCOUNT_WAREHOUSE_TOTAL_SLOT_COUNT) == "function" then
        total = GET_ACCOUNT_WAREHOUSE_TOTAL_SLOT_COUNT()
    else
        -- 関数が無いのはパッチ前のクライアント(JP 以外の地域など)。番号の空間は同じなので、
        -- 素の lib_account.lua と同じ式で求める(上の説明を参照)。
        total = per_tab * (1 + account_warehouse.get_max_tab())
    end
    local account = session.barrack.GetMyAccount()
    local base_slot_count = account:GetAccountWarehouseSlotCount()
    local has_token = session.loginInfo.IsPremiumState(ITEM_TOKEN) == true
    local cls_id = insert_obj ~= nil and insert_obj.ClassID or nil
    local is_stack = cls_id ~= nil and geItemTable.IsStack(cls_id) == 1

    local used = {}
    local stack_index = nil
    local item_list = session.GetEtcItemList(IT_ACCOUNT_WAREHOUSE)
    local guid_list = item_list:GetGuidList()
    for i = 0, guid_list:Count() - 1 do
        local wh_item = item_list:GetItemByGuid(guid_list:Get(i))
        if wh_item ~= nil then
            used[wh_item.invIndex] = true
            if is_stack and stack_index == nil then
                local obj = GetIES(wh_item:GetObject())
                if obj.ClassName ~= MONEY_NAME and obj.ClassID == cls_id then
                    stack_index = wh_item.invIndex
                end
            end
        end
    end
    -- 送ったばかりの goal(一覧へまだ反映されていないかもしれない)も使用中と見なす。
    -- 同じ種類の重ねられるアイテムを送ったばかりなら、そこへ重ねる。
    local now = imcTime.GetAppTime()
    for index, r in pairs(g.warehouse_reserved) do
        if now - r.at > g.WAREHOUSE_RESERVE_SEC then
            g.warehouse_reserved[index] = nil
        else
            used[index] = true
            if is_stack and stack_index == nil and r.cls == cls_id then
                stack_index = index
            end
        end
    end

    local function slot_can_put(index)
        if index < 0 or index >= total then
            return false
        end
        if index < per_tab then
            return index < base_slot_count
        end
        return has_token
    end

    local goal = g.warehouse_pick_goal(used, stack_index, g.warehouse_tab_order(total), total, slot_can_put)
    g.vlog("[倉庫] goal=%s (重ね先=%s 0番タブの枠=%d トークン=%s 全体=%d)", tostring(goal), tostring(stack_index),
        base_slot_count, tostring(has_token), total)
    if goal == nil then
        ui.SysMsg(ClMsg("CannotPutBecauseMaxSlot"))
        return nil
    end
    g.warehouse_reserved[goal] = {at = now, cls = cls_id}
    return goal
end

-- 倉庫への格納要求を送ってよいか。戻り値は "send" / "wait" / "give_up"。
--   tries … 呼び出し側が作業ごとに作り直すテーブル([iesid] = 試行の記録)
--   tag   … 諦めたときのメッセージの頭("CCH" など)
--   info  … 記録に残しておく値(g.warehouse_put_confirm の on_done へ渡す。省略可)
-- 要求を送ってから手元のアイテムが減るまでには時間差があるので、同じアイテムへの再送は 1 秒に 1 回までにする。
-- 3 回送っても手元に残り、最後に送ってから 3 秒待っても減らなければサーバーに断られている(ロック中など)
-- と見なし、諦めて次へ進ませる。通信が重いだけの要求を「失敗」と出さないよう、最後の送信の後は長めに待つ。
-- 再送のたびに goal は数え直すこと(送ったばかりのスロットは予約で避けられる)。
g.WAREHOUSE_PUT_INTERVAL = 1.0
g.WAREHOUSE_PUT_MAX_TRIES = 3
g.WAREHOUSE_PUT_GIVE_UP_WAIT = 3.0
function g.warehouse_put_attempt(tries, iesid, item_name, tag, info)
    local now = imcTime.GetAppTime()
    local t = tries[iesid]
    if t and t.given_up then
        return "give_up"
    end
    if t and t.count >= g.WAREHOUSE_PUT_MAX_TRIES then
        if now - t.at < g.WAREHOUSE_PUT_GIVE_UP_WAIT then
            return "wait"
        end
        t.given_up = true
        g.vlog("[%s] 倉庫へ %d 回送っても入らないので諦める: %s (%s)", tag, t.count, tostring(item_name), tostring(iesid))
        ui.SysMsg(g.lang == "Japanese" and ("{#FF0000}[" .. tag .. "]倉庫へ格納できませんでした：" .. tostring(item_name)) or
                      ("{#FF0000}[" .. tag .. "]Could not store in the warehouse: " .. tostring(item_name)))
        return "give_up"
    end
    if t and now - t.at < g.WAREHOUSE_PUT_INTERVAL then
        return "wait"
    end
    if not t then
        t = {count = 0, name = item_name, info = info}
        tries[iesid] = t
    end
    t.at = now
    t.count = t.count + 1
    return "send"
end

function g.warehouse_put_given_up(tries, iesid)
    local t = tries and tries[iesid]
    return t ~= nil and t.given_up == true
end

-- 送ったアイテムのうち、手元から消えた(= 倉庫へ入った)ものを 1 回ずつ on_done(iesid, 記録) へ渡す。
-- 「格納しました」は送ったときではなくここで出す(断られて再送したアイテムで成功の行が何度も出ないように)。
-- 諦めた後に入ったもの(通信が重かっただけ)もここで拾うので、成功として出し直せる。
function g.warehouse_put_confirm(tries, on_done)
    if not tries then
        return
    end
    for iesid, t in pairs(tries) do
        if not t.logged and session.GetInvItemByGuid(iesid) == nil then
            t.logged = true
            on_done(iesid, t)
        end
    end
end

-- ===== インベントリのタイトル帯に並べるアドオンのボタン =====
-- 2026-12-25 のパッチでインベントリが作り直され、各アドオンが置いていた y=345 前後
-- (旧来の装備欄の下の帯)はバッグのスロットの真ん中になった。空いている所が無いので、
-- タイトル帯(高さ 44。左に「インベントリ」の見出し、右に素のボタン)の空きへ右から詰めて並べる。
--
-- 使い方: ボタンを作る / 消す / 出し入れした後に g.inventory_toolbar_layout() を呼ぶ。
-- 並びは g.INV_TOOLBAR_ORDER の順(左から)。在って見えているものだけを詰める。
-- **ここに名前を足し忘れたボタンは並べ直されない**(作った座標のまま残る)。
g.INV_TOOLBAR_ORDER = {
    "ainv_toggle_btn", -- another_inventory(g.AINV_BTN)
    "mcc", -- monster_card_changer
    "cch_setting", "cch_in_btn", "cch_out_btn", -- cc_helper
    "job_change_helper_toggle", -- job_change_helper
    "icor_pic", -- goddess_icor_manager
    "btn_pic", -- aethergem_manager
    "no_check_btn" -- no_check
}
-- 素のボタンは右から × / ? / 設定(invSettingButton。2026-12-29 のパッチで増えた。右から 88、幅 34)。その左に 8 空ける
g.INV_TOOLBAR_RIGHT_MARGIN = 130
g.INV_TOOLBAR_TITLE_X = 46 -- 見出し「インベントリ」(title)の左端
g.INV_TOOLBAR_TITLE_GAP = 10
g.INV_TOOLBAR_GAP = 4
g.INV_TOOLBAR_TITLE_H = 44

function g.inventory_toolbar_layout()
    local inventory = ui.GetFrame("inventory")
    if not inventory then
        return
    end
    local right = inventory:GetWidth() - g.INV_TOOLBAR_RIGHT_MARGIN
    -- 見出しに被るなら見出しを隠す。インベントリの幅は 3 段階(設定ボタンで 501 / 690 / 942)で、
    -- 「狭く」ではボタンが 6 個くらいから見出しと並べられない
    local total = 0
    for _, name in ipairs(g.INV_TOOLBAR_ORDER) do
        local ctrl = inventory:GetChild(name)
        if ctrl and ctrl:IsVisible() == 1 then
            total = total + ctrl:GetWidth() + g.INV_TOOLBAR_GAP
        end
    end
    local title = inventory:GetChild("title")
    if title then
        AUTO_CAST(title)
        local title_right = g.INV_TOOLBAR_TITLE_X + title:GetTextWidth() + g.INV_TOOLBAR_TITLE_GAP
        title:ShowWindow((total > 0 and right - total < title_right) and 0 or 1)
    end
    local placed = {}
    for i = #g.INV_TOOLBAR_ORDER, 1, -1 do
        local name = g.INV_TOOLBAR_ORDER[i]
        local ctrl = inventory:GetChild(name)
        if ctrl and ctrl:IsVisible() == 1 then
            local w, h = ctrl:GetWidth(), ctrl:GetHeight()
            local x = right - w
            if x < 0 then
                g.vlog("{#FF6347}インベントリのボタン: %s がタイトル帯に収まらない(x=%d){/}", name, x)
            end
            ctrl:SetPos(x, math.floor((g.INV_TOOLBAR_TITLE_H - h) / 2) + 1)
            right = x - g.INV_TOOLBAR_GAP
            placed[#placed + 1] = string.format("%s@%d", name, x)
        end
    end
    local summary = table.concat(placed, " ")
    if summary ~= "" then
        summary = string.format("幅 %d 見出し %s %s", inventory:GetWidth(),
            title and title:IsVisible() == 1 and "あり" or "なし", summary)
    end
    if g.inventory_toolbar_last ~= summary then
        g.inventory_toolbar_last = summary
        g.vlog("インベントリのボタンをタイトル帯へ並べた: %s", summary ~= "" and summary or "(なし)")
    end
end

-- ===== インベントリの幅に合わせる =====
-- 2026-12-29 のパッチで、素のインベントリの幅を開いたまま変えられるようになった(タイトル帯の設定ボタン。
-- 素の inventory_setting.lua。1 段 7 / 10 / 14 枠)。隣に置く窓は、開いたときだけでなく幅が変わったときも置き直す。

-- インベントリの左端の x(画面の右に寄りきった後の位置)。
-- 開くときに右から滑り込み、幅を変えた直後の GetX も古いことがあるので、GetX は見ずに幅と右の余白から出す
-- (素の lib_inventory.lua の INVENTORY_ATTACH_SIDE_FRAME と同じ考え方。滑り込みの間は余白が負になる)。
function g.inventory_left()
    local screen_w = ui.GetClientInitialWidth()
    local inventory = ui.GetFrame("inventory")
    if not inventory then
        return screen_w
    end
    return screen_w - inventory:GetWidth() - math.max(g.INV_SCREEN_INSET, inventory:GetMargin().right)
end
g.INV_SCREEN_INSET = 4 -- 素が窓と画面の端の間に空ける幅

-- 窓をインベントリの左隣に置く(インベントリが閉じていれば画面の右寄り)
function g.place_beside_inventory(frame, y)
    local inventory = ui.GetFrame("inventory")
    local right = (inventory and inventory:IsVisible() == 1) and g.inventory_left() or
                      (ui.GetClientInitialWidth() - 510)
    local x = math.max(right - frame:GetWidth() - 10, 0)
    frame:SetGravity(ui.LEFT, ui.TOP)
    frame:SetMargin(0, 0, 0, 0)
    frame:SetPos(x, y)
    g.vlog("%s をインベントリの左隣へ: x=%d y=%d (インベントリの左端=%d)", frame:GetName(), x, y, right)
end

-- 幅が変わったときに呼ぶグローバル関数の名前。**隣に窓を置く機能を足したらここへ足す。**
-- どれも、自分の窓が開いていなければ何もしないこと(機能の ON / OFF によらず呼ぶ)
g.INV_WIDTH_FOLLOWERS = {"Another_inventory_on_width", "Another_inventory_cat_on_width",
                         "Another_warehouse_setting_on_width", "Cc_helper_setting_on_width",
                         "Cc_helper_status_on_width", "No_check_on_width", "Aethergem_manager_on_width",
                         "Mini_addons_hair_enchant_on_width"}

function g.inventory_width_init()
    -- 保存してある幅は、ログイン後に初めて開いたときに反映される。ボタンだけ並べ直せばよい
    -- (窓は開くときに今の幅を見る)
    if type(INV_FIXED_FIT_ALL) == "function" then
        g.setup_hook_and_event(g.addon, "INV_FIXED_FIT_ALL", "_nexus_addons_p_INV_FIXED_FIT_ALL", true)
    end
    -- 設定ボタンで幅を選んだとき。INV_FIXED_FIT_ALL はこの途中で呼ばれ、その後に素が見出しや
    -- ヘアエンチャントの窓を直すので、追従は全部終わったここで行う
    if type(INV_SETTING_CHOOSE_WIDTH) == "function" then
        g.setup_hook_and_event(g.addon, "INV_SETTING_CHOOSE_WIDTH", "_nexus_addons_p_INV_SETTING_CHOOSE_WIDTH", true)
    end
end

function _nexus_addons_p_INV_FIXED_FIT_ALL()
    local inventory = ui.GetFrame("inventory")
    if inventory and g.inventory_toolbar_width ~= inventory:GetWidth() then
        g.inventory_toolbar_width = inventory:GetWidth()
        g.inventory_toolbar_layout()
    end
end

function _nexus_addons_p_INV_SETTING_CHOOSE_WIDTH()
    local inventory = ui.GetFrame("inventory")
    if not inventory or g.inventory_followed_width == inventory:GetWidth() then
        return
    end
    g.inventory_followed_width = inventory:GetWidth()
    g.vlog("インベントリの幅が %d になった(左端 %d)", inventory:GetWidth(), g.inventory_left())
    g.inventory_toolbar_layout()
    for _, name in ipairs(g.INV_WIDTH_FOLLOWERS) do
        if type(_G[name]) == "function" then
            local ok, err = pcall(_G[name])
            if not ok then
                g.vlog("{#FF6347}インベントリの幅に合わせる %s で失敗 %s{/}", name, tostring(err))
            end
        end
    end
end

-- ===== 分類のタブの絵(旧来のインベントリのタブ絵) =====
-- 2026-12-25 のパッチで素のインベントリは文字のフィルタになったが、旧来のタブ絵
-- (ui.ipf/baseskinset/baseskinset.xml の inventory_* / alchemy_item_tab。38x61、押した絵は *_clicked)は
-- クライアントに残っている。分類(INV_GET_ITEM_TAG のタグ)ごとに絵を当てて、Another Warehouse の左のタブと
-- Another Inventory の左の列で使う。**素の分類は旧来のタブと 1 対 1 ではない**ので、近い絵を当てている:
--   外形 = 鎧の絵(defense) / 入場券 = 巻物の絵(recipe) / 製造 = 錬金の絵(alchemy_item_tab) /
--   コイン = TP の絵(premium) / 考古学 = 聖物の絵(relic_gem)
-- 表に無いタグ(素が足したもの)は「すべて」の絵にする(名前はツールチップで出す)。
g.INV_TAG_ICONS = {
    All = "inventory_main",
    Favorite = "inventory_favorite",
    Equip = "inventory_equip",
    Gem = "inventory_gem",
    Card = "inventory_card",
    Look = "inventory_defense",
    Growth = "inventory_material",
    Entry = "inventory_recipe",
    Consume = "inventory_supplies",
    Craft = "alchemy_item_tab",
    Coin = "inventory_premium",
    Life = "inventory_housing",
    Archeology = "inventory_relic_gem",
    Quest = "inventory_quest",
    Other = "inventory_main"
}
g.INV_TAG_ICON_W = 40 -- 旧来の Another Warehouse と同じ大きさ(素の絵は 38x61)
g.INV_TAG_ICON_H = 55

-- 分類のタブ(絵)を作る / 選び直す。押したときの処理は呼び出し側で付ける
function g.inv_tag_icon_tab(parent, name, x, y, tag, selected, tooltip)
    local image = g.INV_TAG_ICONS[tag] or g.INV_TAG_ICONS.All
    local pic = parent:CreateOrGetControl("picture", name, x, y, g.INV_TAG_ICON_W, g.INV_TAG_ICON_H)
    AUTO_CAST(pic)
    pic:SetOffset(x, y)
    pic:SetEnableStretch(1)
    pic:SetImage(selected and (image .. "_clicked") or image)
    pic:EnableHitTest(1)
    pic:SetClickSound("inven_arrange")
    if tooltip then
        pic:SetTextTooltip("{@st59}" .. tooltip)
    end
    return pic
end

-- 旧来のインベントリの分類タブ(inventype_Tab。0=全部 1=装備 4=カード 6=ジェム …)を選ぶ。
-- 2026-12-25 のパッチで inventype_Tab は「バッグの番号」の隠しタブになった(inventory.xml で visible="false"、
-- 素の inventory.lua は GetSelectItemIndex をバッグの番号として読む)。分類のつもりで選ぶと
-- 勝手に別のバッグへ切り替わるので、新しいインベントリ(分類ツリー inventree_* が無い)では何もしない。
function g.inv_select_category_tab(tab, index)
    if not tab then
        return
    end
    local inventory = ui.GetFrame("inventory")
    if inventory and GET_CHILD_RECURSIVELY(inventory, "inventree_Equip") == nil then
        return
    end
    tab:SelectTab(index)
end
