-- 一覧のカテゴリ見出し。**並び順がそのまま画面の並び順**になる。
--
-- 各エントリの category がここの name のどれかを指す。指していない(綴り違い・書き忘れ)と
-- そのアドオンは末尾の "misc" へ落ちる。**黙って落ちると気付けない**ので、
-- docs/tests/test_core.lua の [18] が「全エントリの category がここに在るか」を検査する。
-- カテゴリを増やすときは、ここへ足してからエントリ側の category を書くこと。
--
-- misc は受け皿でもあるので消さないこと(上記の検査を通していても、将来 category を
-- 書き忘れたエントリが実機で無言のまま消えるより、その他へ出るほうがまだよい)。
g._nexus_addons_p_sections = {{
    name = "storage",
    ja = "倉庫・アイテム",
    kr = "창고・아이템",
    etc = "Storage & Items"
}, {
    name = "gear",
    ja = "強化・装備",
    kr = "강화・장비",
    etc = "Gear & Enhancement"
}, {
    name = "battle",
    ja = "戦闘支援",
    kr = "전투 지원",
    etc = "Combat"
}, {
    name = "content",
    ja = "ダンジョン・コンテンツ",
    kr = "던전・콘텐츠",
    etc = "Dungeons & Content"
}, {
    name = "char",
    ja = "キャラクター・移動",
    kr = "캐릭터・이동",
    etc = "Character & Travel"
}, {
    name = "misc",
    ja = "その他",
    kr = "기타",
    etc = "Other"
}}

