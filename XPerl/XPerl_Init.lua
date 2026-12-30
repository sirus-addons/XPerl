-- X-Perl UnitFrames
-- Author: Zek <Boodhoof-EU>
-- License: GNU GPL v3, 29 June 2007 (see LICENSE.txt)

local init_done, gradient, conf, doneOptions
local errorCount = 0
XPerl_RequestConfig(function(new) conf = new end, "$Revision: 396 $")

local classOrder = {"WARRIOR", "DEATHKNIGHT", "ROGUE", "HUNTER", "DRUID", "SHAMAN", "PALADIN", "PRIEST", "MAGE", "WARLOCK", "MONK"}

-- SetTex
local highlightPositions = {	{0, 0.25, 0, 0.5},
				{0.25, 0.75, 0, 0.5},
				{0, 1, 0.5, 1},
				{0.75, 1, 0, 0.5}}
local function SetTex(self, num)
	local p = highlightPositions[num]
	if ((self.GetFrameType or self.GetObjectType)(self) == "Button") then
		if (conf.highlightSelection == 1) then
			self:SetHighlightTexture("Interface\\Addons\\XPerl\\images\\XPerl_Highlight", "ADD")
			local tex = self:GetHighlightTexture()
			tex:SetTexCoord(unpack(p))
			tex:SetVertexColor(0.86, 0.82, 0.41)
		else
			self:SetHighlightTexture("")
		end

	elseif ((self.GetFrameType or self.GetObjectType)(self) == "Frame") then
		if (self.tex) then
			self.tex:SetTexture("Interface\\Addons\\XPerl\\images\\XPerl_Highlight", "ADD")
			self.tex:SetTexCoord(unpack(p))
			self.tex:SetVertexColor(0.86, 0.82, 0.41)
			XPerl_Highlight:SetHighlight(self:GetParent())
		end
	end
end

-- RegisterHighlight
local HighlightFrames = {}
function XPerl_RegisterHighlight(frame, ratio)
	HighlightFrames[frame] = ratio
	if (init_done) then
		SetTex(frame, ratio)
	end
end

-- XPerl_SetHighlights
function XPerl_SetHighlights()
	for k,v in pairs(HighlightFrames) do
		SetTex(k, v)
	end
end

-- XPerl_MakeGradient(self)
function XPerl_DoGradient(self, force)
	if ((force or (conf and conf.colour.gradient.enable)) and not self.tfade) then
		if (gradient) then
			if (not self.gradient) then
				local w = self:GetWidth()
				if (w and w > 10) then
					self.gradient = self:CreateTexture(nil, "BORDER")
					self.gradient:SetTexture("Interface\\ChatFrame\\ChatFrameBackground")
					self.gradient:SetBlendMode("ADD")

					local bd = self:GetBackdrop()

					if (bd) then
						self.gradient:SetPoint("TOPLEFT", bd.insets.left, -bd.insets.top)
						self.gradient:SetPoint("BOTTOMRIGHT", -bd.insets.right, bd.insets.bottom)
					else
						self.gradient:SetAllPoints()
					end
				end
			end
			if (self.gradient) then
				self.gradient:Show()
				self.gradient:SetGradientAlpha(unpack(gradient))
			end
			return true
		end
	else
		if (self.gradient) then
			self.gradient:Hide()
		end
	end
end

-- SetupUnitFrame
local function SetupUnitFrame(self)
	self:SetBackdropBorderColor(conf.colour.border.r, conf.colour.border.g, conf.colour.border.b, conf.colour.border.a)
	self:SetBackdropColor(conf.colour.frame.r, conf.colour.frame.g, conf.colour.frame.b, conf.colour.frame.a)
	XPerl_DoGradient(self)
end

