-- Run with luajit docs/tests/test_mini_addons_frames.lua from the repository root.
-- Load the whole Mini Addons scope so the timer, event and teardown use the same code.
local function read(path)
    local f = assert(io.open("nexus_addons_p/src/" .. path, "r"))
    local source = f:read("*a")
    f:close()
    return source
end

local targets = assert(read("build_manifest.json"):match('"targets"%s*:%s*(%b{})'))
local parts = {"local g = ..."}
for path in targets:gmatch('"(addons/mini_addons/[^"]+%.lua)"') do
    parts[#parts + 1] = read(path)
end
local core = {settings = {}, vlog = function() end, unregister_msg_by_prefix = function() return 0 end}
assert(loadstring(table.concat(parts, "\n"), "@mini_addons"))(core)
local mini = ADDONS.norisan.MINI_ADDONS_P
local potion = {x = 5, y = 8}
mini.settings = {cupole_portion = potion}
mini.initialized = true

local function noop() end
local frames = {restart = {IsVisible = function() return 1 end}}
ui = {GetFrame = function(name) return frames[name] end, DestroyFrame = noop}
AUTO_CAST = noop
GET_CHILD_RECURSIVELY = function(frame, name) return frame[name] end
Mini_addons_partymember_get_map = noop
Mini_addons_MINIMIZED_TOTAL_SHOP_BUTTON_CLICK = noop
Mini_addons_INV_ICON_USE = noop
Mini_addons_BGM_PLAY_LIST = noop
Mini_addons_convenience_off_rehide = noop
Mini_addons_save_settings = noop
local members = {Count = function() return 0 end}
session = {party = {GetPartyMemberList = function() return members end}}

local main, ready, item, queries = "26", true, 0, 0
GetMyPCObject = function() return {} end
GetMyAccountObj = function() if ready then return {} end end
GET_CUPOLE_EQUIP_INFO = function() return {main, "26", "29"} end
GET_CUPOLE_CLASS_BY_INDEX = function(index)
    if index == 26 or index == 29 then return {} end
end
GET_CUPOLE_SPECIAL_ITEMS = function(_, index)
    queries = queries + 1
    if index == 29 then return -1, 0 end
    if item == "error" then error("Unavailable Kupole data") end
    return item, -1
end

local function frame()
    local values = {}
    return {
        writes = 0, visible = 1, skin = "original", w = 620, h = 110, layer = 45,
        SetUserValue = function(_, k, v) values[k] = tostring(v) end,
        GetUserValue = function(_, k) return values[k] or "None" end,
        IsVisible = function(f) return f.visible end,
        GetSkinName = function(f) return f.skin end,
        GetWidth = function(f) return f.w end,
        GetHeight = function(f) return f.h end,
        GetOriginalWidth = function() return 700 end,
        GetLayerLevel = function(f) return f.layer end,
        GetX = function(f) return f.x end, GetY = function(f) return f.y end,
        SetPos = function(f, x, y) f.x, f.y = x, y end,
        ShowWindow = function(f, v) f.visible, f.writes = v, f.writes + 1 end,
        SetSkinName = function(f, v) f.skin, f.writes = v, f.writes + 1 end,
        Resize = function(f, w, h) f.w, f.h, f.writes = w, h, f.writes + 1 end,
        SetLayerLevel = function(f, v) f.layer, f.writes = v, f.writes + 1 end
    }
end

local function create_frames()
    local cup, box, party = frame(), frame(), frame()
    frames.cupole_external_addon, frames.buff_separatedlist, frames.partyinfo = cup, {gbox = box}, party
    return cup, box, party
end

local function tick(on)
    potion.use, mini.settings.separated_buff, mini.settings.party_info = on, on, on
    assert(Mini_addons_runupdate_5() == 1)
end

local cup, box, party = create_frames()
local function check_off()
    local count = cup.writes + box.writes + party.writes
    tick(0)
    Mini_addons_PARTY_BUFFLIST_UPDATE(party, "PARTY_BUFFLIST_UPDATE")
    tick(0)
    assert(cup.writes + box.writes + party.writes == count, "OFF must not overwrite other addons")
end

-- A saved position still applies even if another addon hid the potion frame.
cup.visible = 0
check_off()
assert(cup.visible == 0 and cup.x == 5 and cup.y == 8)
potion.x, potion.y = 0, 0
cup.x, cup.y = 25, 50
check_off()
assert(potion.def_x == 25 and potion.def_y == 50)
cup.x, cup.y = 70, 90
Mini_addons_cupole_portion_frame_save(cup)
cup.x, cup.y = 0, 0
box.skin, party.layer = "None", 0
tick(1)
tick(0)
assert(cup.visible == 0 and cup.x == 70 and cup.y == 90 and box.skin == "None" and party.layer == 0)
assert(queries == 0)

-- A hide belongs to the frame, but the current main Kupole decides whether
-- the game still wants it visible. The second item must not affect the result.
local function release(index, available, value, expected)
    cup, box, party = create_frames()
    main = "26"
    tick(1)
    main, ready, item = index, available, value
    tick(0)
    assert(cup.visible == expected and cup:GetUserValue("MINI_ADDONS_P_HIDDEN") == "0")
    local calls = queries
    main, ready, item = "26", true, 0
    check_off()
    assert(queries == calls)
end
release("29", true, 0, 0)
release("26", true, 0, 1)
release("26", true, 98765, 1)
release("-1", true, 0, 0)
release(nil, true, 0, 0)
release("999", true, 0, 0)
release("26", false, 0, 0)
release("26", true, nil, 0)
release("26", true, "error", 0)

-- Simulate a map change where the client reuses the hidden frame without showing it.
mini.get_frame = function() return {RunUpdateScript = noop} end
mini.setup_hook, core.register_msg = noop, noop
Mini_addons_ON_UPDATE_QUESTINFOSET_2, Mini_addons_quest_update = noop, noop
local function release_after_map_change(index, expected)
    cup, box, party = create_frames()
    cup.SetEventScript = noop
    main = "26"
    tick(1)
    main = index
    Mini_addons_GAME_START()
    tick(1)
    assert(cup.visible == 0 and cup.writes == 1)
    tick(0)
    assert(cup.visible == expected and cup.writes == 1 + expected)
    assert(cup:GetUserValue("MINI_ADDONS_P_HIDDEN") == "0")
    check_off()
end
release_after_map_change("29", 0)
release_after_map_change("26", 1)

-- Restore only once, keeping the height calculated by the client.
cup, box, party = create_frames()
tick(1)
assert(cup.visible == 0 and box.skin == "None" and party.w == 250 and party.layer == 0)
cup.visible = 1
tick(1)
assert(cup.visible == 0)
party.h = 135
local count = party.writes
mini.settings.party_info = 0
Mini_addons_PARTY_BUFFLIST_UPDATE(party, "PARTY_BUFFLIST_UPDATE")
assert(party.w == 620 and party.layer == 45 and party.h == 135 and party.writes == count + 2)
tick(0)
assert(cup.visible == 1 and box.skin == "original")
cup.visible, box.skin, party.w, party.layer = 0, "external", 410, 26
check_off()

-- A newer change to one property must not prevent restoring the others.
cup, box, party = create_frames()
tick(1)
box.skin, party.w = "external", 440
tick(0)
assert(box.skin == "external" and party.w == 440 and party.layer == 45)
tick(1)
party.layer = 77
tick(0)
assert(party.w == 440 and party.layer == 77)
check_off()

-- Changing buff counts must not turn a temporary width into the restore target.
local buffs = 1
local slot = {IsVisible = function() return 1 end, GetIcon = function() return {} end}
local slots = {GetSlotCount = function() return buffs end, GetSlotByIndex = function() return slot end}
local member = {GetAID = function() return "test" end}
function members:Count() return 1 end
function members:Element() return member end
function party:GetChild() return {buffList = slots} end
GET_CHILD = GET_CHILD_RECURSIVELY
tick(1)
assert(party.w == 275)
buffs = 3
Mini_addons_PARTY_BUFFLIST_UPDATE(party, "PARTY_BUFFLIST_UPDATE")
assert(party.w == 325)
tick(0)
assert(party.w == 440 and party.layer == 77)
function members:Count() return 0 end

-- A recreated control has no pending restore. Missing controls must not stop the timer.
tick(1)
cup, box, party = create_frames()
cup.visible, box.skin, party.w, party.layer = 0, "None", 250, 0
check_off()
frames.cupole_external_addon, frames.buff_separatedlist = nil, nil
party.w = 620
tick(1)
assert(party.w == 250)
frames.buff_separatedlist, frames.partyinfo = {}, nil
tick(0)

-- Party Icon Only owns the folded width. Unfolding rebuilds the layout.
cup, box, party = create_frames()
tick(1)
core.settings.party_icon_only = {use = 1, expanded = 0}
party.w = 50
tick(0)
assert(party.w == 50 and party.layer == 45)
-- Once released, even a layout matching the last Mini Addons width belongs to its new owner.
core.settings.party_icon_only.expanded = 1
party.w = 250
check_off()

-- Turning off Mini Addons stops the timer, so it cannot perform a later restore.
party.w = 700
tick(1)
mini_addons_on_init()
assert(cup.visible == 1 and box.skin == "original" and party.w == 700 and party.layer == 45)
mini.initialized = true
tick(1)
main = "29"
mini_addons_on_init()
assert(cup.visible == 0 and cup:GetUserValue("MINI_ADDONS_P_HIDDEN") == "0")
print("Mini Addons frame tests passed")