g._nexus_addons_p = {{
    key = "aethergem_manager",
    category = "gear",
    updated = "2.29.0",
    updated_note_jp = "2026-12-25 の新しいインベントリでボタンがバッグのスロットに重なっていたので、タイトル帯へ移しました",
    updated_note_en = "The inventory button overlapped bag slots in the new inventory (2026-12-25), so it moved to the title bar",
    -- 「更新」の印(g.badge_of)。**採番するまでは g.VER_NEXT を書くこと**
    -- (CLAUDE.md の「バージョン情報はリリース時にだけ上げる」。release-prep で実際の版へ置き換える)。
    data = {
        use = 0,
        name = "Aethergem Manager",
        frame_use = false,
        config_func = "",
        old_init_func = "AETHERGEM_MGR_ON_INIT"
    }
}, {
    key = "acquire_relic_reward",
    category = "gear",
    data = {
        use = 0,
        name = "Acquire Relic Reward",
        frame_use = false,
        config_func = "",
        old_init_func = "ACQUIRERELICREWARD_ON_INIT"
    }
}, {
    key = "ancient_auto_set",
    category = "gear",
    updated = "2.28.0",
    updated_note_jp = "アシスターの入れ替えを素の入れ替えと同じ判定に通すようにしました。空いた枠の入れ替えを送っていたのと、プリセットの枠を消すと止まっていたのを直しました",
    updated_note_en = "Assister swaps now go through the game's own swap checks. Fixed sending swaps for empty slots and an error when clearing a preset slot",
    data = {
        use = 0,
        name = "Ancient Auto Set",
        frame_use = false,
        config_func = "",
        old_init_func = "ANCIENT_AUTOSET_ON_INIT"
    }
}, --[[{
    key = "ancient_monster_bookshelf",
    category = "content",
    data = {
        use = 0,
        name = "Ancient Monster Bookshelf",
        frame_use = false,
        config_func = "",
        old_init_func = "ANCIENTMONSTERBOOKSHELF_ON_INIT"
    }
},]] {
    key = "another_warehouse",
    category = "storage",
    -- 「更新」の印(g.badge_of)。**採番するまでは g.VER_NEXT を書くこと**
    -- (CLAUDE.md の「バージョン情報はリリース時にだけ上げる」。release-prep で実際の版へ置き換える)。
    updated = "2.30.0",
    updated_note_jp = "消費のその他から、以前のプレミアムの品物を「プレミアム」の小見出しへ分けました。出入庫の設定画面がインベントリに重ならないよう、幅をインベントリの左端までに収めました",
    updated_note_en = "Former premium items are now split from Consume > Other into a Premium group. The item transfer settings window now fits left of the inventory",
    data = {
        use = 0,
        name = "Another Warehouse",
        frame_use = true,
        config_func = "Another_warehouse_setting_frame_init",
        old_init_func = "ANOTHER_WAREHOUSE_ON_INIT"
    }
}, {
    key = "another_inventory",
    category = "storage",
    since = "2.29.0",
    updated = g.VER_NEXT,
    updated_note_jp = "カテゴリの並び順を変えたり、自分でカテゴリを作って分類を割り当てたりできるようにしました(⚙ またはインベントリのボタンの右クリック)。右クリックで武器を装備するときに弾かれにくくしました",
    updated_note_en = "You can now reorder categories, create your own and assign classes to them (gear button, or right-click the inventory button). Right-click equipping weapons is now rejected less often",
    data = {
        use = 0,
        name = "Another Inventory",
        frame_use = true,
        config_func = "Another_inventory_cat_open",
        old_init_func = "",
        list_mode = 0, -- 1 = カテゴリ別の一覧で表示中(タイトル帯のボタンで切り替え)
        equip_view = "equip", -- 一覧の上の枠: "equip" = 装備 / "look" = 外見(ヘアコスなど)
        collapsed = {}, -- 畳んだ見出し(カテゴリ / 分類のキー "タグ/小分類" → true)
        -- カテゴリの組み替え(another_inventory_category.lua の冒頭)。既定から変えたものだけを持つ
        cat_order = {},
        cat_custom = {},
        cat_assign = {},
        cat_split = {}
    }
}, {
    key = "always_status",
    category = "char",
    data = {
        use = 0,
        name = "Always Status",
        frame_use = true,
        config_func = "Always_status_info_setting",
        old_init_func = "ALWAYS_STATUS_ON_INIT"
    }
}, {
    key = "archeology_helper",
    category = "content",
    updated = "2.29.0",
    updated_note_jp = "2026-12-25 の新しいインベントリに合わせて、遺物の番号と NEW の印、遺物を拾ったときに止まるのを直しました。祭壇・入場画面ではインベントリのフィルタでアーキオロジーに絞ります。遺物の並べ替えとセクション分けは新しいインベントリでは使えなくなったので終了しました",
    updated_note_en = "Relic numbers, NEW marks and an error when picking up relics were fixed for the new inventory (2026-12-25). The altar and entry screens now use the inventory's Archeology filter. Relic sorting and sections were retired as the new inventory cannot support them",
    data = {
        use = 0,
        name = "Archeology Helper",
        frame_use = true,
        config_func = "Archeology_helper_setting_frame",
        old_init_func = "ARCHEOLOGY_HELPER_ON_INIT"
    }
}, {
    key = "auto_map_change", --
    category = "char",
    data = {
        use = 0,
        name = "Auto Map Change",
        frame_use = false,
        config_func = "",
        old_init_func = "AUTOMAPCHANGE_ON_INIT"
    }
}, {
    key = "auto_pet_summon",
    category = "char",
    data = {
        use = 0,
        name = "Auto Pet Summon",
        frame_use = false,
        config_func = "",
        old_init_func = "AUTO_PET_SUMMON_ON_INIT"
    }
}, {
    key = "auto_repair",
    category = "storage",
    data = {
        use = 0,
        name = "Auto Repair",
        frame_use = true,
        config_func = "Auto_repair_settings_frame_init",
        old_init_func = "AUTO_REPAIR_ON_INIT"
    }
}, {
    key = "battle_ritual",
    category = "battle",
    data = {
        use = 0,
        name = "Battle Ritual",
        frame_use = true,
        config_func = "Battle_ritual_settings_frame",
        old_init_func = ""
    }
}, {
    key = "boss_action_monitor",
    category = "battle",
    since = "2.26.0",
    updated = "2.27.0",
    updated_note_jp = "「共通」の件にパターン（例: 火の障壁）の条件と繰り返しの間隔を付けられるようにし、週間ボス共通にパターンの件を最初から入れました",
    updated_note_en = "Common entries can require a pattern (e.g. Fire Wall) and repeat at an interval; Weekly Boss (all) now comes with pattern entries",
    data = {
        use = 0,
        name = "Boss Action Monitor",
        frame_use = true,
        config_func = "Boss_action_monitor_setting",
        old_init_func = ""
    }
}, {
    key = "boss_direction",
    category = "battle",
    data = {
        use = 0,
        name = "Boss Direction",
        frame_use = true,
        config_func = "Boss_direction_settings_frame_init",
        old_init_func = "BOSS_DIRECTION_ON_INIT"
    }
}, {
    key = "boss_gauge",
    category = "battle",
    data = {
        use = 0,
        name = "Boss Gauge",
        frame_use = false,
        config_func = "",
        old_init_func = "BOSS_GAUGE_ON_INIT"
    }
}, {
    key = "bulk_sales",
    category = "storage",
    data = {
        use = 0,
        name = "Bulk Sales",
        frame_use = false,
        config_func = "",
        old_init_func = "BULK_SALES_ON_INIT"
    }
}, {
    key = "cc_helper",
    category = "char",
    -- 「更新」の印(g.badge_of)。**採番するまでは g.VER_NEXT を書くこと**
    updated = "2.29.0",
    updated_note_jp = "2026-12-25 の新しいインベントリでボタンがバッグのスロットに重なっていたので、タイトル帯へ移しました。倉庫を開いたままの搬入・搬出で倉庫が閉じる・途中で止まる・終了後に閉じる設定が効かない、を直しました。倉庫を開いている間、登録した物をいま装備できているかの一覧を出すようにしました",
    updated_note_en = "The inventory button overlapped bag slots in the new inventory (2026-12-25), so it moved to the title bar. Fixed the storage closing or stalling during put / take-out, and the close-when-done option not closing it. While the team storage is open, a panel shows whether each registered item is equipped",
    data = {
        use = 0,
        name = "Character Change Helper",
        frame_use = false,
        config_func = "",
        old_init_func = "CC_HELPER_ON_INIT" -- CC_HELPER_ON_INIT
    }
}, {
    key = "characters_item_serch",
    category = "storage",
    -- 「更新」の印(g.badge_of)。**採番するまでは g.VER_NEXT を書くこと**
    updated = "2.29.0",
    updated_note_jp = "2026-12-25 の新しいアイコン列で右クリックが効かなくなっていたのを直しました。右下の「アイテム」のアイコンを右クリックすると開きます。表示名の綴りを Search に直しました",
    updated_note_en = "Right-click stopped working with the new icon bar (2026-12-25). Right-click the Items icon at the bottom right to open it. Fixed the name spelling to Search",
    data = {
        use = 0,
        -- 表示名だけ綴りを直した(Serch → Search)。キー・関数名・保存先・old_init_func は
        -- 本家との共存の待ち合わせに使うので characters_item_serch のまま変えないこと
        name = "Characters Item Search",
        frame_use = true,
        config_func = "Characters_item_serch_toggle_frame",
        old_init_func = "CHARACTERS_ITEM_SERCH_ON_INIT"
    }
}, {
    key = "continue_reinforce",
    category = "gear",
    updated = "2.32.0",
    updated_note_jp = "目標の強化値を指定できるようにしました。成功しても、その強化値になるまで強化を続けます",
    updated_note_en = "You can now set a target reinforcement level. Reinforcing continues after a success until that level is reached",
    data = {
        use = 0,
        name = "Continue Reinforce",
        frame_use = false,
        config_func = "",
        old_init_func = "CONTINUERF_ON_INIT"
    }
}, {
    key = "cupole_manager",
    category = "gear",
    data = {
        use = 0,
        name = "Cupole Manager",
        frame_use = false,
        config_func = "",
        old_init_func = "CUPOLE_MANAGER_ON_INIT"
    }
}, {
    key = "debuff_notice",
    category = "battle",
    updated = "2.22.0",
    updated_note_jp = "表示位置を動かせるようにしました。アドオン一覧の歯車で位置合わせの窓が出るので、ドラッグして置きたい場所へ動かします(「初期位置」で元の位置に戻せます)",
    updated_note_en = "The display can now be moved. The gear in the addon list opens a placement window; drag it where you want (Reset returns it to the original position)",
    data = {
        use = 0,
        name = "Debuff Notice",
        frame_use = true,
        config_func = "Debuff_notice_move_frame",
        old_init_func = "DEBUFF_NOTICE_ON_INIT",
        -- 表示位置。0 / 0 は「動かしていない」= targetbuff 基準の従来の位置(Debuff_notice_pos)
        x = 0,
        y = 0
    }
}, {
    key = "dungeon_rp_charger",
    category = "content",
    data = {
        use = 0,
        name = "Dungeon RP Charger",
        frame_use = false,
        config_func = "",
        old_init_func = "DUNGEONRPCHARGER_ON_INIT"
    }
}, {
    key = "easy_buff",
    category = "battle",
    updated = "2.19.0",
    updated_note_jp = "他人の装備メンテナンスの窓の上に、メシ屋と同じくプリセットのボタンを並べました。店を開いたときに自動で実行するかどうかを、キャラごとに選べるようにしました(既定は ON)",
    updated_note_en = "Preset buttons now appear at the top of another player's equipment maintenance window, like the food shop. Auto-run on opening the shop can be turned off per character (on by default)",
    data = {
        use = 0,
        name = "Easy Buff",
        frame_use = true,
        config_func = "Easy_buff_config_frame",
        old_init_func = "EASYBUFF_ON_INIT"
    }
}, {
    key = "goddess_icor_manager",
    category = "gear",
    updated = "2.29.0",
    updated_note_jp = "2026-12-25 の新しい女神装備の画面に合わせて、刻印保存・ランダムオプションの適用を直しました。素の窓を開くと崩れて止まっていたのも直しました。新しいインベントリでボタンがバッグのスロットに重なっていたので、タイトル帯へ移しました",
    updated_note_en = "Fixed engrave saving and random option apply for the new goddess equipment screen (2026-12-25), and an error that broke the game's window when opened. The inventory button overlapped bag slots in the new inventory (2026-12-25), so it moved to the title bar",
    data = {
        use = 0,
        name = "Goddess Icor Manager",
        frame_use = false,
        config_func = "",
        old_init_func = "GODDESS_ICOR_MANAGER_ON_INIT"
    }
}, {
    key = "guild_event_warp",
    category = "content",
    updated = "2.28.0",
    updated_note_jp = "レイド・週間ボスのマップで移動を止める判定が効いていなかったのを直しました(素の封鎖線の移動ボタンと同じく、そこでは移動しません)",
    updated_note_en = "Fixed the check that should block moving from raid and weekly boss maps (like the vanilla button, it no longer moves there)",
    data = {
        use = 0,
        name = "Guild Event Warp",
        frame_use = false,
        config_func = "",
        old_init_func = "GUILDEVENTWARP_ON_INIT"
    }
}, {
    key = "indun_list_viewer",
    category = "content",
    -- 「更新」の印(g.badge_of)。**採番するまでは g.VER_NEXT を書くこと**
    updated = "2.29.0",
    updated_note_jp = "2026-12-25 の新しいステータス窓で代表クラスを変えたとき、一覧が更新されなかったのを直しました",
    updated_note_en = "Fixed the list not updating when the representative class is changed in the new status window (2026-12-25)",
    data = {
        use = 0,
        name = "Indun List Viewer",
        frame_use = true,
        config_func = "Indun_list_viewer_title_frame_open",
        old_init_func = "INDUN_LIST_VIEWER_ON_INIT"
    } --
}, {
    key = "indun_panel",
    category = "content",
    -- 「更新」の印(g.badge_of)。**採番するまでは g.VER_NEXT を書くこと**
    updated = "2.32.0",
    updated_note_jp = "パーティに入っていないと、チャレンジやレイドのボタンを押しても入場・自動マッチングの窓が開かなかったのを直しました",
    updated_note_en = "Fixed the entry / auto-match window not opening from the challenge and raid buttons when not in a party",
    data = {
        use = 0,
        name = "Indun Panel",
        frame_use = false,
        config_func = "",
        old_init_func = "INDUN_PANEL_ON_INIT"
    }
}, {
    key = "instant_cc",
    category = "char",
    data = {
        use = 0,
        name = "Instant CC",
        frame_use = true,
        config_func = "Instant_cc_settings_frame_init",
        old_init_func = "INSTANTCC_ON_INIT"
    }
}, {
    key = "job_change_helper",
    category = "char",
    updated = "2.29.0",
    updated_note_jp = "2026-12-25 の新しいインベントリでボタンがバッグのスロットに重なっていたので、タイトル帯へ移しました",
    updated_note_en = "The inventory button overlapped bag slots in the new inventory (2026-12-25), so it moved to the title bar",
    data = {
        use = 0,
        name = "Job Change Helper",
        frame_use = false,
        config_func = "",
        old_init_func = "JOB_CHANGE_HELPER_ON_INIT"
    }
}, {
    key = "lets_go_home",
    category = "char",
    updated = "2.28.0",
    updated_note_jp = "トークンが無いときにトークンワープの要求を送っていたのを直しました。トークンが無ければワープスクロールを使います",
    updated_note_en = "Fixed sending a token warp request without a token. Without a token, the warp scroll is used",
    data = {
        use = 0,
        name = "Lets Go Home",
        frame_use = true,
        config_func = "Lets_go_home_settings_frame",
        old_init_func = "LETS_GO_HOME_ON_INIT"
    }
}, {
    key = "login_bonus_control",
    category = "misc",
    since = "2.22.0",
    data = {
        use = 0,
        name = "Login Bonus Control",
        frame_use = true,
        config_func = "Login_bonus_control_settings_frame",
        old_init_func = ""
    }
}, {
    key = "market_voucher",
    category = "storage",
    data = {
        use = 0,
        name = "Market Voucher",
        frame_use = false,
        config_func = "",
        old_init_func = "MARKET_VOUCHER_ON_INIT"
    }
}, {
    key = "monster_card_changer",
    category = "gear",
    -- 「更新」の印(g.badge_of)。**採番するまでは g.VER_NEXT を書くこと**
    updated = "2.29.0",
    updated_note_jp = "2026-12-25 の新しいカード窓に合わせて、プリセットの表示・適用・名前の変更を直しました。新しいインベントリでボタンがバッグのスロットに重なっていたので、タイトル帯へ移しました。倉庫を開いている間はカード窓を開かずに動きます(開くと倉庫が閉じるため)",
    updated_note_en = "Fixed preset display, apply and rename for the new card window (2026-12-25). The inventory button overlapped bag slots in the new inventory (2026-12-25), so it moved to the title bar. While the team storage is open, MCC works without opening the card window (opening it closes the storage)",
    data = {
        use = 0,
        name = "Monster Card Changer",
        frame_use = false,
        config_func = "",
        old_init_func = "MONSTERCARD_CHANGE_ON_INIT"
    }
}, {
    key = "monster_kill_count",
    category = "content",
    data = {
        use = 0,
        name = "Monster Kill Count",
        frame_use = true,
        config_func = "Monster_kill_count_information_context",
        old_init_func = "KLCOUNT_ON_INIT"
    }
}, {
    key = "muteki",
    category = "battle",
    updated = "2.12.0",
    updated_note_jp = "バフごとにエフェクトと大きさ・出し方を選べるようにしました（エフェクト透明度を下げていても出せます）",
    updated_note_en = "You can now choose the effect, its size and how it is played per buff (it can show even with low effect transparency)",
    data = {
        use = 0,
        name = "Muteki",
        frame_use = true,
        config_func = "Muteki_setting_frame_init",
        old_init_func = "MUTEKI2EX_ON_INIT"
    }
}, {
    key = "my_buffs_control",
    category = "battle",
    updated = "2.29.0",
    updated_note_jp = "2026-12-25 の新しいバフ欄で、隠したバフの残り時間の文字だけが残っていたのを直しました",
    updated_note_en = "Fixed the remaining-time text of hidden buffs staying on screen with the new buff bar (2026-12-25)",
    data = {
        use = 0,
        name = "My Buffs Control",
        frame_use = true,
        config_func = "My_buffs_control_setting_menu",
        old_init_func = "MY_BUFFS_ON_INIT"
    }
}, {
    key = "no_check",
    category = "misc",
    updated = "2.33.0",
    updated_note_jp = "設定画面を追加し、確認の省略などを項目ごとに ON / OFF できるようにしました（今までの機能は ON のままです）。女神の証ショップなどで、回数を変えたときの材料の自動登録と、確認画面を飛ばしてすぐ交換する機能も選べます（この 2 つは最初は OFF）",
    updated_note_en = "Added a settings window where each feature can be turned ON / OFF (existing ones stay ON). In the exchange shops you can also turn on automatic material registration when the count changes, and trading at once without the confirmation (these two are OFF by default)",
    data = {
        use = 0,
        name = "No Check",
        frame_use = true,
        config_func = "No_check_settings_frame_init",
        -- 設定画面の項目。並びと文言は no_check.lua の No_check_settings_options。
        -- 前からある機能は 1(設定画面ができる前と同じ動きにする)
        skip_item_use = 1,
        skip_cardbook = 1,
        skip_card_equip = 1,
        skip_card_remove = 1,
        skip_gem_remove = 1,
        skip_unbind = 1,
        skip_channel = 1,
        fill_destroy_text = 1,
        moru_repeat = 1,
        inventory_button = 1,
        shop_auto_register = 0, -- 交換ショップ: 回数を変えたら材料を自動登録
        shop_skip_review = 0, -- 交換ショップ: 確認画面を飛ばす(押した時点で交換される)
        old_init_func = "NOCHECK_ON_INIT"
    }
}, {
    key = "other_character_skill_list",
    category = "char",
    updated = "2.7.0",
    updated_note_jp = "代表クラスを選んでいるキャラのアイコンが空欄になっていたのを修正しました",
    updated_note_en = "Fixed a blank icon for characters with a representative class picked",
    data = {
        use = 0,
        name = "Other Character Skill List",
        frame_use = true,
        config_func = "Other_character_skill_list_frame_open",
        old_init_func = "OTHER_CHARACTER_SKILL_LIST_ON_INIT"
    }
}, {
    key = "party_icon_only",
    category = "battle",
    since = "2.4.0",
    updated = "2.5.0",
    updated_note_jp = "掴み代の帯を右クリックすると「展開する / 格納する」を選べるようにしました。展開中は素の表示に戻り、Mini Addons のパーティ情報まわりも動きます",
    updated_note_en = "Right-click the header band to choose Expand / Collapse; while expanded the vanilla display returns and the Mini Addons party info features work again",
    data = {
        use = 0,
        name = "Party Icon Only",
        frame_use = false,
        config_func = "",
        old_init_func = "",
        -- 展開表示か(0 = 格納 = アイコンだけ)。掴み代の帯の右クリックで切り替える。
        -- **data に置くのは利用者の設定として settings.json へ残すため**
        -- (既定に無いキーはプルーニングで消える)。
        expanded = 0
    }
}, {
    key = "party_keeper",
    category = "content",
    since = "2.19.0",
    data = {
        use = 0,
        name = "Party Keeper",
        frame_use = true,
        config_func = "Party_keeper_settings_frame",
        old_init_func = ""
    }
}, {
    key = "party_marker",
    category = "battle",
    data = {
        use = 0,
        name = "Party Marker",
        frame_use = false,
        config_func = "",
        old_init_func = "PARTYMARKER_ON_INIT"
    }
}, {
    key = "pick_item_tracker",
    category = "storage",
    data = {
        use = 0,
        name = "Pick Item Tracker",
        frame_use = false,
        config_func = "",
        old_init_func = "PICK_ITEM_TRACKER_ON_INIT"
    }
}, {
    key = "quickslot_operate",
    category = "battle",
    updated = "2.9.0",
    updated_note_jp = "偽りの輝翼 / 堕落した審判の翼のハードでも、属性に合わせたポーションへ差し替えるようにしました",
    updated_note_en = "Potions are now also swapped by race in Hard of False Radiant Wings / Fallen Judgment Wings",
    data = {
        use = 0,
        name = "Quickslot Operate",
        -- 設定はクイックスロットバー上の QSO ボタンにも出しているが、あれは
        -- quickslotnexpbar の子なのでジョイスティックモードでは押せない。
        -- 一覧側からも開けるようにする(Quickslot_operate_config_open のコメント参照)。
        frame_use = true,
        config_func = "Quickslot_operate_config_open",
        old_init_func = "QUICKSLOT_OPERATE_ON_INIT"
    }
}, {
    key = "relic_change",
    category = "gear",
    data = {
        use = 0,
        name = "Relic Change",
        frame_use = false,
        config_func = "",
        old_init_func = "RELIC_CHANGE_ON_INIT"
    }
}, {
    key = "revival_timer",
    category = "battle",
    updated = "2.26.0",
    updated_note_jp = "設定画面の入力欄を、Enter を押さなくても閉じたときに保存するようにしました（タイトルの誤りも直しました）",
    updated_note_en = "Settings inputs are now saved when you close the window, even without pressing Enter (also fixed the window title)",
    data = {
        use = 0,
        name = "Revival Timer",
        frame_use = true,
        config_func = "Revival_timer_setting",
        old_init_func = "REVIVAL_TIMER_ON_INIT"
    }
}, {
    key = "save_quest",
    category = "content",
    updated = g.VER_NEXT,
    updated_note_jp = "2026-12-25 の新しいクエストウィンドウで、クエストを新しく保存・ショートカット登録できなかったのを直しました",
    updated_note_en = "Fixed being unable to save new quests or add shortcuts in the new quest window (2026-12-25)",
    data = {
        use = 0,
        name = "Save Quest",
        frame_use = true,
        config_func = "Save_quest_settings",
        old_init_func = "SAVEQUEST_ON_INIT"
    }
}, {
    key = "separate_buff_custom",
    category = "battle",
    data = {
        use = 0,
        name = "Separate Buff Custom",
        frame_use = true,
        config_func = "Separate_buff_custom_settings",
        old_init_func = ""
    }
}, {
    key = "silent_velnice_ranking",
    category = "content",
    data = {
        use = 0,
        name = "Silent Velnice Ranking",
        frame_use = false,
        config_func = "",
        old_init_func = "SILENTVELNICERANKING_ON_INIT"
    }
}, {
    key = "skill_gem_tooltip",
    category = "gear",
    -- 「更新」の印(g.badge_of)。**採番するまでは g.VER_NEXT を書くこと**
    updated = "2.17.0",
    updated_note_jp = "インベントリから無くなったアイテム(展示した遺物など)のツールチップでエラーが出ていたのを直しました",
    updated_note_en = "Fixed an error on tooltips of items no longer in the inventory (such as exhibited relics)",
    data = {
        use = 0,
        name = "Skill Gem Tooltip",
        frame_use = false,
        config_func = "",
        old_init_func = "SKILLGEMTOOLTIP_ON_INIT"
    }
}, {
    key = "status_point_check",
    category = "char",
    updated = "2.29.0",
    updated_note_jp = "2026-12-25 の新しいステータス窓(F1)にボタンを出すようにしました",
    updated_note_en = "The button now appears in the new status window (F1, 2026-12-25)",
    data = {
        use = 0,
        name = "Status Point Check",
        frame_use = true,
        config_func = "Status_point_check_frame",
        old_init_func = "STATUSPOINTCHECK_ON_INIT"
    }
}, {
    key = "sub_map",
    category = "char",
    data = {
        use = 0,
        name = "Sub Map",
        frame_use = true,
        config_func = "Sub_map_settings",
        old_init_func = "SUB_MAP_ON_INIT"
    }
}, {
    key = "sub_slotset",
    category = "storage",
    data = {
        use = 0,
        name = "Sub Slotset",
        frame_use = true,
        config_func = "Sub_slotset_setting",
        old_init_func = "SUB_SLOTSET_ON_INIT"
    }
}, {
    key = "tavern_of_soul",
    category = "misc",
    data = {
        use = 0,
        name = "Tavern of Soul",
        frame_use = true,
        config_func = "Tavern_of_soul_main_frame_init",
        old_init_func = ""
    } --
}, {
    key = "vakarine_equip",
    category = "storage",
    updated = "2.7.0",
    updated_note_jp = "設定画面を作り直しました。チェックを 2 列に並べたので下が切れなくなり、部位の「全部えらぶ / 全部はずす」が付きました。設定画面をドラッグで動かせるようになり、位置も覚えます。背景は半透明です。「フレームを固定」は小さいアイコンのことなので「アイコンを固定」に直しました",
    updated_note_en = "Rebuilt the settings window: the checkboxes are in two columns so nothing is cut off, there is a select-all / clear-all button for the slots, the window can be dragged and remembers its position, and the background is translucent. Lock frame is renamed Lock the icon because that is what it affected",
    data = {
        use = 0,
        name = "Vakarine Equip",
        frame_use = true,
        config_func = "Vakarine_equip_config_frame_open",
        old_init_func = "VAKARINE_EQUIP_ON_INIT"
    } --
}, {
    -- 個別配布されている mini_addons を同梱したもの。old_init_func に個別版の入口を
    -- 書いておくと、20_lifecycle.lua が「個別版が入っていたら use=0 にして案内を出す」
    -- 既存の経路に自動で乗る。同梱版側は大文字の *_ON_INIT を定義していないので、
    -- ここで自分自身を誤検出することはない。
    key = "mini_addons",
    category = "misc",
    -- 「更新」の印(g.badge_of)。**採番するまでは g.VER_NEXT を書くこと**
    updated = "2.29.0",
    updated_note_jp = "2026-12-25 のゲームのアップデートで止まっていた機能を直しました(初期化が途中で止まる・PT バフ非表示・ヘアエンチャント・特性の並べ替え・封鎖戦報酬の受け取りなど)。イコル検索は新しいインベントリでは効かなくなりました",
    updated_note_en = "Fixed features broken by the 2026-12-25 game update (initialization stopping midway, party buff hiding, hair enchant, ability sort, siege reward claiming, etc.). Icor search no longer works with the new inventory",
    data = {
        use = 0,
        name = "Mini Addons",
        frame_use = true,
        config_func = "Mini_addons_SETTING_FRAME_INIT",
        old_init_func = "MINI_ADDONS_ON_INIT"
    } --
}, {
    -- 同上。こちらは設定画面を持たず、マーケットを開くと出るウィンドウが本体。
    key = "market_favorite_rebuild",
    category = "storage",
    -- 「更新」の印(g.badge_of)。**採番するまでは g.VER_NEXT を書くこと**
    -- (CLAUDE.md の「バージョン情報はリリース時にだけ上げる」。release-prep で実際の版へ置き換える)。
    updated = "2.10.0",
    updated_note_jp = "受領箱の「販売取り消し」に**再出品ボタン**を足しました。押すと受け取って販売タブを開き、出品したときと同じ単価・個数・販売期間を入れた状態にします(**登録は押しません**。最低価格を見てから自分で押せます)。ツールチップの販売単価と販売個数も 3 桁ごとの桁区切りで出すようにしました",
    updated_note_en = "Added a Relist button to Sale cancelled rows in the receive box. It receives the item, opens the Sell tab and fills in the same unit price, quantity and period (it does NOT press Register, so you can check the lowest price first). The unit price and quantity in the tooltip are now comma-separated",
    data = {
        use = 0,
        name = "Market Favorite Rebuild",
        frame_use = false,
        config_func = "",
        old_init_func = "MARKET_FAVORITE_REBUILD_ON_INIT"
    } --
}}