-- SetupUnitFrameList
local function SetupUnitFrameList(frame, subList)

	if (conf.colour.gradient.enable) then
		local o
		if (conf.colour.gradient.horizontal) then
			o = "HORIZONTAL"
		else
			o = "VERTICAL"
		end

		gradient = {o, conf.colour.gradient.e.r, conf.colour.gradient.e.g, conf.colour.gradient.e.b, conf.colour.gradient.e.a,
				conf.colour.gradient.s.r, conf.colour.gradient.s.g, conf.colour.gradient.s.b, conf.colour.gradient.s.a}
	end

	if (type(subList) == "table") then
		frame:SetAlpha(conf.transparency.frame)
		for k,v in pairs(subList) do
			SetupUnitFrame(v)
		end
	else
		SetupUnitFrame(frame)
	end
end

-- XPerl_RegisterUnitFrame(frame)
local UnitFrames = {}
function XPerl_RegisterPerlFrames(frame, subList)
	if (not subList) then
		subList = true
	end
	UnitFrames[frame] = subList

	if (init_done) then
		SetupUnitFrameList(frame, subList)
	end
end

-- XPerl_SetupAllPerlFrames
function XPerl_SetupAllPerlFrames(frame)
	for k,v in pairs(UnitFrames) do
		SetupUnitFrameList(k, v)
	end
end

-- XPerl_SetAllFrames
function XPerl_SetAllFrames()
	XPerl_SetupAllPerlFrames()
	XPerl_SetHighlights()
end

-- XPerl_pcall
function XPerl_pcall(...)
	local success, error = pcall(...)
	if (not success) then
		errorCount = errorCount + 1
		if (not doneOptions) then
			XPerl_Notice("Error:"..error)
		end
		geterrorhandler()(error)
	end
end

-- GetNamesWithoutBuff
local function GetNamesWithoutBuff(spellName, with, filter)
    local count = 0
    local names
    local withList = XPerl_GetReusableTable()

    for unitid, unitName, unitClass, group, zone, online, dead in XPerl_NextMember do
        local use

        if (not conf.buffHelper.visible) then
            use = true
        else
            if (conf.raid.sortByClass) then
                for _, entry in ipairs(conf.raid.class) do
                    if entry.name == unitClass then
                        use = entry.enable
                        break
                    end
                end
            else
                use = conf.raid.group and conf.raid.group[group]
            end
        end

        if (unitName and unitClass and use and online and not dead) then
            local hasBuff = false
            for num = 1, 40 do
                local name = UnitAura(unitid, num, filter)
                if not name then
                    break
                elseif name == spellName then
                    hasBuff = true
                    break
                end
            end

            if ((with and hasBuff) or (not with and not hasBuff)) then
                count = count + 1

                if (conf.buffHelper.sort == "group") then
                    if (not withList[group]) then
                        withList[group] = XPerl_GetReusableTable()
                    end
                    tinsert(withList[group], {class = unitClass, ["name"] = unitName})
                elseif (conf.buffHelper.sort == "class") then
                    if (not withList[unitClass]) then
                        withList[unitClass] = XPerl_GetReusableTable()
                    end
                    tinsert(withList[unitClass], unitName)
                else
                    local n = XPerl_GetReusableTable()
                    tinsert(withList, n)
                    n.class = unitClass
                    n.name = unitName
                end
            end
        end
    end

    if (conf.buffHelper.sort == "group") then
        for i = 1,8 do
            local list = withList[i]
            if (list) then
                sort(list, function(a,b) return a.name < b.name end)

                names = (names or "").."|r"..i..": "
                for i,item in ipairs(list) do
                    names = names..XPerlColourTable[item.class]..item.name.." "
                end
                names = names.."|r\r"
            end
            XPerl_FreeTable(list)
        end
    elseif (conf.buffHelper.sort == "class") then
        for j,class in ipairs(classOrder) do
            local list = withList[class]
            if (list) then
                sort(list)

                for i,name in ipairs(list) do
                    if (i == 1) then
                        names = (names or "")..XPerlColourTable[class]
                    end
                    names = (names or "")..name.." "
                end

                names = (names or "").."|r\r"
            end
            XPerl_FreeTable(list)
        end
    else
        sort(withList, function(a,b) return a.name < b.name end)
        for i,item in ipairs(withList) do
            names = (names or "")..XPerlColourTable[item.class]..item.name.." "
            XPerl_FreeTable(item)
        end

        names = (names or "").."\r"
    end

    XPerl_FreeTable(withList)

    return names, count
