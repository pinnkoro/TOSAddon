-- コインショップの数値を拡張
--
-- **素の戻り値(確定した回数)を必ず返すこと。** 呼び出し元の EARTHTOWERSHOP_CHANGECOUNT は、
-- これで受取数と必要数を計算してから画面下の交換回数(dockCount)を合わせる。nil を返すと計算で落ち、
-- 裏の回数だけが増えて表示が変わらない(材料登録などで再同期されるまで古いまま)。
--
-- 2026-12-25 からの新しいショップ画面(ledgerMaterialsTitle を持つ行)では、設定が ON でも素に任せる。
-- 素の LEDGER_RECEIPT が 9999 回を超える交換を受け付けず、入力欄も 4 桁までなので、
-- 上限だけ外すと「入力できるのに交換できない」になる。
function Mini_addons_EARTHTOWERSHOP_CHANGECOUNT_NUM_CHANGE(ctrlset, change)
    local is_ledger = ctrlset:GetChild("ledgerMaterialsTitle") ~= nil
    if g.settings.coin_count ~= 1 or is_ledger then
        local origin = g.FUNCS["EARTHTOWERSHOP_CHANGECOUNT_NUM_CHANGE"]
        if not origin then
            core_g.vlog("{#FF6347}coin_shop: 素の EARTHTOWERSHOP_CHANGECOUNT_NUM_CHANGE の控えが無い{/}")
            return 0
        end
        local count = origin(ctrlset, change)
        core_g.vlog("coin_shop: 素に任せる row=%s change=%s count=%s ledger=%s coin_count=%s", ctrlset:GetName(),
            tostring(change), tostring(count), tostring(is_ledger), tostring(g.settings.coin_count))
        return count
    end
    local recipe_cls = GetClass("ItemTradeShop", ctrlset:GetName())
    local edit_item_count = GET_CHILD_RECURSIVELY(ctrlset, "itemcount")
    local count_text = tonumber(edit_item_count:GetText()) or 0
    count_text = count_text + change
    local target_acc = TryGetProp(recipe_cls, "TargetAccountProperty", "None")
    local max_target_acc = TryGetProp(recipe_cls, "MaxTargetAccountProperty", 99999)
    if target_acc ~= "None" then
        local now = TryGetProp(GetMyAccountObj(), target_acc, 0)
        if now + count_text > max_target_acc then
            count_text = math.max(0, max_target_acc - now)
        end
    end
    if count_text < 0 then
        count_text = 0
    elseif count_text > 99999 then
        count_text = 99999
    end
    if recipe_cls.NeedProperty ~= "None" then
        local s_obj = GetSessionObject(GetMyPCObject(), "ssn_shop")
        local s_count = TryGetProp(s_obj, recipe_cls.NeedProperty)
        if s_count < count_text then
            count_text = s_count
        end
    end
    if recipe_cls.AccountNeedProperty ~= "None" then
        local a_obj = GetMyAccountObj()
        local s_count = TryGetProp(a_obj, recipe_cls.AccountNeedProperty)
        local frame = ui.GetFrame("earthtowershop")
        local shop_type = frame:GetUserValue("SHOP_TYPE")
        if IS_OVERBUY_ITEM(shop_type, recipe_cls, a_obj) == true then
            s_count = count_text
            if IS_EXCEED_OVERBUY_COUNT(shop_type, a_obj, recipe_cls, 1) == true then
                s_count = 0
            end
            local max_over_buy = TryGetProp(recipe_cls, "MaxOverBuyCount", 100)
            local current_over_buy = TryGetProp(a_obj, TryGetProp(recipe_cls, "OverBuyProperty", "None"), 0)
            count_text = max_over_buy - current_over_buy
        end
        if s_count < count_text then
            count_text = s_count
        end
    end
    edit_item_count:SetText(count_text)
    return count_text
end