g._nexus_addons_p_trans = {
    ["mini_addons"] = {
        ja = "{ol}ちょっとした便利機能の詰合せ{nl}個別版 Mini Addons を入れている場合はそちらが優先されます",
        etc = "{ol}A collection of handy little features{nl}If the standalone Mini Addons is installed, it takes priority",
        kr = "{ol}소소하고 유용한 기능들의 모음집{nl}개별 버전 Mini Addons가 설치된 경우 그쪽이 우선됩니다"
    },
    ["market_favorite_rebuild"] = {
        ja = "{ol}マーケットのお気に入り登録と検索を強化{nl}個別版 Market Favorite Rebuild を入れている場合はそちらが優先されます",
        etc = "{ol}Enhances market favorites and search{nl}If the standalone Market Favorite Rebuild is installed, it takes priority",
        kr = "{ol}마켓 즐겨찾기 등록과 검색을 강화{nl}개별 버전 Market Favorite Rebuild가 설치된 경우 그쪽이 우선됩니다"
    },
    ["bulk_sales"] = {
        ja = "{ol}雑貨屋で大量販売出来るスロットセットを提供",
        etc = "{ol}Provide slots for bulk selling at a grocery store",
        kr = "{ol}잡화점에서 대량으로 판매 가능한 슬롯 세트 제공"
    },
    ["auto_map_change"] = {
        ja = "{ol}マップ移動時のダイアログ選択を自動化",
        etc = "{ol}Automate Dialogue Selection during Map Movement",
        kr = "{ol}맵 이동 시 다이얼로그 선택 자동화"
    },
    ["ancient_auto_set"] = {
        ja = "{ol}アシスターセットをキャラ毎に自動で付け替えます{nl}事前にアシスター保管箱で設定必要",
        etc = "{ol}Automatically swap Ancient Sets per character{nl}Requires prior setup in the Ancient Storage",
        kr = "{ol}어시스터 세트를 캐릭터별로 자동으로 교체{nl}미리 어시스터 보관함에서 설정 필요"
    },
    ["auto_pet_summon"] = {
        ja = "{ol}キャラ毎に最後に連れていたペットを自動で召喚します",
        etc = "{ol}Automatically summon the last-used pet for each character",
        kr = "{ol}캐릭터별로 마지막에 데리고 있던 펫을 자동으로 소환"
    },
    ["acquire_relic_reward"] = {
        ja = "{ol}ebisukeさん作成{nl}自動でレリッククエスト報酬を受け取ります{nl}マップ切替時などにゲームがクラッシュするバグ修正済",
        etc = "{ol}Created by ebisuke{nl}Automatically accepts Relic Quest rewards{nl}Fixed a bug causing the game to crash during map transitions",
        kr = "{ol}ebisuke님 제작{nl}레릭 퀘스트 보상을 자동으로 수령{nl}맵 전환 시 게임이 충돌하는 버그 수정 완료"
    },
    ["auto_repair"] = {
        ja = "{ol}装備の耐久を監視して30%未満になると緊急修理キットを使用して自動で修理します{nl}女神の証商店からの自動補充機能付き",
        etc = "{ol}Monitors equipment durability and automatically repairs{nl}it using an Emergency Repair Kit when durability drops below 30%{nl}Includes automatic resupply from the Goddess's Token Shop",
        kr = "{ol}장비 내구도를 감시하여 30% 미만 시 긴급 수리 키트로 자동 수리{nl}여신의 증표 상점 자동 보충 기능 포함"
    },
    ["boss_direction"] = {
        ja = "{ol}ボスが向いている方向を矢印でお知らせ",
        etc = "{ol}Arrow indicates the direction the boss is facing",
        kr = "{ol}보스가 향하는 방향을 화살표로 표시"
    },
    ["cupole_manager"] = {
        ja = "{ol}クポル未登録キャラでも自動で呼び出します",
        etc = "{ol}Automatically summons the Cupole{nl}even for characters without one registered",
        kr = "{ol}쿠폴 미등록 캐릭터라도 자동으로 소환"
    },
    ["dungeon_rp_charger"] = {
        ja = "{ol}meldavyさん作成{nl}聖域で自動でレリックポイントを補充します",
        etc = "{ol}Created by meldavy{nl}Automatically replenishes Relic Points in Sanctuary",
        kr = "{ol}meldavy님 제작{nl}성역에서 레릭 포인트를 자동으로 보충"
    },
    ["guild_event_warp"] = {
        ja = "{ol}画面右上の小さいボタンから封鎖戦マップの1チャンネルと{nl}ギルドアジトにワープ",
        etc = "{ol}Warp to Channel 1 of the Blockade Battle Map or to the guild agit{nl}from the button in the upper right corner of the screen",
        kr = "{ol}화면 오른쪽 상단의 작은 버튼으로 봉쇄전 맵의 1채널과{nl}길드 아지트로 워프"
    },
    ["instant_cc"] = {
        ja = "{ol}ebisukeさん作成{nl}キャラクターチェンジを簡易にします",
        etc = "{ol}Created by ebisuke{nl}Simplifies character switching",
        kr = "{ol}ebisuke님 제작{nl}캐릭터 변경을 간소화"
    },
    ["job_change_helper"] = {
        ja = "{ol}装備解除など、転職を簡易にします",
        etc = "{ol}Simplifies job change, such as unequipping gear",
        kr = "{ol}장비 해제 등, 전직을 간소화"
    },
    ["aethergem_manager"] = {
        ja = "{ol}エーテルジェムの付け替えを自動化{nl}キャラ毎の設定が必要です",
        etc = "{ol}Automate Aethergem equipping/swapping{nl}Settings are required for each character",
        kr = "{ol}에테르 젬 교체 자동화{nl}캐릭터별 설정이 필요합니다"
    },
    ["party_icon_only"] = {
        ja = "{ol}パーティ情報を職業アイコンだけにします{nl}クリック判定もアイコンの範囲だけになります",
        etc = "{ol}Reduce the party info to job icons only{nl}Clicks pass through everywhere except the icons",
        kr = "{ol}파티 정보를 직업 아이콘만 표시{nl}클릭 판정도 아이콘 범위로 축소"
    },
    ["party_keeper"] = {
        ja = "{ol}今のPTを保存しておき、後から同じPTへ入り直します{nl}PTが残っていて、リンク参加が許可されている場合だけ入れます",
        etc = "{ol}Save the current PT and rejoin the same PT later{nl}Works only while the PT exists and allows link join",
        kr = "{ol}현재 파티를 저장해 두고 나중에 같은 파티에 다시 참가{nl}파티가 남아 있고 링크 참가가 허용된 경우에만 참가 가능"
    },
    ["party_marker"] = {
        ja = "{ol}Charbonさん作成{nl}パーティーメンバーの頭上にアイコンを付けます",
        etc = "{ol}Created by Charbon{nl}Add an icon above the party members' heads",
        kr = "{ol}Charbon님 제작{nl}파티 멤버의 머리 위에 아이콘을 표시"
    },
    ["boss_action_monitor"] = {
        ja = "{ol}ボスの行動を HP と残り時間で前もって知らせます{nl}ボスごとに「HP 50% でシールド」「残り 4:30 でシールド」のように登録します",
        etc = "{ol}Alerts you before boss actions by HP and remaining time{nl}Register per boss, e.g. \"shield at 50% HP\" or \"shield at 4:30 left\"",
        kr = "{ol}보스의 행동을 HP와 남은 시간으로 미리 알림{nl}보스마다 \"HP 50%에서 실드\", \"남은 시간 4:30에 실드\"처럼 등록"
    },
    ["boss_gauge"] = {
        ja = "{ol}ボスゲージにスタン値とシールド値を表示します",
        etc = "{ol}Display Stun value and Shield value on the boss gauge",
        kr = "{ol}보스 게이지에 스턴 수치와 쉴드 수치 표시"
    },
    ["always_status"] = {
        ja = "{ol}ステータスを常に表示します",
        etc = "{ol}Always display status",
        kr = "{ol}스테이터스를 항상 표시"
    },
    ["characters_item_serch"] = {
        ja = "{ol}各キャラクターのアイテム検索{nl}インベントリボタン右クリックでも作動",
        etc = "{ol}Item search for each character{nl}Also activates by right-clicking the Inventory button",
        kr = "{ol}각 캐릭터의 아이템 검색{nl}인벤토리 버튼 오른쪽 클릭으로도 작동"
    },
    ["continue_reinforce"] = {
        ja = "{ol}ゴッデス装備連続強化",
        etc = "{ol}Goddes equipment continuous reinforcement",
        kr = "{ol}갓데스 장비 연속 강화"
    },
    ["debuff_notice"] = {
        ja = "{ol}自分が与えたデバフを見やすく表示{nl}表示位置は歯車ボタンで動かせます",
        etc = "{ol}Clearly display the debuffs inflicted by oneself{nl}Use the gear button to move the display",
        kr = "{ol}자신이 부여한 디버프를 보기 쉽게 표시{nl}표시 위치는 톱니바퀴 버튼으로 옮길 수 있습니다"
    },
    ["easy_buff"] = {
        ja = "{ol}Kiicchanさん作成{nl}各種商店でバフ自動付与",
        etc = "{ol}Created by Kiicchan{nl}Automatic buff application at various shops",
        kr = "{ol}Kiicchan님 제작{nl}각종 상점에서 버프 자동 부여"
    },
    ["monster_kill_count"] = {
        ja = "{ol}フィールド狩りで倒したモンスターをカウント{nl}アイテムドロップ情報取得",
        etc = "{ol}Count monsters defeated in field hunting{nl}Acquire item drop information",
        kr = "{ol}필드 사냥으로 처치한 몬스터 카운트{nl}아이템 드롭 정보 획득"
    },
    ["pick_item_tracker"] = {
        ja = "{ol}アイテム取得情報表示",
        etc = "{ol}Display item acquisition information",
        kr = "{ol}아이템 획득 정보 표시"
    },
    ["lets_go_home"] = {
        ja = "{ol}ホームタウンのホームチャンネルにワープします",
        etc = "{ol}Warp to the hometown's home channel",
        kr = "{ol}홈타운의 홈 채널로 워프"
    },
    ["login_bonus_control"] = {
        ja = "{ol}ログインボーナスの画面をキャラごとに{nl}表示する / 表示しない / 自動で受け取る",
        etc = "{ol}Per character, show / hide / auto-receive{nl}the login bonus (attendance) window",
        kr = "{ol}출석 보상 창을 캐릭터별로{nl}표시 / 숨김 / 자동 수령"
    },
    ["market_voucher"] = {
        ja = "{ol}マーケットでの取引履歴表示",
        etc = "{ol}Show market trade history",
        kr = "{ol}마켓에서의 거래 내역 표시"
    },
    ["monster_card_changer"] = {
        ja = "{ol}モンスターカードプリセットを使いやすくします{nl}カード自動着脱、自動搬出入",
        etc = "{ol}Improve usability of monster card presets{nl}Automatic card equipping/unequipping, automatic transfer in/out",
        kr = "{ol}몬스터 카드 프리셋을 사용하기 쉽게 개선{nl}카드 자동 장착/해제, 자동 반출입"
    },
    ["my_buffs_control"] = {
        ja = "{ol}バフ欄を移動可能にして、選択したバフを非表示にします{nl}街では動作しません",
        etc = "{ol}Make the buff panel movable and hide selected buffs{nl}Does not operate in city",
        kr = "{ol}버프 목록을 이동 가능하게 하고, 선택한 버프를 숨깁니다{nl}마을에서는 동작하지 않습니다"
    },
    ["quickslot_operate"] = {
        ja = "{ol}クイックスロットの女神ポーションをレイド毎に付け替えます{nl}ストレートモード、保存、読込機能もあります",
        etc = "{ol}Change the Goddess Potion in the quick slot for each raid{nl}Straight mode, save, and load functions are also available",
        kr = "{ol}퀵슬롯의 여신 포션을 레이드마다 교체{nl}스트레이트 모드, 저장, 불러오기 기능도 제공"
    },
    ["relic_change"] = {
        ja = "{ol}レリックシアンジェム付替えを簡易に",
        etc = "{ol}Simplify relic Cyan Gem swapping",
        kr = "{ol}레릭 시안 젬 교체를 간소화"
    },
    ["revival_timer"] = {
        ja = "{ol}普通のタイマー{nl}チャットコマンド'/rtimer'で作動",
        etc = "{ol}Normal timer{nl}Operates with the chat command '/rtimer'",
        kr = "{ol}일반 타이머{nl}채팅 명령어 '/rtimer'로 작동"
    },
    ["vakarine_equip"] = {
        ja = "{ol}ヴァカリネの恩恵を5箇所装着している場合{nl}レイドなどで装備を脱着します",
        etc = "{ol}When 5 Vakarine's Blessings are equipped{nl}this automatically equips/unequips gear during raids, etc",
        kr = "{ol}바카리네의 은총 5부위 장착 시{nl}레이드 등에서 장비를 장착/해제"
    },
    ["no_check"] = {
        ja = "{ol}各種確認を消します{nl}インベントリ検索窓横にボタンあります",
        etc = "{ol}Disable various confirmations{nl}Button is next to the inventory search window",
        kr = "{ol}각종 확인 창을 끕니다{nl}인벤토리 검색창 옆에 버튼 위치"
    },
    ["sub_map"] = {
        ja = "{ol}小さなマップを表示します",
        etc = "{ol}Show small map",
        kr = "{ol}미니맵을 표시"
    },
    ["separate_buff_custom"] = {
        ja = "{ol}セパレートバフフレームを改造します",
        etc = "{ol}Customize the separated buff frame",
        kr = "{ol}분리된 버프 프레임을 개조합니다"
    },
    ["skill_gem_tooltip"] = {
        ja = "{ol}ebisukeさん作成{nl}スキルジェムにツールチップを表示",
        etc = "{ol}Created by ebisuke{nl}Display tooltip on skill gems",
        kr = "{ol}ebisuke님 제작{nl}스킬 젬에 툴팁 표시"
    },
    ["save_quest"] = {
        ja = "{ol}weizlogyさん作成{nl}ワープ用のクエスト誤完了防止",
        etc = "{ol}Created by weizlogy{nl}Prevent accidental completion of warp quests",
        kr = "{ol}weizlogy님 제작{nl}워프용 퀘스트 오완료 방지"
    },
    ["silent_velnice_ranking"] = {
        ja = "{ol}ebisukeさん作成{nl}ヴェルニケのランキングを非表示にします{nl}TABキー押下でランキング表示",
        etc = "{ol}Created by ebisuke{nl}Hides the Velnice Ranking{nl}Press TAB key to show rankings",
        kr = "{ol}ebisuke님 제작{nl}벨니스 랭킹을 숨깁니다{nl}TAB 키를 누르면 랭킹 표시"
    },
    ["status_point_check"] = {
        ja = "{ol}torahamuさん作成{nl}ステータスポイントがもらえるクエストのクリア状況表示",
        etc = "{ol}Created by torahamu{nl}Display the clear status of quests that grant status points",
        kr = "{ol}torahamu님 제작{nl}스탯 포인트 획득 퀘스트의 클리어 상황 표시"
    },
    ["another_warehouse"] = {
        ja = "{ol}ebisukeさん作成{nl}チーム倉庫改造アドオンの保守改造版",
        etc = "{ol}Created by ebisuke{nl}Maintenance and modification version of the Team Storage Modification addon",
        kr = "{ol}ebisuke님 제작{nl}팀 창고 개조 애드온의 유지보수 및 개량 버전"
    },
    ["another_inventory"] = {
        ja = "{ol}インベントリをカテゴリの見出し付きの一覧で表示します{nl}バッグを切り替えずに、スクロールだけで全部見られます",
        etc = "{ol}Shows the inventory as a list with category headers{nl}See everything by scrolling, without switching bags",
        kr = "{ol}인벤토리를 카테고리 제목이 붙은 목록으로 표시합니다{nl}가방을 바꾸지 않고 스크롤만으로 전부 볼 수 있습니다"
    },
    ["cc_helper"] = {
        ja = "{ol}各種装備をインベントリのボタンで倉庫から出し入れして着脱をします",
        etc = "{ol}Various equipment is deposited/withdrawn from storage{nl}and equipped/unequipped via a button in the inventory",
        kr = "{ol}각종 장비를 인벤토리 버튼으로 창고에서 꺼내거나 넣으며 장착 및 해제합니다"
    },
    ["sub_slotset"] = {
        ja = "{ol}weizlogyさん作成{nl}クイックスロットを追加します",
        etc = "{ol}Created by weizlogy{nl}Adds Quick Slots",
        kr = "{ol}weizlogy님 제작{nl}퀵 슬롯을 추가합니다" --
    },
    ["indun_panel"] = {
        ja = "{ol}チャレンジやレイドに入る支援パネルを表示します",
        etc = "{ol}Displays the support panel for entering Challenges and Raids",
        kr = "{ol}챌린지나 레이드에 진입할 때 지원 패널을 표시합니다"
    },
    ["muteki"] = {
        ja = "{ol}writ312さん作成{nl}バフ表示をわかりやすく",
        etc = "{ol}Created by writ312{nl}Improve the clarity of the buff display",
        kr = "{ol}writ312님 제작{nl}버프 표시를 이해하기 쉽게 만드세요"
    },
    ["indun_list_viewer"] = {
        ja = "{ol}レイドのクリア状況を一覧表示{nl}Indun Panelの戻るボタン左クリックでも表示",
        etc = "{ol}Display a list of raid clear status{nl}Also displays the Indun Panel when left-clicking the Back button",
        kr = "{ol}레이드 완료 상황을 목록으로 표시{nl}'Indun Panel'의 '뒤로가기' 버튼을 왼쪽 클릭해도 표시"
    },
    ["other_character_skill_list"] = { --
        ja = "{ol}各キャラクターの錬成スキルや強化値を一覧表示{nl}Indun Panelの戻るボタン右クリックでも表示",
        etc = "{ol}Display a list of each character's alchemic skills and enhancement values{nl}Also displays the Indun Panel when right-clicking the Back button",
        kr = "{ol}각 캐릭터의 연성 스킬 및 강화 수치를 목록으로 표시{nl}'Indun Panel'의 '뒤로가기' 버튼을 오른쪽 클릭해도 표시"
    },
    ["battle_ritual"] = {
        ja = "{ol}レイド前の儀式を自動化します{nl}ソロの時しか動きません{nl}ミニマップの左上のアイコンで切替",
        etc = "{ol}Automates the pre-raid ritual{nl}Only works when playing solo{nl}Switch using the icon in the upper left corner of the mini-map",
        kr = "{ol}레이드 전의 의식을 자동화합니다{nl}솔로 플레이 시에만 작동합니다{nl}미니맵의 왼쪽 상단 아이콘으로 전환"
    },
    ["goddess_icor_manager"] = { -- 
        ja = "{ol}インベントリにボタンが出来ます{nl}イコルのオプション付与を一覧表示して簡易化します",
        etc = "{ol}A button will be added to the inventory{nl}It simplifies Icor option{nl}granting by displaying them in a list",
        kr = "{ol}인벤토리에 버튼이 생깁니다{nl}이코르의 옵션 부여를 일람 표시하여 간소화합니다"
    },
    ["tavern_of_soul"] = { -- "archeology_helper"
        ja = "{ol}簡易検索用データベース",
        etc = "{ol}Simplified search database",
        kr = "{ol}간이 검색용 데이터베이스"
    },
    ["archeology_helper"] = { -- "archeology_helper"--"ancient_monster_bookshelf"
        ja = "{ol}アーキオロジー用アドオン",
        etc = "{ol}Addon for Archaeology",
        kr = "{ol}아키올로지용 애드온"
    } --[[,
    ["ancient_monster_bookshelf"] = { -- "archeology_helper"--"ancient_monster_bookshelf"
        ja = "{ol}ebisukeさん作成{nl}アシスターカード整理アドオン",
        etc = "{ol}Created by ebisuke{nl}Addon for Organizing Assister Cards",
        kr = "{ol}ebisuke님 제작{nl}어시스터 카드 정리 애드온"
    }]]
}