end


local function UnitFullName(unit)
    local name, realm = UnitName(unit)
    if (name) then
		if (realm and realm ~= "") then
	        return name .. "-" .. realm
		else
    		return name
		end
	end
end

local function XPerl_GetAuraInfo(unit, index, filter)
	if (not unit or not index) then
		return
	end

	if (UnitAura) then
		local name, rank, icon, count, dtype, dur, exp, caster, steal = UnitAura(unit, index, filter)
		if (name) then
			return name, rank, icon, count, dtype, dur, exp, caster, steal
		end
		name, rank, icon, count, dtype, dur, exp, caster, steal = UnitAura(unit, index, nil, nil, filter)
		if (name) then
			return name, rank, icon, count, dtype, dur, exp, caster, steal
		end
	end

	local func = (filter == "HARMFUL") and UnitDebuff or UnitBuff
	if (func) then
		return func(unit, index, filter)
	end
end

local function XPerl_ResolveCasterName(caster)
	if type(caster) ~= "string" or caster == "" then
		return
	end

	local unit = caster
	if strmatch(caster, "^0[xX]%x+$") then
		unit = UnitTokenFromGUID(caster)
		if not unit then
			return
		end
	end
	if UnitExists(unit) then
		return UnitFullName(unit), unit
	end
	if not strmatch(caster, "^%a+%-%d+%-") and not strmatch(caster, "^[0-9A-Fa-fxX]+$") then
		return caster
	end
end

local function XPerl_AddCasterLine(tooltip, caster)
	if (not conf.buffs.names) then
		return
	end

	local casterName, casterUnit = XPerl_ResolveCasterName(caster)
	if (not casterName) then
		return
	end

	local c
	if (casterUnit and UnitIsPlayer(casterUnit)) then
		local _, class = UnitClass(casterUnit)
		c = class and (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS)[class]
	elseif (casterUnit) then
		c = XPerl_ReactionColour(casterUnit)
	end

	if (c) then
		tooltip:AddLine("Источник: "..casterName, c.r, c.g, c.b)
	else
		tooltip:AddLine("Источник: "..casterName)
	end
end

function XPerl_AddBuffTooltipExtras(tooltip, partyid, buffID, filter)
	if (not tooltip or not partyid or not buffID) then
		return
	end

	local name, rank, buff, count, _, dur, max, caster, isStealable = XPerl_GetAuraInfo(partyid, buffID, filter)
	
	local dbg_with = XPERL_RAID_TOOLTIP_WITHBUFF
	local dbg_without = XPERL_RAID_TOOLTIP_WITHOUTBUFF
	if (GetNumSubgroupMembers() > 0 or XPerl_RaidCount() > 0) then
		if (conf.buffHelper.enable and partyid and (UnitInParty(partyid) or UnitInRaid(partyid))) then
			if (name) then
				local names, foundCount = GetNamesWithoutBuff(name, IsAltKeyDown(), filter)

				local withFmt = dbg_with
				local withoutFmt = dbg_without
				if (not withFmt or withFmt == "") then
					withFmt = "С баффом: (%s)"
				end
				if (not withoutFmt or withoutFmt == "") then
					withoutFmt = "Без бафа: (%s)"
				end

				local cntStr = tostring(foundCount or 0)

				local headerText
				if (IsAltKeyDown()) then
					headerText = format(withFmt, cntStr)
					tooltip:AddLine(headerText, 0.3, 1, 0.2)
				else
					headerText = format(withoutFmt, cntStr)
					tooltip:AddLine(headerText, 1, 0.3, 0.1)
				end

				if (names and names ~= "") then
					if (conf.buffHelper.sort) then
						tooltip:AddLine(names, 0.5, 0.5, 0.5)
					else
						tooltip:AddLine(names, 0.5, 0.5, 0.5, 1)
					end
				end
			end
		end
	end

	XPerl_AddCasterLine(tooltip, caster)

	tooltip:Show()
end

local function XPerl_ToolTip_AddBuffDuration(self, partyid, buffID, filter)
	XPerl_AddBuffTooltipExtras(self, partyid, buffID, filter)
