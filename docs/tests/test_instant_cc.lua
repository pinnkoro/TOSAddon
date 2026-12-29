-- instant_cc のバラックでの待ち方を luajit 上で検査する（ゲーム不要）。
--
-- 2026-12-29 のクライアントから、層の切り替えを 0.2 秒ごとに送り直す作りでは
-- 高い確率でキャラを選べずに終わった。送る間隔と、読み込みが遅くても待てることを固定する。
--
-- 使い方（リポジトリルートから）:
--     luajit docs/tests/test_instant_cc.lua

local SRC = "nexus_addons_p/src/addons/instant_cc/instant_cc.lua"

local f = assert(io.open(SRC, "r"), "読めない（リポジトリルートから実行すること）: " .. SRC)
local src = f:read("*a")
f:close()
local g = assert(loadstring("local g = {}\n" .. src .. "\nreturn g", "@" .. SRC))()
g.lang, g.FUNCS = "Japanese", {}
g.vlog = function(fmt, ...) string.format(fmt, ...) end

local failed = 0
local function check(name, got, want)
    if got == want then
        print("ok   " .. name)
    else
        failed = failed + 1
        print(string.format("FAIL %s: got=%s want=%s", name, tostring(got), tostring(want)))
    end
end

-- バラックのふり。層を送ってから load_ticks 回たつとキャラが読み込まれる。
-- 読み込み中に送り直すと最初からになる（いちばん厳しい想定）
local now, layer_sent, select_sent, loaded_at, load_ticks, selected, ignore_select
local started, messages, to_login, scripts
local function info(cid) return { GetCID = function() return cid end } end
local gamestart = {
    RunUpdateScript = function(_, name) scripts[name] = true end,
    StopUpdateScript = function(_, name) scripts[name] = nil end
}
ui = {
    GetFrame = function() return gamestart end,
    SysMsg = function(msg) messages = messages + 1 end
}
GET_CHILD_RECURSIVELY = function() return { SetCheck = function() end } end
app = { BarrackToLogin = function() to_login = to_login + 1 end }
barrack = {
    SelectBarrackLayer = function()
        layer_sent[#layer_sent + 1] = now
        loaded_at = now + load_ticks
    end,
    SelectCharacterByCID = function(cid)
        select_sent = select_sent + 1
        if ignore_select > 0 then
            ignore_select = ignore_select - 1
        elseif loaded_at and now >= loaded_at then
            selected = cid
        end
    end,
    GetBarrackPCInfoByCID = function(cid)
        return loaded_at and now >= loaded_at and info(cid) or nil
    end,
    GetGameStartAccount = function() return selected and info(selected) or nil end
}
BARRACK_TO_GAME = function() started = started + 1 end

local POLL = "Instant_cc_poll"
local function run(ticks_to_load, opt)
    opt = opt or {}
    now, layer_sent, select_sent, loaded_at = 0, {}, 0, nil
    load_ticks, selected, ignore_select = ticks_to_load, opt.selected, opt.ignore_select or 0
    started, messages, to_login, scripts = 0, 0, 0, {}
    g.instant_cc.do_cc = { cid = "target", layer = 2 }
    g.instant_cc.wait = nil
    Instant_cc_BARRACK_START_FRAME_OPEN(gamestart)
    while scripts[POLL] and now < 1000 do
        now = now + 1
        if opt.reopen_at == now then
            Instant_cc_BARRACK_START_FRAME_OPEN(gamestart)
        end
        if _G[POLL](gamestart) ~= 1 then
            scripts[POLL] = nil
        end
    end
end

run(0)
check("すぐ読み込めたら入る", started, 1)
check("すぐ読み込めたら層は 1 回だけ", #layer_sent, 1)

run(20, { selected = "other" })
check("読み込みに 4 秒かかっても入る", started, 1)
check("4 秒なら層を送り直さない", #layer_sent, 1)
check("読み込み前には選択を送らない", select_sent, 1)

run(3, { selected = "other", ignore_select = 1 })
check("選択を 1 回無視されても入る", started, 1)

run(20, { reopen_at = 10 })
check("途中で画面が開き直しても入る", started, 1)
check("開き直しても層を送り直さない", #layer_sent, 1)

run(10000)
check("読み込めなければゲームに入らない", started, 0)
check("失敗の知らせは 1 回", messages, 1)
check("失敗してもログイン画面へ戻さない", to_login, 0)
check("失敗したら予約を消す", g.instant_cc.do_cc, nil)
check("層の送り直しは 5 秒おき", layer_sent[2] - layer_sent[1], 25)
check("20 秒で 4 回まで", #layer_sent, 4)
Instant_cc_BARRACK_START_FRAME_OPEN(gamestart)
check("失敗後に画面が開いても再開しない", scripts[POLL], nil)

run(0)
Instant_cc_BARRACK_START_FRAME_OPEN(gamestart)
check("入る操作の後に画面が開いても二重に始めない", scripts[POLL], nil)

if failed > 0 then
    print(failed .. " 件失敗")
    os.exit(1)
end
print("全件 OK")
