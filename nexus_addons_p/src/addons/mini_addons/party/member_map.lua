-- パーティーメンバーの場所表示
-- 場所の文字を PT 情報の行へ置く。
-- 2026-12-25 の作り直しで行(素の controlset "partyinfo"、高さ 78)の並びが変わった。
-- 以前は行の左上に場所を置き、名前を上へずらして空けていたが、今の名前(name_text)は
-- 上寄せの y=8 に Lv(lvbox)と横並びで置かれているので、同じずらし方(SetPos(x, -12))だと
-- 名前が行の外へ出て隠れ、左上の場所の文字も Lv に重なっていた。
-- 名前は素の位置のまま触らず、場所は HP/SP のゲージ(x=76、下端 y=65)の下の空きへ置く。
-- 素は描き直すたびに名前の位置を lvbox から決め直す(partyinfo.lua の PARTYINFO_RENDER_MEMBER)。
g.mini_addons_pt_location_x = 76
g.mini_addons_pt_location_y = 64
function Mini_addons_partymember_place_location(row, index, text)
    -- 以前は名前の末尾に並び順の番号を付けていた(location0 など)。並びが入れ替わると古い番号の文字が
    -- 残って重なるので、行ごとに 1 つの名前にする
    for n = 0, 4 do
        local old = row:GetChild("location" .. n)
        if old then
            old:ShowWindow(0)
        end
    end
    local location = row:CreateOrGetControl("richtext", "mini_addons_location", 0, 0, 0, 0)
    AUTO_CAST(location)
    location:EnableHitTest(0)
    if location:GetUserValue("LOCATION_TEXT") ~= text then
        location:SetUserValue("LOCATION_TEXT", text)
        location:SetText(text)
        core_g.vlog("mini_addons: PT の場所 %s %s を x=%d y=%d に置いた (行の高さ %d)", row:GetName(), text,
            g.mini_addons_pt_location_x, g.mini_addons_pt_location_y, row:GetHeight())
    end
    location:SetOffset(g.mini_addons_pt_location_x, g.mini_addons_pt_location_y)
    location:ShowWindow(1)
end

function Mini_addons_partymember_get_map()
    if g.settings.pt_info == 0 then
        return
    end
    -- **Party Icon Only が「格納」のときは触らない。** あちらは行をアイコンだけに畳むので、
    -- ここで足す location<n> は 5 秒ごとに作られては 0.5 秒後に隠される、の繰り返しになる。
    -- 「展開」に切り替えられているときは素の表示へ戻っているので、こちらも普通に出す。
    local pio = core_g.settings and core_g.settings.party_icon_only
    if pio and pio.use == 1 and pio.expanded ~= 1 then
        return
    end
    local list = session.party.GetPartyMemberList(PARTY_NORMAL)
    local count = list:Count()
    if count == 1 then
        return
    end
    local party_info = ui.GetFrame("partyinfo")
    if not party_info then
        return
    end
    for i = 0, count - 1 do
        local party_member_info = list:Element(i)
        if party_member_info and party_member_info:GetMapID() > 0 then
            local map_cls = GetClassByType("Map", party_member_info:GetMapID())
            if map_cls then
                local party_info_ctrl_set = party_info:GetChild("PTINFO_" .. party_member_info:GetAID())
                if party_info_ctrl_set then
                    Mini_addons_partymember_place_location(party_info_ctrl_set, i,
                        string.format("{s12}{ol}[%s-%d]", map_cls.Name, party_member_info:GetChannel() + 1))
                end
            end
        end
    end
end