end


-- Buff Tooltip Hook
local function XPerl_GameTooltipSetUnitAura(self, unitId, buffId, filter)
	XPerl_ToolTip_AddBuffDuration(self, unitId, buffId, filter)
end

local function XPerl_GameTooltipSetUnitBuff(self, unitId, buffId)
	XPerl_ToolTip_AddBuffDuration(self, unitId, buffId, "HELPFUL")
end

local function XPerl_GameTooltipSetUnitDebuff(self, unitId, buffId)
	XPerl_ToolTip_AddBuffDuration(self, unitId, buffId, "HARMFUL")
end

-- XPerl_Init()
function XPerl_Init()
	init_done = true
	if (GameTooltip.SetUnitAura) then
		hooksecurefunc(GameTooltip, "SetUnitAura", XPerl_GameTooltipSetUnitAura)
	end
	if (GameTooltip.SetUnitBuff) then
		hooksecurefunc(GameTooltip, "SetUnitBuff", XPerl_GameTooltipSetUnitBuff)
	end
	if (GameTooltip.SetUnitDebuff) then
		hooksecurefunc(GameTooltip, "SetUnitDebuff", XPerl_GameTooltipSetUnitDebuff)
	end

	XPerl_pcall(XPerl_OptionActions)

	if (EarthFeature_AddButton) then
		EarthFeature_AddButton ({name = XPerl_ProductName,
					icon = XPerl_ModMenuIcon,
					subtext = "by "..XPerl_Author,
					tooltip = XPerl_LongDescription,
					callback = XPerl_Toggle})
	end

	if (CT_RegisterMod) then
		CT_RegisterMod(XPerl_ProductName.." "..XPerl_VersionNumber, "By "..XPerl_Author, 4, XPerl_ModMenuIcon, XPerl_LongDescription, "switch", "", XPerl_Toggle)
	end

	if (myAddOnsFrame) then
		myAddOnsList.XPerl_Description = {
			name			= XPerl_Description,
			description		= XPerl_LongDescription,
			version			= XPerl_VersionNumber,
			category		= MYADDONS_CATEGORY_OTHERS,
			frame			= "XPerl_Globals",
			optionsframe		= "XPerl_Options"
		}
	end

	XPerl_RegisterSMBarTextures()

	--if (not strfind("Zek Zali Hek Zeks Zekked Zekstuff Pooksie Wazek", UnitName("player")) or GetRealmName() ~= "Bloodhoof") then
	--	XPerl_ShowMessage = function() end
	--end

	XPerl_pcall(XPerl_DebufHighlightInit)

	XPerl_Init = nil
end

