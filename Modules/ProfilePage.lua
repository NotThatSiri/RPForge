-- RP Forge: the Profile page. Your name and a profile switcher at the top; the details in three tabs.
local _, RPF = ...
local UI = RPF.UI
local Profiles = RPF.Profiles

-- Popups ---------------------------------------------------------------------------------

local function PopupEditBox(popup)
    return popup.editBox or popup.EditBox or (popup.GetEditBox and popup:GetEditBox())
end

StaticPopupDialogs.RPFORGE_PROFILE_NAME = {
    text = "%s",
    button1 = OKAY or "OK",
    button2 = CANCEL or "Cancel",
    hasEditBox = true,
    maxLetters = 40,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    OnShow = function(self, data)
        local box = PopupEditBox(self)
        box:SetText(data and data.initial or "")
        box:HighlightText()
        box:SetFocus()
    end,
    OnAccept = function(self, data)
        data.callback(PopupEditBox(self):GetText())
    end,
    EditBoxOnEnterPressed = function(self, data)
        data.callback(self:GetText())
        self:GetParent():Hide()
    end,
    EditBoxOnEscapePressed = function(self)
        self:GetParent():Hide()
    end,
}

StaticPopupDialogs.RPFORGE_PROFILE_DELETE = {
    text = "Delete the profile \"%s\"? This can't be undone. Characters using it will have no profile.",
    button1 = DELETE or "Delete",
    button2 = CANCEL or "Cancel",
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    showAlert = true,
    OnAccept = function(_, data) data.callback() end,
}

local function AskName(prompt, initial, callback)
    StaticPopup_Show("RPFORGE_PROFILE_NAME", prompt, nil, { initial = initial, callback = callback })
end

-- The page -------------------------------------------------------------------------------

