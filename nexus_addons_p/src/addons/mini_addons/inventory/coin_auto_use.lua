-- 傭兵団コイン、女神コイン、王国再建団コインを取得時、自動で使用
function Mini_addons_INV_ICON_USE(mini_addons)
    if g.settings.coin_use == 0 then
        return
    end
    if g.get_map_type() ~= "City" then
        return
    end
    local god_protection = ui.GetFrame("godprotection")
    if god_protection:IsVisible() == 1 then
        return
    end
    local inv_item_list = session.GetInvItemList()
    local guid_list = inv_item_list:GetGuidList()
    local cnt = guid_list:Count()
    for i = 0, cnt - 1 do
        local guid = guid_list:Get(i)
        local inv_item = inv_item_list:GetItemByGuid(guid)
        local item_obj = GetIES(inv_item:GetObject())
        for _, coin_id in ipairs(COIN_ITEM) do
            -- 鍵を掛けたコインは使わない。INV_ICON_USE に渡すと 0.5 秒ごとに
            -- 「ロックされています」が出続けるので、渡す前に飛ばす
            if item_obj.ClassID == coin_id and inv_item.isLockState ~= true then
                -- item.UseByGUID を直に呼ばず、右クリックと同じ INV_ICON_USE を通す
                -- (HP・クールタイムの判定を素に任せる)
                INV_ICON_USE(inv_item)
                -- ログイン直後の「サーバーから応答を受けられませんでした(38)」の切り分け用
                core_g.vlog("mini_addons: コインを自動で使った %s (ClassID=%d)", tostring(item_obj.ClassName),
                            item_obj.ClassID)
                return
            end
        end
    end
end