-- XPerl_StatsFrame_Setup
function XPerl_StatsFrameSetup(self, others, offset)
	if (not self) then
		return
	end
	local StatsFrame = self.statsFrame
	if (not StatsFrame) then
		return
	end

        local healthBar = StatsFrame.healthBar
	if (not healthBar) then
		return
	end
        local healthBarText = healthBar.text
        local healthBarPercent = healthBar.percent
        local manaBar = StatsFrame.manaBar
        local manaBarPercent = manaBar and manaBar.percent
	local otherBars = {}
	local topBars = {}
	local secondaryBarsShown = 0
	local topBarsShown = 0
        local percentSize = 0
	if ((healthBarPercent and healthBarPercent:IsShown()) or (manaBarPercent and manaBarPercent:IsShown())) then
		percentSize = 35
	end

	offset = (offset or 0)

	self.xperlStatsOthers = others
	self.xperlStatsOffset = offset
	
	healthBar:SetWidth(0)

	if (manaBar and manaBar:IsShown()) then
		secondaryBarsShown = secondaryBarsShown + 1
		manaBar:SetWidth(0)
	end

	local needTicker = 0
	if (StatsFrame.energyTicker) then
		needTicker = 1
	end

	-- Separate absorb bars sit at the top of the stats block (inside, under nameFrame)
	if (StatsFrame.xperlAbsorbBar and StatsFrame.xperlAbsorbBar:IsShown()) then
		tinsert(topBars, StatsFrame.xperlAbsorbBar)
		topBarsShown = topBarsShown + 1
		StatsFrame.xperlAbsorbBar:SetWidth(0)
	end
	if (StatsFrame.xperlHealAbsorbBar and StatsFrame.xperlHealAbsorbBar:IsShown()) then
		tinsert(topBars, StatsFrame.xperlHealAbsorbBar)
		topBarsShown = topBarsShown + 1
		StatsFrame.xperlHealAbsorbBar:SetWidth(0)
	end

	if (others) then
		for i,bar in pairs(others) do
			if (bar) then
				tinsert(otherBars, bar)
				if (bar:IsShown()) then
					secondaryBarsShown = secondaryBarsShown + 1
					bar:SetWidth(0)
				end
			end
		end
	end

	local topReserve = topBarsShown * 10
	if (topBarsShown > 0) then
		topReserve = topReserve + 2
	end

	-- Height for separate absorb rows comes from XPerl_Absorb (natural + extra)
	local extra = topReserve
	if (StatsFrame.xperlNaturalH) then
		local want = StatsFrame.xperlNaturalH + extra
		if (not InCombatLockdown() and math.abs((StatsFrame:GetHeight() or 0) - want) > 0.5) then
			StatsFrame:SetHeight(want)
		end
		StatsFrame.xperlAbsorbLayoutExtra = extra
	end
	
	if (conf.bar.fat) then       
		if (healthBarText) then
			if (StatsFrame == XPerl_Player_PetstatsFrame) then
				healthBarText:SetFontObject(GameFontNormalSmall)
			else
				healthBarText:SetFontObject(GameFontNormal)
			end
		end

		local lastTop = nil
		for i,bar in pairs(topBars) do
			bar:ClearAllPoints()
			if (not lastTop) then
				bar:SetPoint("TOPLEFT", 5, -5)
				bar:SetPoint("BOTTOMRIGHT", StatsFrame, "TOPRIGHT", -(5 + percentSize), -15)
			else
				bar:SetPoint("TOPLEFT", lastTop, "BOTTOMLEFT", 0, 0)
				bar:SetPoint("BOTTOMRIGHT", lastTop, "BOTTOMRIGHT", 0, -10)
			end
			lastTop = bar
		end

        	healthBar:ClearAllPoints()
        	healthBar:SetPoint("TOPLEFT", 5, -5 - topReserve)
        	healthBar:SetPoint("BOTTOMRIGHT", -(5 + percentSize), 5 + needTicker + (secondaryBarsShown * 10))

		if (manaBar) then
        		manaBar:ClearAllPoints()
        		manaBar:SetPoint("BOTTOMLEFT", 5, -5 + needTicker + (secondaryBarsShown * 10))
        		manaBar:SetPoint("TOPRIGHT", healthBar, "BOTTOMRIGHT", 0, 0)
		end

		local lastBar = manaBar or healthBar
		local tickerSpace = needTicker * 1.5
		for i,bar in pairs(otherBars) do
			if (bar:IsShown()) then
        	        	bar:ClearAllPoints()

        	        	bar:SetPoint("TOPLEFT", lastBar, "BOTTOMLEFT", 0, -tickerSpace)
        	        	bar:SetPoint("BOTTOMRIGHT", lastBar, "BOTTOMRIGHT", 0, -10 - tickerSpace)

				lastBar = bar
				tickerSpace = 0
			end
        	end
	else
		if (healthBarText) then
			healthBarText:SetFontObject(GameFontNormalSmall)
		end

		local lastTop = nil
		for i,bar in pairs(topBars) do
			bar:ClearAllPoints()
			if (not lastTop) then
				bar:SetPoint("TOPLEFT", 8, -9 + offset)
				bar:SetPoint("BOTTOMRIGHT", StatsFrame, "TOPRIGHT", -(8 + percentSize), -19 + offset)
			else
				bar:SetPoint("TOPLEFT", lastTop, "BOTTOMLEFT", 0, -2)
				bar:SetPoint("BOTTOMRIGHT", lastTop, "BOTTOMRIGHT", 0, -12)
			end
			lastTop = bar
		end

        	healthBar:ClearAllPoints()
		if (lastTop) then
			healthBar:SetPoint("TOPLEFT", lastTop, "BOTTOMLEFT", 0, -2)
			healthBar:SetPoint("BOTTOMRIGHT", lastTop, "BOTTOMRIGHT", 0, -12)
		else
        		healthBar:SetPoint("TOPLEFT", 8, -9 + offset)
        		healthBar:SetPoint("BOTTOMRIGHT", StatsFrame, "TOPRIGHT", -(8 + percentSize), -19 + offset)
		end

		if (manaBar) then
        		manaBar:ClearAllPoints()
        		manaBar:SetPoint("TOPLEFT", healthBar, "BOTTOMLEFT", 0, -2)
        		manaBar:SetPoint("BOTTOMRIGHT", healthBar, "BOTTOMRIGHT", 0, -12)
		end

		local lastBar = manaBar or healthBar
		for i,bar in pairs(otherBars) do
			if (bar:IsShown()) then
        	        	bar:ClearAllPoints()

        	        	bar:SetPoint("TOPLEFT", lastBar, "BOTTOMLEFT", 0, -2)
        	        	bar:SetPoint("BOTTOMRIGHT", lastBar, "BOTTOMRIGHT", 0, -12)

				lastBar = bar
			end
        	end
	end