local page -- the built page frame, so PROFILE_CHANGED can update it
local pendingTab -- the tab to show when the editor opens (from Home's "Currently")

local IDENTITY_LEFT = {
    { "firstName", "FIRST NAME  (empty = your character's name)" }, { "lastName", "LAST NAME" },
    { "title", "TITLE  (before the name, e.g. Lady)" }, { "fullTitle", "FULL TITLE  (under your name, e.g. Captain of the Guard)" },
    { "nickname", "NICKNAME" }, { "pronouns", "PRONOUNS" },
}
local IDENTITY_RIGHT = {
    { "race", "RACE" }, { "class", "CLASS" }, { "age", "AGE" }, { "height", "HEIGHT" },
    { "eyes", "EYES" }, { "birthplace", "BIRTHPLACE" }, { "home", "HOME" }, { "house", "HOUSE" },
}

local function RefreshHeader()
    local profile = Profiles.GetActive()
    local name = Profiles.FullName(profile)
    page.fullName:SetText(name)
    local fullTitle = Profiles.GetField("fullTitle", profile)
    page.fullTitle:SetText((fullTitle and fullTitle ~= "") and ("< " .. fullTitle .. " >") or "")
    page.switcher.label:SetText("Profile: " .. (profile and profile.name or "none"))
    if page.ShowNone then page.ShowNone(profile == nil) end
end

-- Put the active profile's values into every box. Only when the profile changes, never while typing.
local function FillFields()
    local profile = Profiles.GetActive()
    page.loadedProfile = profile and profile.id
    for key, control in pairs(page.controls) do
        control:SetValue(Profiles.GetField(key, profile))
    end
    page.statusRow:SetValue(Profiles.GetField("status", profile) or "ooc")
    if page.FillPersona then page.FillPersona() end
    if page.FillVoice then page.FillVoice() end
    if page.FillLanguages then page.FillLanguages() end
end

-- Your profile is in Total RP 3 (no RP Forge profile on this character): only RP Forge's own Voice and
-- Languages tabs, kept for this character.
local VOICE_TABS = { voice = true, languages = true }
local function VoiceOnly()
    local Link = RPF.TRP3Link
    return Profiles.GetActive() == nil and Link ~= nil and Link.UsingTRP3 ~= nil and Link.UsingTRP3()
end

local function ShowTab(key)
    -- No profile on this character: no tab shows (the note with New profile does), but the tab is kept for later.
    local hasProfile = Profiles.GetActive() ~= nil
    local voiceOnly = VoiceOnly()
    if voiceOnly and not VOICE_TABS[key] then key = "voice" end
    for name, frame in pairs(page.tabs) do frame:SetShown((hasProfile or (voiceOnly and VOICE_TABS[name])) and name == key) end
    for _, b in ipairs(page.tabButtons) do
        b.style = (b.tabKey == key) and "primary" or nil
        b:Refresh()
    end
    page.currentTab = key
end

local function Setter(key)
    return function(text)
        Profiles.SetField(key, text)
    end
end

-- Make a new, empty profile and use it on this character. It's named after the character at first.
local function NewProfile()
    AskName("Name the new profile:", UnitName("player") or "", function(name)
        Profiles.SetActive(Profiles.Create(name).id)
    end)
end

-- The menu behind the "Profile: ..." button: switch profiles (or use none), or make, copy, rename and
-- delete them.
local function ShowProfileMenu(owner)
    local active = Profiles.GetActive()
    local items = {}
    for _, profile in ipairs(Profiles.List()) do
        local id = profile.id
        items[#items + 1] = { profile.name, function() Profiles.SetActive(id) end, checked = active ~= nil and id == active.id }
    end
    items[#items + 1] = { "No profile", function() Profiles.SetActive(nil) end, checked = active == nil }
    items[#items + 1] = "-"
    items[#items + 1] = { "New profile...", NewProfile }
    items[#items + 1] = { "Copy this profile...", function()
        AskName("Name the copy:", active.name .. " copy", function(name)
            Profiles.SetActive(Profiles.Create(name, active.id).id)
        end)
    end, disabled = active == nil }
    items[#items + 1] = { "Rename this profile...", function()
        AskName("Rename the profile:", active.name, function(name) Profiles.Rename(active.id, name) end)
    end, disabled = active == nil }
    items[#items + 1] = { "Delete this profile...", function()
        StaticPopup_Show("RPFORGE_PROFILE_DELETE", active.name, nil, { callback = function() Profiles.Delete(active.id) end })
    end, disabled = active == nil }
    UI.ShowMenu(owner, items)
end

UI.ShowProfileMenu = ShowProfileMenu

local function BuildIdentity(frame, width)
    local colWidth = math.floor((width - 24) / 2)
    for column, fields in ipairs({ IDENTITY_LEFT, IDENTITY_RIGHT }) do
        for i, spec in ipairs(fields) do
            local field = UI.Field(frame, spec[2], colWidth, Profiles.FIELDS[spec[1]], Setter(spec[1]))
            field:SetPoint("TOPLEFT", (column - 1) * (colWidth + 24), -(i - 1) * 50)
            page.controls[spec[1]] = field
        end
    end
end

local function BuildStatus(frame)
    local label = UI.Text(frame, "STATUS", 10, "muted")
    label:SetPoint("TOPLEFT", 0, 0)
    page.statusRow = UI.Segmented(frame, Profiles.STATUS, 150, function(value)
        Profiles.SetField("status", value)
    end)
    page.statusRow:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -6)

    local currently = UI.TextArea(frame, "CURRENTLY  (what your character is doing right now)", 72, Profiles.FIELDS.currently, Setter("currently"))
    currently:SetPoint("TOPLEFT", 0, -62)
    currently:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
    page.controls.currently = currently

    local ooc = UI.TextArea(frame, "OOC NOTE  (anything other players should know, out of character)", 72, Profiles.FIELDS.oocNote, Setter("oocNote"))
    ooc:SetPoint("TOPLEFT", currently, "BOTTOMLEFT", 0, -16)
    ooc:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
    page.controls.oocNote = ooc

    local motto = UI.Field(frame, "MOTTO", 300, Profiles.FIELDS.motto, Setter("motto"))
    motto:SetPoint("TOPLEFT", ooc, "BOTTOMLEFT", 0, -16)
    motto:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
    page.controls.motto = motto
end

local function BuildAbout(frame)
    local appearance = UI.TextArea(frame, "APPEARANCE  (what others see when they look at your character)", 180, Profiles.FIELDS.appearance, Setter("appearance"))
    appearance:SetPoint("TOPLEFT", 0, 0)
    appearance:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
    page.controls.appearance = appearance

    local history = UI.TextArea(frame, "HISTORY  (your character's story so far)", 180, Profiles.FIELDS.history, Setter("history"))
    history:SetPoint("TOPLEFT", appearance, "BOTTOMLEFT", 0, -16)
    history:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
    page.controls.history = history
end

-- Persona and Traits tabs ----------------------------------------------------------------

local TRAIT_PAIRS = {
    { "Brave", "Cautious" }, { "Kind", "Cruel" }, { "Honest", "Deceitful" }, { "Calm", "Hot-headed" },
    { "Humble", "Proud" }, { "Generous", "Greedy" }, { "Loyal", "Fickle" }, { "Serious", "Playful" },
    { "Lawful", "Chaotic" }, { "Forgiving", "Vindictive" }, { "Optimistic", "Pessimistic" },
    { "Reserved", "Outgoing" }, { "Pious", "Irreverent" }, { "Trusting", "Suspicious" },
}

local function HexToRGB(hex)
    if type(hex) ~= "string" or #hex ~= 6 then return nil end
    return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end

local function PickColor(hex, onChange)
    local r, g, b = HexToRGB(hex)
    r, g, b = r or 1, g or 0.86, b or 0.56
    local function Apply()
        local nr, ng, nb = ColorPickerFrame:GetColorRGB()
        onChange(string.format("%02x%02x%02x", nr * 255, ng * 255, nb * 255))
    end
    local function Cancel() onChange(hex) end
    if ColorPickerFrame.SetupColorPickerAndShow then
        ColorPickerFrame:SetupColorPickerAndShow({ r = r, g = g, b = b, hasOpacity = false, swatchFunc = Apply, cancelFunc = Cancel })
    else
        ColorPickerFrame.func, ColorPickerFrame.cancelFunc, ColorPickerFrame.hasOpacity = Apply, Cancel, false
        ColorPickerFrame.previousValues = { r, g, b }
        ColorPickerFrame:SetColorRGB(r, g, b)
        ShowUIPanel(ColorPickerFrame)
    end
end

local function SetImpression(slot, key, value)
    local persona = Profiles.GetPersona()
    local impression = persona.impressions[slot] or {}
    impression[key] = value
    if (impression.title or "") == "" and (impression.text or "") == "" and impression.icon == nil then
        impression = nil
    end
    persona.impressions[slot] = impression
    Profiles.PersonaChanged()
end

local function FillPersona()
    local persona = Profiles.GetPersona()
    page.iconButton:SetIcon(persona.icon)
    local r, g, b = HexToRGB(persona.nameColor)
    page.colorSwatch.fill:SetVertexColor(r or 1, g or 0.86, b or 0.56, 1)
    page.colorState:SetText(persona.nameColor and ("#" .. persona.nameColor) or "Default")
    if page.tuneName then
        page.tuneName:SetText(persona.music and UI.MusicName(persona.music) or "None chosen")
        page.tunePlay:SetEnabled(persona.music ~= nil)
        page.tunePlay.label:SetText(UI.IsTunePlaying(persona.music) and "Stop" or "Play")
    end
    for slot, row in ipairs(page.impressionRows) do
        local impression = persona.impressions[slot] or {}
        row.icon:SetIcon(impression.icon)
        row.title:SetText(impression.title or "")
        row.text:SetText(impression.text or "")
        row.title:SetCursorPosition(0)
        row.text:SetCursorPosition(0)
    end
end

local function RenderTraits()
    local traits = Profiles.GetPersona().traits
    for i, row in ipairs(page.traitRows) do
        local trait = traits[i]
        row:SetShown(trait ~= nil)
        if trait then
            if not row.left:HasFocus() then row.left:SetText(trait.left or "") end
            if not row.right:HasFocus() then row.right:SetText(trait.right or "") end
            row.dots:SetValue(trait.value or Profiles.TRAIT_MAX / 2)
        end
    end
    page.noTraits:SetShown(#traits == 0)
    page.addTrait:SetEnabled(#traits < Profiles.MAX_TRAITS)
    page.addPair:SetEnabled(#traits < Profiles.MAX_TRAITS)
end

local function AddTrait(left, right)
    local traits = Profiles.GetPersona().traits
    if #traits >= Profiles.MAX_TRAITS then return end
    traits[#traits + 1] = { left = left or "", right = right or "", value = Profiles.TRAIT_MAX / 2 }
    Profiles.PersonaChanged()
    RenderTraits()
end

local function BuildPersona(frame, width)
    page.FillPersona = function() FillPersona(); RenderTraits() end
    local look = UI.Text(frame, "LOOK", 10, "muted")
    look:SetPoint("TOPLEFT", 0, 0)

    page.iconButton = UI.IconButton(frame, 44, function(self)
        UI.PickIcon(Profiles.GetPersona().icon, function(icon)
            Profiles.GetPersona().icon = icon
            Profiles.PersonaChanged()
            self:SetIcon(icon)
        end)
    end)
    page.iconButton:SetPoint("TOPLEFT", look, "BOTTOMLEFT", 0, -8)
    local iconLabel = UI.Text(frame, "Profile icon", 12, "text")
    iconLabel:SetPoint("TOPLEFT", page.iconButton, "TOPRIGHT", 12, -6)
    local iconHint = UI.Text(frame, "Click to choose. Shown with your name in roleplay addons.", 10, "muted")
    iconHint:SetPoint("TOPLEFT", iconLabel, "BOTTOMLEFT", 0, -4)

    page.colorSwatch = CreateFrame("Button", nil, frame, UI.BACKDROP_TEMPLATE)
    page.colorSwatch:SetSize(44, 44)
    page.colorSwatch:SetPoint("TOPLEFT", look, "BOTTOMLEFT", math.floor(width / 2), -8)
    UI.Backdrop(page.colorSwatch, "panelAlt", "border")
    page.colorSwatch.fill = page.colorSwatch:CreateTexture(nil, "ARTWORK")
    page.colorSwatch.fill:SetTexture(UI.WHITE)
    page.colorSwatch.fill:SetPoint("TOPLEFT", 4, -4)
    page.colorSwatch.fill:SetPoint("BOTTOMRIGHT", -4, 4)
    page.colorSwatch:SetScript("OnClick", function()
        PickColor(Profiles.GetPersona().nameColor, function(hex)
            Profiles.GetPersona().nameColor = hex
            Profiles.PersonaChanged()
            FillPersona()
        end)
    end)
    local colorLabel = UI.Text(frame, "Name colour", 12, "text")
    colorLabel:SetPoint("TOPLEFT", page.colorSwatch, "TOPRIGHT", 12, -6)
    page.colorState = UI.Text(frame, "", 10, "muted")
    page.colorState:SetPoint("TOPLEFT", colorLabel, "BOTTOMLEFT", 0, -4)
    local reset = UI.Button(frame, "Default", 80, 22)
    reset:SetPoint("LEFT", colorLabel, "RIGHT", 14, -8)
    reset:SetScript("OnClick", function()
        Profiles.GetPersona().nameColor = nil
        Profiles.PersonaChanged()
        FillPersona()
    end)

    -- Class colour presets: your own class first, then every class this client knows.
    local classes = {}
    local _, ownClass = UnitClass("player")
    if RAID_CLASS_COLORS then
        for token in pairs(RAID_CLASS_COLORS) do
            if token ~= ownClass then classes[#classes + 1] = token end
        end
        table.sort(classes)
        if ownClass and RAID_CLASS_COLORS[ownClass] then table.insert(classes, 1, ownClass) end
    end
    local presetX = 0
    for _, token in ipairs(classes) do
        local c = RAID_CLASS_COLORS[token]
        local hex = string.format("%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255)
        local swatch = CreateFrame("Button", nil, frame, UI.BACKDROP_TEMPLATE)
        swatch:SetSize(16, 16)
        swatch:SetPoint("TOPLEFT", page.colorState, "BOTTOMLEFT", presetX, -6)
        UI.Backdrop(swatch, "panelAlt", "border")
        local fill = swatch:CreateTexture(nil, "ARTWORK")
        fill:SetTexture(UI.WHITE)
        fill:SetPoint("TOPLEFT", 2, -2)
        fill:SetPoint("BOTTOMRIGHT", -2, 2)
        fill:SetVertexColor(c.r, c.g, c.b, 1)
        local className = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token]) or token
        swatch:SetScript("OnEnter", function(self)
            UI.Backdrop(self, "panelAlt", "accent")
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(className .. (token == ownClass and "  (your class)" or ""), c.r, c.g, c.b)
            GameTooltip:Show()
        end)
        swatch:SetScript("OnLeave", function(self)
            UI.Backdrop(self, "panelAlt", "border")
            GameTooltip:Hide()
        end)
        swatch:SetScript("OnClick", function()
            Profiles.GetPersona().nameColor = hex
            Profiles.PersonaChanged()
            FillPersona()
        end)
        presetX = presetX + (token == ownClass and 26 or 20) -- a little gap after your own class
    end

    local impressionsLabel = UI.Text(frame, "FIRST IMPRESSIONS  (what people notice at first sight, up to 5)", 10, "muted")
    impressionsLabel:SetPoint("TOPLEFT", 0, -92)
    local titleHead = UI.Text(frame, "TITLE", 9, "muted")
    titleHead:SetPoint("TOPLEFT", 48, -110)
    local textHead = UI.Text(frame, "WHAT THEY NOTICE", 9, "muted")
    textHead:SetPoint("TOPLEFT", 264, -110)

    page.impressionRows = {}
    for slot = 1, Profiles.MAX_IMPRESSIONS do
        local y = -124 - (slot - 1) * 44
        local row = {}
        row.icon = UI.IconButton(frame, 36, function(self)
            UI.PickIcon(self.value, function(icon)
                self:SetIcon(icon)
                SetImpression(slot, "icon", icon)
            end)
        end)
        row.icon:SetPoint("TOPLEFT", 0, y)
        row.title = UI.EditBox(frame, 208, 30)
        row.title:SetMaxLetters(60)
        row.title:SetPoint("TOPLEFT", 48, y - 3)
        row.title:SetScript("OnTextChanged", function(self, userInput)
            if userInput then SetImpression(slot, "title", self:GetText()) end
        end)
        row.text = UI.EditBox(frame, 200, 30)
        row.text:SetMaxLetters(300)
        row.text:SetPoint("TOPLEFT", 264, y - 3)
        row.text:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
        row.text:SetScript("OnTextChanged", function(self, userInput)
            if userInput then SetImpression(slot, "text", self:GetText()) end
        end)
        page.impressionRows[slot] = row
    end
    local hint = UI.Text(frame, "For example: a scar across the cheek, the smell of pipe smoke, a holy symbol worn openly.", 10, "muted")
    hint:SetPoint("TOPLEFT", 0, -124 - Profiles.MAX_IMPRESSIONS * 44 - 2)

    local tuneLabel = UI.Text(frame, "THEME TUNE  (other players can play it from your profile)", 10, "muted")
    tuneLabel:SetPoint("TOPLEFT", 0, -124 - Profiles.MAX_IMPRESSIONS * 44 - 30)
    page.tuneName = UI.Text(frame, "", 12, "text")
    page.tuneName:SetPoint("TOPLEFT", tuneLabel, "BOTTOMLEFT", 0, -12)
    page.tuneName:SetWidth(320)
    page.tuneName:SetWordWrap(false)
    local choose = UI.Button(frame, "Choose...", 100, 26)
    choose:SetPoint("LEFT", page.tuneName, "RIGHT", 10, 0)
    choose:SetScript("OnClick", function()
        UI.PickMusic(Profiles.GetPersona().music, function(file)
            Profiles.GetPersona().music = file
            Profiles.PersonaChanged()
            FillPersona()
        end)
    end)
    page.tunePlay = UI.Button(frame, "Play", 70, 26)
    page.tunePlay:SetPoint("LEFT", choose, "RIGHT", 6, 0)
    page.tunePlay:SetScript("OnClick", function()
        local file = Profiles.GetPersona().music
        if UI.IsTunePlaying(file) then UI.StopTune() else UI.PlayTune(file) end
        FillPersona()
    end)
    local clear = UI.Button(frame, "Clear", 70, 26)
    clear:SetPoint("LEFT", page.tunePlay, "RIGHT", 6, 0)
    clear:SetScript("OnClick", function()
        if UI.IsTunePlaying(Profiles.GetPersona().music) then UI.StopTune() end
        Profiles.GetPersona().music = nil
        Profiles.PersonaChanged()
        FillPersona()
    end)
end

local function BuildTraits(frame, width)
    local label = UI.Text(frame, "TRAITS  (up to 10)  Click the dots towards the side that fits your character; click again to go back to balanced.", 10, "muted")
    label:SetPoint("TOPLEFT", 0, 0)

    page.traitRows = {}
    local nameWidth = 150
    for i = 1, Profiles.MAX_TRAITS do
        local row = CreateFrame("Frame", nil, frame)
        row:SetPoint("TOPLEFT", 0, -22 - (i - 1) * 36)
        row:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
        row:SetHeight(30)
        row.left = UI.EditBox(row, nameWidth, 26)
        row.left:SetMaxLetters(30)
        row.left:SetPoint("LEFT", 0, 0)
        row.left:SetScript("OnTextChanged", function(self, userInput)
            local trait = Profiles.GetPersona().traits[i]
            if userInput and trait then trait.left = self:GetText(); Profiles.PersonaChanged() end
        end)
        row.remove = UI.Button(row, "x", 26, 26)
        row.remove:SetPoint("RIGHT", 0, 0)
        UI.Tooltip(row.remove, "Remove this trait")
        row.remove:SetScript("OnClick", function()
            table.remove(Profiles.GetPersona().traits, i)
            Profiles.PersonaChanged()
            RenderTraits()
        end)
        row.right = UI.EditBox(row, nameWidth, 26)
        row.right:SetMaxLetters(30)
        row.right:SetPoint("RIGHT", row.remove, "LEFT", -8, 0)
        row.right:SetJustifyH("RIGHT")
        row.right:SetScript("OnTextChanged", function(self, userInput)
            local trait = Profiles.GetPersona().traits[i]
            if userInput and trait then trait.right = self:GetText(); Profiles.PersonaChanged() end
        end)
        row.dots = UI.TraitDots(row, function(value)
            local trait = Profiles.GetPersona().traits[i]
            if trait then trait.value = value; Profiles.PersonaChanged() end
        end)
        -- In the middle between the two names.
        row.dots:SetPoint("CENTER", row, "CENTER", -17, 0)
        page.traitRows[i] = row
    end

    page.noTraits = UI.Text(frame, "No traits yet. Add your own pair, or pick a common one.", 11, "muted")
    page.noTraits:SetPoint("TOPLEFT", 0, -30)

    page.addTrait = UI.Button(frame, "+ Add trait", 130, 26, "primary")
    page.addTrait:SetPoint("BOTTOMLEFT", 0, 0)
    page.addTrait:SetScript("OnClick", function() AddTrait("", "") end)
    page.addPair = UI.Button(frame, "Add a common pair", 160, 26)
    page.addPair:SetPoint("LEFT", page.addTrait, "RIGHT", 8, 0)
    page.addPair:SetScript("OnClick", function(self)
        local items = {}
        for _, pair in ipairs(TRAIT_PAIRS) do
            local left, right = pair[1], pair[2]
            items[#items + 1] = { left .. "  /  " .. right, function() AddTrait(left, right) end }
        end
        UI.ShowMenu(self, items)
    end)
end

-- Voice tab: accent ---------------------------------------------------------------------------

local Accents = RPF.Accents
local EMOTE_SAMPLE = 'waves. "Hello there, friend! Are you going to the tavern?" *winks* ((afk soon))'

local function FillVoice()
    if not page.accentButton then return end
    local accent, strength = Accents.Chosen()
    page.accentButton.label:SetText(accent and accent.name or "No accent")
    page.ownAccent.label:SetText((accent and accent.custom) and "Edit this accent" or "Make your own...")
    page.strength:SetValue(accent and strength or 0)
    for _, b in ipairs(page.strength.buttons) do b:SetEnabled(accent ~= nil) end
    page.allRaces:Refresh()
    -- "Talking to" only matters for accents that call people lad or lass.
    page.talkingTo:SetShown(accent ~= nil and accent.ladLass ~= nil)
    page.talkingTo:SetValue(page.tryWho or "target")
    local who = page.tryWho ~= "target" and page.tryWho or nil
    -- A different accent, strength or "talking to" starts the try-it box again from the sample.
    local voice = accent and (accent.key .. strength .. (page.tryWho or "")) or "none"
    if page.tryVoice ~= voice then
        page.tryVoice = voice
        page.trySay:SetText(accent and Accents.Apply(Accents.SAMPLE, "SAY", accent, strength, who) or Accents.SAMPLE)
        page.trySay:SetCursorPosition(0)
    end
    local sample = page.trySay:GetText() or ""
    local say = accent and Accents.Apply(sample, "SAY", accent, strength, who) or sample
    local emote = accent and Accents.Apply(EMOTE_SAMPLE, "EMOTE", accent, strength, who) or EMOTE_SAMPLE
    page.saidText:SetText(UI.ColorCode("muted") .. "Say:|r  " .. say)
    page.emoteText:SetText(UI.ColorCode("muted") .. "Emote:|r  " .. UnitName("player") .. " " .. emote)
    page.voiceIC:SetText(accent and not Accents.IsIC()
        and ("You are not In Character, so your accent is off. Set your status " .. (VoiceOnly() and "in Total RP 3." or "on the Status tab.")) or "")
end

local function BuildVoice(frame, width)
    page.FillVoice = FillVoice
    local label = UI.Text(frame, "ACCENT", 10, "muted")
    label:SetPoint("TOPLEFT", 0, 0)
    page.accentButton = UI.Button(frame, "No accent", 200, 26)
    page.accentButton:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -8)
    page.accentButton:SetScript("OnClick", function(self) Accents.ShowMenu(self) end)
    -- Make your own accent, or edit the one chosen when it is yours.
    page.ownAccent = UI.Button(frame, "Make your own...", 140, 26)
    page.ownAccent:SetPoint("LEFT", page.accentButton, "RIGHT", 8, 0)
    page.ownAccent:SetScript("OnClick", function(self)
        local accent = Accents.Chosen()
        if accent and accent.custom then UI.OpenAccentEditor(accent.key) else Accents.ShowMakeMenu(self) end
    end)

    local strengthLabel = UI.Text(frame, "STRENGTH", 10, "muted")
    strengthLabel:SetPoint("TOPLEFT", 380, 0)
    page.strength = UI.Segmented(frame, Accents.STRENGTHS, 90, function(value) Accents.SetStrength(value) end)
    page.strength:SetPoint("TOPLEFT", strengthLabel, "BOTTOMLEFT", 0, -8)

    page.allRaces = UI.Toggle(frame, "Show accents for other races",
        "Your own race's accents are always there. This adds the other races of your faction.",
        function() return Accents.ShowAllRaces() end,
        function(on) Accents.SetShowAllRaces(on) end)
    page.allRaces:SetPoint("TOPLEFT", page.accentButton, "BOTTOMLEFT", 0, -14)
    page.allRaces:SetWidth(width)

    local hint = UI.Text(frame, "While you are In Character, your accent changes what you post from the RP chat window: "
        .. "everything you say or yell, and the words in \"quotes\" when you emote. *Actions* and ((OOC)) stay as "
        .. "you wrote them. Light changes a few words, Strong changes many.", 11, "muted")
    hint:SetPoint("TOPLEFT", page.allRaces, "BOTTOMLEFT", 0, -10)
    hint:SetWidth(width)
    hint:SetJustifyH("LEFT")

    local tryLabel = UI.Text(frame, "TRY IT", 10, "muted")
    tryLabel:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -22)
    page.trySay = UI.EditBox(frame, width, 26)
    page.trySay:SetPoint("TOPLEFT", tryLabel, "BOTTOMLEFT", 0, -8)
    page.trySay:SetMaxLetters(255)
    page.trySay:SetText(Accents.SAMPLE)
    page.trySay:SetCursorPosition(0)
    -- Who you're talking to in Try it: your real target, or a man or woman ("friend" becomes lad or lass).
    page.tryWho = "lad"
    page.talkingTo = UI.Segmented(frame, { { "target", "Your target" }, { "lad", "A man" }, { "lass", "A woman" } }, 96,
        function(value)
            page.tryWho = value
            FillVoice()
        end)
    page.talkingTo:SetPoint("BOTTOMRIGHT", page.trySay, "TOPRIGHT", 0, 4)
    page.talkingTo.label = UI.Text(page.talkingTo, "TALKING TO", 10, "muted", "RIGHT")
    page.talkingTo.label:SetPoint("RIGHT", page.talkingTo, "LEFT", -10, 0)
    page.trySay:HookScript("OnTextChanged", function(self, userInput)
        -- The accent shows as you type, like in the RP chat window.
        if userInput then
            local who = page.tryWho ~= "target" and page.tryWho or nil
            local accent, strength = Accents.Chosen()
            local changed, cursor = accent and Accents.ApplyTyping(self:GetText() or "", self:GetCursorPosition(), "SAY",
                accent, strength, who)
            if changed then
                self:SetText(changed)
                self:SetCursorPosition(cursor)
                return
            end
        end
        FillVoice()
    end)
    page.saidText = UI.Text(frame, "", 12, "text")
    page.saidText:SetPoint("TOPLEFT", page.trySay, "BOTTOMLEFT", 2, -14)
    page.saidText:SetWidth(width - 4)
    page.saidText:SetJustifyH("LEFT")
    page.emoteText = UI.Text(frame, "", 12, "text")
    page.emoteText:SetPoint("TOPLEFT", page.saidText, "BOTTOMLEFT", 0, -10)
    page.emoteText:SetWidth(width - 4)
    page.emoteText:SetJustifyH("LEFT")
    page.voiceIC = UI.Text(frame, "", 11, "accent")
    page.voiceIC:SetPoint("TOPLEFT", page.emoteText, "BOTTOMLEFT", 0, -16)
    page.voiceIC:SetWidth(width - 4)
    page.voiceIC:SetJustifyH("LEFT")
    FillVoice()
end

-- Languages tab ------------------------------------------------------------------------------------------

local LANGUAGE_ROWS = 40

local function FillLanguages()
    local L = RPF.Languages
    if not page.languageRows or not L then return end
    local known = L.Known(true)
    local mother, speaking = L.Mother(), L.Speaking()
    for i, row in ipairs(page.languageRows) do
        local l = known[i]
        row:SetShown(l ~= nil)
        if l then
            row.id = l.id
            row.name:SetText((l.off and UI.ColorCode("muted") or "") .. l.name .. (l.off and "  (unlearned)|r" or "")
                .. (l.id == speaking and ("  " .. UI.ColorCode("accent") .. "speaking|r") or ""))
            row.slider.quiet = true
            row.slider:SetValue(l.fluency)
            row.slider.quiet = false
            row.value:SetText(l.fluency .. "%  " .. UI.ColorCode("muted") .. L.Rank(l.fluency) .. "|r")
            local r, g, b = HexToRGB(L.Hex(l.id))
            row.swatch.fill:SetVertexColor(r or 1, g or 1, b or 1, 1)
            row.mother:SetShown(l.id ~= mother)
            row.motherText:SetShown(l.id == mother)
            row.slider:SetEnabled(l.id ~= mother)
            row.learn:SetShown(l.id ~= mother)
            row.learn.label:SetText(l.off and "Learn" or "Unlearn")
        end
    end
    local last = page.languageRows[math.min(#known, LANGUAGE_ROWS)] or page.languagesAdd
    page.languagesMore:ClearAllPoints()
    page.languagesMore:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -6)
    page.languagesMore:SetText(#known > LANGUAGE_ROWS and ("And " .. (#known - LANGUAGE_ROWS) .. " more: /rpf lang lists them all.") or "")
    page.languagesIC:SetText((L.Enabled() and not L.Active()) and ("You are not In Character, so you speak plainly. Set your status "
        .. (VoiceOnly() and "in Total RP 3." or "on the Status tab.")) or (not L.Enabled() and "Languages are off (turn them on in the language menu above the RP chat box)." or ""))
    -- The scrolling area is as tall as what's in it (measured once the game has laid it out).
    local content = page.languagesContent
    if content and C_Timer then
        C_Timer.After(0, function()
            local top, bottom = content:GetTop(), page.languagesIC:GetBottom()
            if top and bottom then content:SetHeight(math.max(1, top - bottom + 12)) end
        end)
    end
end

local function AddLanguageMenu(owner, showOthers)
    local L = RPF.Languages
    local peoples, others = L.NotKnown()
    local items = {}
    for _, l in ipairs(showOthers and others or peoples) do
        local id = l.id
        items[#items + 1] = { l.name, function() L.SetFluency(id, 100) end }
    end
    if #items == 0 then items[#items + 1] = { "You know them all", nil, disabled = true } end
    items[#items + 1] = "-"
    if showOthers then
        items[#items + 1] = { "Languages of the peoples...", function() C_Timer.After(0, function() AddLanguageMenu(owner, false) end) end }
    else
        items[#items + 1] = { "Creatures and other tongues...", function() C_Timer.After(0, function() AddLanguageMenu(owner, true) end) end }
    end
    UI.ShowMenu(owner, items)
end

local function BuildLanguages(tab, width)
    page.FillLanguages = FillLanguages
    local L = RPF.Languages
    -- Everything scrolls, so a long list of languages stays inside the window.
    local scroll = CreateFrame("ScrollFrame", nil, tab, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, 0)
    scroll:SetPoint("BOTTOMRIGHT", -22, 0)
    UI.SkinScrollBar(scroll)
    width = width - 26
    local frame = CreateFrame("Frame", nil, scroll)
    frame:SetSize(width, 600)
    scroll:SetScrollChild(frame)
    page.languagesContent = frame
    local label = UI.Text(frame, "YOUR LANGUAGES", 10, "muted")
    label:SetPoint("TOPLEFT", 0, 0)
    local add = UI.Button(frame, "+ Add a language", 150, 26, "primary")
    add:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -8)
    add:SetScript("OnClick", function(self) AddLanguageMenu(self, false) end)
    page.languagesAdd = add
    local reset = UI.Button(frame, "Back to my race's", 150, 26)
    reset:SetPoint("LEFT", add, "RIGHT", 8, 0)
    reset:SetScript("OnClick", function() L.Reset() end)
    reset:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Back to my race's languages")
        GameTooltip:AddLine("The languages of the race on your Identity tab (or your game race when that's empty), "
            .. "instead of the ones you have now.", 0.9, 0.9, 0.9, true)
        GameTooltip:Show()
    end)
    reset:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local teach = UI.Button(frame, "Teach my target...", 150, 26)
    teach:SetPoint("LEFT", reset, "RIGHT", 8, 0)
    teach:SetScript("OnClick", function(self)
        local list = RPF.Lessons and RPF.Lessons.Teachable() or {}
        if #list == 0 then
            RPF.Print("you need to be Fluent (" .. RPF.Lessons.TEACH_FROM .. "%) in a language to teach it.")
            return
        end
        local items = {}
        for _, l in ipairs(list) do
            local id = l.id
            items[#items + 1] = { "Teach " .. l.name, function() RPF.Lessons.TeachTarget(id) end }
        end
        UI.ShowMenu(self, items)
    end)
    teach:SetScript("OnEnter", function(self)
        self:Refresh()
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Teach a language")
        GameTooltip:AddLine("Offer your target a 30-minute lesson in a language you're Fluent in (75%+). You can "
            .. "also right-click a player.", 0.9, 0.9, 0.9, true)
        GameTooltip:Show()
    end)
    teach:SetScript("OnLeave", function(self) self:Refresh() GameTooltip:Hide() end)

    page.languageRows = {}
    local previous = add
    for i = 1, LANGUAGE_ROWS do
        local row = CreateFrame("Frame", nil, frame)
        row:SetSize(width, 26)
        row:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, i == 1 and -14 or -4)
        -- The colour of its [Language] tag in chat: click to change, right-click for the default.
        row.swatch = CreateFrame("Button", nil, row, UI.BACKDROP_TEMPLATE)
        row.swatch:SetSize(18, 18)
        row.swatch:SetPoint("LEFT", 0, 0)
        UI.Backdrop(row.swatch, "panelAlt", "border")
        row.swatch.fill = row.swatch:CreateTexture(nil, "ARTWORK")
        row.swatch.fill:SetTexture(UI.WHITE)
        row.swatch.fill:SetPoint("TOPLEFT", 2, -2)
        row.swatch.fill:SetPoint("BOTTOMRIGHT", -2, 2)
        row.swatch:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row.swatch:SetScript("OnClick", function(_, button)
            if not row.id then return end
            local id = row.id
            if button == "RightButton" then L.SetHex(id, nil) return end
            PickColor(L.Hex(id), function(hex) L.SetHex(id, hex) end)
        end)
        row.swatch:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine("Tag colour")
            GameTooltip:AddLine("The colour of [" .. L.Name(row.id) .. "] in your chat. Click to change it, right-click "
                .. "for the default. Only you see your colours.", 0.9, 0.9, 0.9, true)
            GameTooltip:Show()
        end)
        row.swatch:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row.name = UI.Text(row, "", 12, "text")
        row.name:SetPoint("LEFT", row.swatch, "RIGHT", 8, 0)
        row.name:SetWidth(176)
        row.name:SetJustifyH("LEFT")
        row.slider = UI.Slider(row, 0, 100, function(value)
            if row.slider.quiet or not row.id then return end
            local f = math.floor(value + 0.5)
            row.value:SetText(f .. "%  " .. UI.ColorCode("muted") .. L.Rank(f) .. "|r")
        end)
        row.slider:SetWidth(160)
        row.slider:SetPoint("LEFT", 210, 0)
        -- Saved when you let go (each change would redraw the list under your mouse).
        row.slider:HookScript("OnMouseUp", function(self)
            if row.id then L.SetFluency(row.id, self:GetValue()) end
        end)
        row.value = UI.Text(row, "", 12, "muted")
        row.value:SetPoint("LEFT", row.slider, "RIGHT", 10, 0)
        row.value:SetWidth(130)
        row.value:SetJustifyH("LEFT")
        -- What the level means, on the fluency.
        local tip = CreateFrame("Frame", nil, row)
        tip:SetAllPoints(row.value)
        tip:SetScript("OnEnter", function(self)
            if not row.id then return end
            local name, meaning = L.Rank(L.Fluency(row.id))
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(L.Name(row.id) .. ": " .. name)
            GameTooltip:AddLine(meaning, 0.9, 0.9, 0.9, true)
            GameTooltip:AddLine("Fluency grows as you hear it spoken, a little each day, and faster in lessons.", 0.7, 0.7, 0.7, true)
            GameTooltip:Show()
        end)
        tip:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row.mother = UI.Button(row, "Mother tongue", 120, 22)
        row.mother:SetPoint("LEFT", row.value, "RIGHT", 6, 0)
        row.mother:SetScript("OnClick", function() if row.id then L.SetMother(row.id) end end)
        row.motherText = UI.Text(row, "Mother tongue", 11, "accent")
        row.motherText:SetPoint("LEFT", row.value, "RIGHT", 12, 0)
        -- Unlearn: kept with its fluency, but not offered above the RP chat box until you learn it again.
        row.learn = UI.Button(row, "Unlearn", 80, 22)
        row.learn:SetPoint("LEFT", row.mother, "RIGHT", 6, 0)
        row.learn:SetScript("OnClick", function() if row.id then L.SetLearned(row.id, L.IsOff(row.id)) end end)
        page.languageRows[i] = row
        previous = row
    end
    page.languagesMore = UI.Text(frame, "", 11, "muted")
    page.languagesMore:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -6)
    -- Where you speak it: one tick for each chat (the RP chat box and the game's chat box alike).
    local whereLabel = UI.Text(frame, "SPEAK YOUR LANGUAGE IN", 10, "muted")
    whereLabel:SetPoint("TOPLEFT", page.languagesMore, "BOTTOMLEFT", 0, -14)
    local lastToggle
    for i, spec in ipairs(L.CHANNELS) do
        local mode, name = spec[1], spec[2]
        local toggle = UI.Toggle(frame, name, nil,
            function() return L.SpeaksIn(mode) end,
            function(on) L.SetSpeaksIn(mode, on) end)
        toggle:SetWidth(104)
        if i == 1 then
            toggle:SetPoint("TOPLEFT", whereLabel, "BOTTOMLEFT", 0, -6)
        else
            toggle:SetPoint("LEFT", lastToggle, "RIGHT", 4, 0)
        end
        lastToggle = toggle
    end
    page.languagesWhere = whereLabel
    local hearing = UI.Toggle(frame, "Learn by hearing (a little each day)", nil,
        function() return L.LearnsByHearing() end,
        function(on) L.SetLearnsByHearing(on) end)
    hearing:SetPoint("TOPLEFT", whereLabel, "BOTTOMLEFT", 0, -36)
    hearing:SetWidth(300)
    local colours = UI.Toggle(frame, "Colour [Language] tags in chat", nil,
        function() return RPF.db.settings.languageColours ~= false end,
        function(on)
            RPF.db.settings.languageColours = on and true or false
            RPF.Send("LANGUAGES_CHANGED")
        end)
    colours:SetPoint("LEFT", hearing, "RIGHT", 20, 0)
    colours:SetWidth(300)

    -- Full immersion: what others say in a language you don't fully know is scrambled, in the chats ticked.
    local immersion = UI.Toggle(frame, "Full immersion: scramble what you don't understand (Common too)", nil,
        function() return L.ImmersionOn() end,
        function(on) L.SetImmersion(on) end)
    immersion:SetPoint("TOPLEFT", hearing, "BOTTOMLEFT", 0, -16)
    immersion:SetWidth(width)
    local scrambleLabel = UI.Text(frame, "SCRAMBLE IN", 10, "muted")
    scrambleLabel:SetPoint("TOPLEFT", immersion, "BOTTOMLEFT", 0, -10)
    local lastScramble
    for i, spec in ipairs(L.IMMERSION_CHANNELS) do
        local mode, name = spec[1], spec[2]
        local toggle = UI.Toggle(frame, name, nil,
            function() return L.ImmersesIn(mode) end,
            function(on) L.SetImmersesIn(mode, on) end)
        toggle:SetWidth(104)
        if i == 1 then
            toggle:SetPoint("TOPLEFT", scrambleLabel, "BOTTOMLEFT", 0, -6)
        else
            toggle:SetPoint("LEFT", lastScramble, "RIGHT", 4, 0)
        end
        lastScramble = toggle
    end
    local hint = UI.Text(frame, "In Character, you speak the language picked above the RP chat box. Fluency is how much of "
        .. "it you understand and speak. Unlearn takes a language out of that list; fluency 0 removes it.", 11, "muted")
    hint:SetPoint("TOPLEFT", scrambleLabel, "BOTTOMLEFT", 0, -36)
    hint:SetWidth(width)
    hint:SetJustifyH("LEFT")
    page.languagesIC = UI.Text(frame, "", 11, "accent")
    page.languagesIC:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -10)
    page.languagesIC:SetWidth(width)
    page.languagesIC:SetJustifyH("LEFT")
    tab:SetScript("OnShow", FillLanguages)
    RPF.Listen("LANGUAGES_CHANGED", function() if tab:IsVisible() then FillLanguages() end end)
    FillLanguages()
end

local MARGIN = 28

UI.RegisterPage({
    key = "profile",
    title = "Profile",
    hidden = true, -- opened with "Edit profile" on Home

    build = function(frame)
        page = frame
        page.controls = {}

        -- Header: your name as others see it, and the profile switcher.
        page.switcher = UI.Button(frame, "", 210, 26)
        page.switcher:SetPoint("TOPRIGHT", -MARGIN, -24)
        page.switcher.label:ClearAllPoints()
        page.switcher.label:SetPoint("LEFT", 10, 0)
        page.switcher.label:SetPoint("RIGHT", -24, 0)
        page.switcher.label:SetJustifyH("LEFT")
        page.switcher.label:SetWordWrap(false)
        local arrow = UI.Chevron(page.switcher, 9, "muted")
        arrow:SetPoint("RIGHT", -10, 0)
        page.switcher:SetScript("OnClick", function(self) ShowProfileMenu(self) end)
        UI.Tooltip(page.switcher, "Your profiles", "Switch to another profile, or make, copy, rename or delete one.")

        local done = UI.Button(frame, "Done", 90, 26, "primary")
        done:SetPoint("RIGHT", page.switcher, "LEFT", -8, 0)
        done:SetScript("OnClick", function() UI.ShowPage("myprofile") end)
        UI.Tooltip(done, "Done", "Back to your profile. Your changes are already saved.")
        page.done = done

        page.fullName = UI.Text(frame, "", 20, "accent")
        page.fullName:SetPoint("TOPLEFT", MARGIN, -24)
        page.fullName:SetPoint("RIGHT", done, "LEFT", -16, 0)
        page.fullName:SetWordWrap(false)
        page.fullTitle = UI.Text(frame, "", 12, "muted")
        page.fullTitle:SetPoint("TOPLEFT", page.fullName, "BOTTOMLEFT", 0, -5)
        page.fullTitle:SetPoint("RIGHT", done, "LEFT", -16, 0)
        page.fullTitle:SetWordWrap(false)

        page.tabButtons, page.tabs = {}, {}
        local tabX = MARGIN
        for _, spec in ipairs({ { "identity", "Identity" }, { "status", "Status" }, { "about", "About" }, { "persona", "Persona" }, { "traits", "Traits" }, { "voice", "Voice" }, { "languages", "Languages" } }) do
            local b = UI.Button(frame, spec[2], 100, 26)
            b.tabKey = spec[1]
            b:SetPoint("TOPLEFT", tabX, -80)
            b:SetScript("OnClick", function() ShowTab(spec[1]) end)
            page.tabButtons[#page.tabButtons + 1] = b
            tabX = tabX + 106

            local tab = CreateFrame("Frame", nil, frame)
            tab:SetPoint("TOPLEFT", MARGIN, -126)
            tab:SetPoint("BOTTOMRIGHT", -MARGIN, 20)
            page.tabs[spec[1]] = tab
        end
        UI.Divider(frame, -114, MARGIN)
        local width = (frame:GetWidth() > 0 and frame:GetWidth() or 788) - MARGIN * 2
        BuildIdentity(page.tabs.identity, width)
        BuildStatus(page.tabs.status)
        BuildAbout(page.tabs.about)
        BuildPersona(page.tabs.persona, width)
        BuildTraits(page.tabs.traits, width)
        BuildVoice(page.tabs.voice, width)
        BuildLanguages(page.tabs.languages, width)
        ShowTab("identity")

        -- No profile on this character: a short note with buttons instead of the tabs.
        local none = CreateFrame("Frame", nil, frame)
        none:SetPoint("TOPLEFT", MARGIN, -80)
        none:SetPoint("BOTTOMRIGHT", -MARGIN, 20)
        none:Hide()
        local noneTitle = UI.Text(none, "This character has no profile yet", 16, "accent")
        noneTitle:SetPoint("TOPLEFT", 0, -10)
        local noneText = UI.Text(none, "Others see only your character's name. Make a new profile for this character, "
            .. "or use one you already have.", 12, "text")
        noneText:SetPoint("TOPLEFT", noneTitle, "BOTTOMLEFT", 0, -8)
        noneText:SetPoint("RIGHT", none, "RIGHT", 0, 0)
        noneText:SetJustifyH("LEFT")
        local create = UI.Button(none, "New profile", 150, 28, "primary")
        create:SetPoint("TOPLEFT", noneText, "BOTTOMLEFT", 0, -16)
        create:SetScript("OnClick", NewProfile)
        local choose = UI.Button(none, "Use a profile...", 150, 28)
        choose:SetPoint("LEFT", create, "RIGHT", 10, 0)
        choose:SetScript("OnClick", function(self) ShowProfileMenu(self) end)
        choose:SetEnabled(#Profiles.List() > 0)
        function page.ShowNone(isNone)
            local voiceOnly = isNone and VoiceOnly()
            none:SetShown(isNone and not voiceOnly)
            choose:SetEnabled(#Profiles.List() > 0)
            local x = MARGIN
            for i, b in ipairs(page.tabButtons) do
                local shown = not isNone or (voiceOnly and VOICE_TABS[b.tabKey])
                b:SetShown(shown)
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", voiceOnly and x or (MARGIN + (i - 1) * 106), -80)
                if shown then x = x + 106 end
            end
            if voiceOnly then
                page.fullTitle:SetText("Profile in Total RP 3: accent and languages are kept here")
                ShowTab(page.currentTab or "voice")
            elseif isNone then
                for _, tab in pairs(page.tabs) do tab:Hide() end
            else
                ShowTab(page.currentTab or "identity")
            end
        end
    end,
    onShow = function()
        RefreshHeader()
        FillFields()
        if pendingTab then
            ShowTab(pendingTab)
            pendingTab = nil
        end
    end,
})

-- Open the profile editor, optionally on a tab ("identity", "status" or "about").
function UI.OpenProfile(tab)
    pendingTab = tab
    if UI.IsWindowShown() and UI.CurrentPage() == "profile" and page then
        -- Already open: onShow won't run again, so switch the tab here.
        if tab then ShowTab(tab) end
        pendingTab = nil
        return
    end
    UI.OpenWindow("profile")
end

RPF.AddCommand("profile", "Edit your roleplay profile", function() UI.OpenProfile() end)

-- Keep the page up to date: the header always; the boxes only when another profile is chosen,
-- so typing is never interrupted.
-- One of your accents was edited: the Voice tab's name and Try it follow.
RPF.Listen("ACCENT_CHANGED", function()
    if page and page:IsVisible() and page.FillVoice then
        page.tryVoice = nil
        page.FillVoice()
    end
end)

RPF.Listen("PROFILE_CHANGED", function()
    if not page or not page:IsVisible() then return end
    RefreshHeader()
    if page.loadedProfile ~= RPF.char.activeProfile then FillFields() end
    if page.FillVoice then page.FillVoice() end
    if page.FillLanguages then page.FillLanguages() end
end)
-- (A new theme rebuilds the window; build() then replaces `page` with the new frame.)
