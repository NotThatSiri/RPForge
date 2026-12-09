-- RP Forge: Settings > General.
local _, RPF = ...
local UI = RPF.UI

UI.RegisterSettingsPage({
    key = "general",
    title = "General",
    order = 10,
    build = function(page)
        local network = UI.Toggle(page, "Player messages",
            "Lets RP Forge talk to other RP Forge players: update notices and \"Who's around?\". Needs a /reload when turned back on.",
            function() return RPF.db.settings.network end,
            function(on)
                RPF.db.settings.network = on
                if not on and LeaveChannelByName and RPF.Comm.ChannelID() then
                    LeaveChannelByName(RPF.Comm.CHANNEL_NAME)
                end
            end)
        network:SetPoint("TOPLEFT", 0, -4)
        network:SetPoint("RIGHT", page, "RIGHT", 0, 0)

        local debug = UI.Toggle(page, "Debug messages",
            "Prints extra details and errors in chat. Useful when something isn't working.",
            function() return RPF.db.settings.debug end,
            function(on) RPF.db.settings.debug = on end)
        debug:SetPoint("TOPLEFT", network, "BOTTOMLEFT", 0, -16)
        debug:SetPoint("RIGHT", page, "RIGHT", 0, 0)

        local trpLabel = UI.Text(page, "TOTAL RP 3", 10, "muted")
        trpLabel:SetPoint("TOPLEFT", debug, "BOTTOMLEFT", 0, -26)
        page.trpState = UI.Text(page, "", 12, "text")
        page.trpState:SetPoint("TOPLEFT", trpLabel, "BOTTOMLEFT", 0, -6)
        page.trpState:SetPoint("RIGHT", page, "RIGHT", -150, 0)
        page.trpState:SetJustifyH("LEFT")
        local again = UI.Button(page, "Choose again", 130, 26)
        again:SetPoint("LEFT", page.trpState, "RIGHT", 14, 0)
        again:SetScript("OnClick", function() if RPF.TRP3Link then RPF.TRP3Link.Ask() end end)
        page.trpAgain = again

        local windowLabel = UI.Text(page, "WINDOW", 10, "muted")
        windowLabel:SetPoint("TOPLEFT", page.trpState, "BOTTOMLEFT", 0, -26)
        local reset = UI.Button(page, "Move to the middle", 170, 26)
        reset:SetPoint("TOPLEFT", windowLabel, "BOTTOMLEFT", 0, -8)
        reset:SetScript("OnClick", function() UI.ResetWindowPosition() end)
        local resetHint = UI.Text(page, "Puts this window back in the middle of the screen (/rpf reset).", 11, "muted")
        resetHint:SetPoint("LEFT", reset, "RIGHT", 14, 0)

        local inventory = UI.Toggle(page, "Inventory in one window",
            "Your gear and bag together in one window. Off: Inventory opens them as two windows you can move apart.",
            function() return not (RPF.Gear and RPF.Gear.InventorySplit()) end,
            function(on) if RPF.Gear then RPF.Gear.SetInventorySplit(not on) end end)
        inventory:SetPoint("TOPLEFT", reset, "BOTTOMLEFT", 0, -14)
        inventory:SetPoint("RIGHT", page, "RIGHT", 0, 0)
        page.inventory = inventory

        local newLabel = UI.Text(page, "WHAT'S NEW", 10, "muted")
        newLabel:SetPoint("TOPLEFT", inventory, "BOTTOMLEFT", 0, -22)
        page.whatsNew = UI.Button(page, "What's new", 170, 26)
        page.whatsNew:SetPoint("TOPLEFT", newLabel, "BOTTOMLEFT", 0, -8)
        page.whatsNew:SetScript("OnClick", function() if RPF.WhatsNew then RPF.WhatsNew.Show() end end)
        local newHint = UI.Text(page, "What's been added lately, with a button to try each thing (/rpf new).", 11, "muted")
        newHint:SetPoint("LEFT", page.whatsNew, "RIGHT", 14, 0)
        function page.UpdateWhatsNew()
            local count = RPF.WhatsNew and RPF.WhatsNew.UnreadCount() or 0
            page.whatsNew.label:SetText(count > 0 and ("What's new (" .. count .. ")") or "What's new")
        end
        if RPF.WhatsNew then RPF.WhatsNew.OnUnreadChanged = page.UpdateWhatsNew end
    end,
    onShow = function(page)
        local link = RPF.TRP3Link
        page.trpState:SetText(link and link.Describe() or "")
        page.trpAgain:SetEnabled(link ~= nil and link.TRP3Running())
        if page.UpdateWhatsNew then page.UpdateWhatsNew() end
        if page.inventory then page.inventory:Refresh() end
    end,
})