end

-- XPerl_RegisterUnitText(self)
local unitText = {}
function XPerl_RegisterUnitText(self)
	tinsert(unitText, self)
end

-- XPerl_SetTextTransparency()
function XPerl_SetTextTransparency()
	local t = conf.transparency.text
	for k,v in pairs(unitText) do
		if (v.GetTextColor) then
			local r, g, b = v:GetTextColor()
			v:SetTextColor(r, g, b, t)
		end
	end
end

-- Set1Bar
local function Set1Bar(bar, tex)
	if (bar.tex) then
		bar.tex:SetTexture(tex)
		bar.tex:SetHorizTile(false)
		bar.tex:SetVertTile(false)
	end
	if (bar.bg) then
		if (conf.bar.background) then
			bar.bg:SetTexture(tex)
		else
			bar.bg:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
		end
		bar.bg:SetHorizTile(false)
		bar.bg:SetVertTile(false)
	end
end

-- XPerl_RegisterBar
local XPerlBars = {}
function XPerl_RegisterBar(bar)
	tinsert(XPerlBars, bar)
	if (init_done) then
		local tex = XPerl_GetBarTexture()
		Set1Bar(bar, tex)
	end
end

-- XPerl_SetBarTextures
function XPerl_SetBarTextures()
	local tex = XPerl_GetBarTexture()
	for k,v in pairs(XPerlBars) do
		Set1Bar(v, tex)
	end
end

-- XPerl_RegisterOptionChanger
local optionFuncs = {}
function XPerl_RegisterOptionChanger(f, s)
	tinsert(optionFuncs, {func = f, slf = s})
end

-- XPerl_OptionActions()
function XPerl_OptionActions(which)

	if (InCombatLockdown()) then
		XPerl_OutOfCombatOptionSet = true
		return
	end

	if (conf.showTutorials) then
		if not IsAddOnLoaded("XPerl_Tutorial") and XPerl_TutorialAvailable() then
			LoadAddOn("XPerl_Tutorial")
		end
	elseif type(XPerl_Tutorial) == "table" then
		XPerl_Tutorial:ClearPending()
	end

	conf.transparency.frame	= min(max(tonumber(conf.transparency.frame or 1), 0), 1)
	conf.transparency.text	= min(max(tonumber(conf.transparency.text or 1), 0), 1)

	XPerl_pcall(XPerl_SetBarTextures)

	XPerl_pcall(XPerl_SetAllFrames)

	for k,v in pairs(optionFuncs) do
		XPerl_NoFadeBars(true)
		XPerl_pcall(v.func, v.slf, which)
	end
	XPerl_NoFadeBars()

	XPerl_pcall(XPerl_SetTextTransparency)
	doneOptions = true

	XPerl_UpdateBlizzardCooldowns()
end