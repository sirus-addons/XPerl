-- X-Perl UnitFrames
-- Author: Zek <Boodhoof-EU>
-- License: GNU GPL v3, 29 June 2007 (see LICENSE.txt)

local conf, pconf
XPerl_RequestConfig(function(new) conf = new pconf = new.player end, "$Revision: 409 $")

local ev = CreateFrame("Frame")
local buffAlpha = 1
local buffFadingOut
local buffsUpdateFlag
local cooldownConfigSaved
local secureHeader
local iconsByIndex = {}

local function RequestUpdate()
	buffsUpdateFlag = true
end

local function ShowEnchantTooltip(icon)
	if conf.tooltip.enableBuffs and XPerl_TooltipModiferPressed(true) and (not conf.tooltip.hideInCombat or not InCombatLockdown()) then
		GameTooltip:SetOwner(icon, "ANCHOR_BOTTOMRIGHT")
		GameTooltip:SetInventoryItem("player", icon:GetID())
	end
end

local function OnSecureEnter(button)
	local icon = button.art
	if icon and icon:IsVisible() then
		if button:GetAttribute("target-slot") then
			ShowEnchantTooltip(icon)
		else
			XPerl_Player_SetBuffTooltip(icon)
		end
	end
end

local function OnSecureClick(button, mouseButton)
	if mouseButton == "LeftButton" and button.art and not button:GetAttribute("target-slot") then
		XPerl_HiddenDebuffs_HandleClick(button.art, mouseButton)
	end
end

local function AddSecureButton(header, key)
	local button = CreateFrame("Button", nil, header, "SecureActionButtonTemplate")
	button:Hide()
	button:SetSize(32, 32)
	button:RegisterForClicks("LeftButtonUp", "RightButtonDown", "RightButtonUp")
	button:SetAttribute("unit", "player")
	button:SetAttribute("type2", "cancelaura")
	button:SetScript("OnEnter", OnSecureEnter)
	button:SetScript("OnLeave", XPerl_PlayerTipHide)
	button:SetScript("PostClick", OnSecureClick)
	button.cover = CreateFrame("Frame", nil, button)
	button.cover:SetAllPoints()
	button.cover:EnableMouse(true)
	button:HookScript("OnShow", RequestUpdate)
	button:HookScript("OnHide", function(self)
		self.art = nil
		self.cover:Show()
		RequestUpdate()
	end)
	header:SetAttribute(key, button)
end

local function SetupSecureHeader(self)
	if not secureHeader then
		local header = CreateFrame("Frame", "XPerl_PlayerSecureBuffs", self, "SecureAuraHeaderTemplate")
		secureHeader = header
		header:SetSize(32, 32)
		header:SetAttribute("minWidth", 32)
		header:SetAttribute("minHeight", 32)
		header:SetAttribute("unit", "player")
		header:SetAttribute("filter", "HELPFUL")
		header:SetAttribute("template", "SecureFrameTemplate,Frame")
		header:SetAttribute("separateOwn", 1)
		header:SetAttribute("includeWeapons", 1)
		for i = 1, 40 do
			AddSecureButton(header, "child"..i)
		end
		AddSecureButton(header, "tempEnchant1")
		AddSecureButton(header, "tempEnchant2")
		header:HookScript("OnShow", RequestUpdate)
		header:HookScript("OnHide", RequestUpdate)
	end

	local header = secureHeader
	local size = pconf.buffs.size
	local scale = size / 32
	local columns = pconf.buffs.wrap and math.max(1, math.floor(self.buffSpacing.rowWidth / (size + 1))) or 42
	local rows = pconf.buffs.wrap and (pconf.buffs.rows or 99) or 1
	header.limit = columns * rows
	header.columns = columns
	header:SetScale(scale)
	header:SetAttribute("point", self.TOPLEFT)
	header:SetAttribute("xOffset", self.SPACING * 33)
	header:SetAttribute("wrapAfter", columns)
	header:SetAttribute("wrapYOffset", self.VSPACING * 33)
	header:SetAttribute("maxWraps", rows)
	local frame = self.buffFrame
	local left, top = self:GetLeft(), self:GetTop()
	local x = pconf.flip and frame:GetRight() or frame:GetLeft()
	local y = pconf.buffs.above and frame:GetBottom() or frame:GetTop()
	if not (left and top and x and y) then
		header:Hide()
		return
	end
	header:ClearAllPoints()
	header:SetPoint(self.TOPLEFT, self, "TOPLEFT", (x - left) / scale, (y - top) / scale)
	RegisterStateDriver(header, "visibility", "[vehicleui] hide; show")
end

local function BindSecureIcon(button, icon)
	button.art = icon
	if not icon then
		button.cover:Show()
		return
	end
	icon:EnableMouse(false)
	icon:ClearAllPoints()
	icon:SetAllPoints(button)
	icon:Show()
	button.cover:Hide()
	if GameTooltip:IsOwned(icon) then
		OnSecureEnter(button)
	end
end

local function UpdateSecureIcons(self)
	local header = secureHeader
	local frame = self.buffFrame
	if not header or not header:IsVisible() then
		if frame.secureLayout then
			frame.secureLayout = nil
			for _, list in ipairs({frame.buff, frame.tempEnchant}) do
				for _, icon in ipairs(list) do
					icon:EnableMouse(true)
				end
			end
		end
		return
	end
	frame.secureLayout = true
	wipe(iconsByIndex)
	for i, icon in ipairs(frame.buff) do
		if i <= self.perlBuffs and icon.buffSpellId then
			iconsByIndex[icon:GetID()] = icon
		else
			icon:Hide()
		end
	end

	local weapons = 0
	for hand = 1, 2 do
		local button = header:GetAttribute("tempEnchant"..hand)
		local icon = frame.tempEnchant[hand]
		if button:IsShown() and self.partyid == "player" and icon:IsShown() and icon:GetID() == button:GetAttribute("target-slot") then
			weapons = weapons + 1
			BindSecureIcon(button, icon)
		else
			icon:Hide()
			BindSecureIcon(button)
		end
	end

	local last = weapons
	for i = 1, 40 do
		local button = header:GetAttribute("child"..i)
		local index = button:GetAttribute("index")
		local icon
		if button:IsShown() and index and i + weapons <= header.limit and self.partyid == "player" then
			icon = iconsByIndex[index]
			if icon and icon.buffSpellId == select(11, UnitAura("player", index, button:GetAttribute("filter"))) then
				iconsByIndex[index] = nil
				last = i + weapons
			else
				icon = nil
			end
		end
		BindSecureIcon(button, icon)
	end
	for _, icon in pairs(iconsByIndex) do
		icon:Hide()
	end
	local first = frame.debuff[1]
	first:ClearAllPoints()
	local rows = math.max(1, math.ceil(last / header.columns))
	first:SetPoint(self.TOPLEFT, header, self.TOPLEFT, 0, self.VSPACING * rows * 33 * header:GetScale() / first:GetScale())
end

-- Temporarily apply player buff cooldown option over global buffs.cooldown for UpdateBuffs.
function XPerl_Player_Buffs_PushCooldownConfig()
	if (not conf or not conf.buffs or not pconf or not pconf.buffs) then
		return
	end
	if (not cooldownConfigSaved) then
		cooldownConfigSaved = {}
	end
	cooldownConfigSaved.cooldown = conf.buffs.cooldown
	conf.buffs.cooldown = pconf.buffs.cooldown
end

function XPerl_Player_Buffs_PopCooldownConfig()
	if (not cooldownConfigSaved or not conf or not conf.buffs) then
		return
	end
	conf.buffs.cooldown = cooldownConfigSaved.cooldown
end

-- FlashExpiringBuffs
local function FlashExpiringBuffs(self, elapsed)
	local now = GetTime()

	if (buffFadingOut) then
		buffAlpha = buffAlpha - elapsed
		if (buffAlpha <= 0.3) then
			buffAlpha = 0.3
			buffFadingOut = nil
		end
	else
		buffAlpha = buffAlpha + elapsed
		if (buffAlpha >= 1) then
			buffAlpha = 1
			buffFadingOut = true
		end
	end

	for i,buff in pairs(self.buffFrame.tempEnchant) do
		if (buff.expireTime and buff.expireTime <= now + 30) then
			buff:SetAlpha(buffAlpha)
		else
			buff:SetAlpha(1)
		end
	end
	for i,buff in pairs(self.buffFrame.buff) do
		if (buff.expireTime and buff.expireTime <= now + 30) then
			buff:SetAlpha(buffAlpha)
		else
			buff:SetAlpha(1)
		end
	end
	for i,buff in pairs(self.buffFrame.debuff) do
		if (buff.expireTime and buff.expireTime <= now + 30) then
			buff:SetAlpha(buffAlpha)
		else
			buff:SetAlpha(1)
		end
	end
end

-- UpdateBuffsTimeLeft
local function UpdateBuffsTimeLeft(self)
	self.firstExpire = nil
	if (pconf.buffs.enable and pconf.buffs.flash) then
		local time = GetTime()
		local hasMainHandEnchant, mainHandExpiration, mainHandCharges, hasOffHandEnchant, offHandExpiration, offHandCharges = GetWeaponEnchantInfo();

		local function CheckOneBuff(button, timeRemaining)
			if (timeRemaining > 0) then
				button.expireTime = time + timeRemaining
				if (not self.firstExpire or button.expireTime < self.firstExpire) then
					self.firstExpire = button.expireTime
					return true
				end
			else
				button.expireTime = nil
			end
		end

		if (mainHandExpiration) then
			CheckOneBuff(self.buffFrame.tempEnchant[1], mainHandExpiration / 1000)
		end
		if (offHandExpiration) then
			CheckOneBuff(self.buffFrame.tempEnchant[2], offHandExpiration / 1000)
		end

		for i = 1,40 do
			local button = self.buffFrame.buff[i]
			if (button) then
				local name, _, _, _, _, duration, endTime = UnitBuff(self.partyid, button:GetID())
				if button:IsShown() and name and duration and duration > 0 then
					CheckOneBuff(button, endTime - time)
				else
					button.expireTime = nil
				end
			end

			button = self.buffFrame.debuff[i]
			if (button) then
				local name, _, _, _, _, duration, endTime = UnitDebuff(self.partyid, button:GetID())
				if button:IsShown() and name and duration and duration > 0 then
					CheckOneBuff(button, endTime - time)
				else
					button.expireTime = nil
				end
			end
		end
	end
end

-- XPerl_PlayerBuffs_OnUpdate
function XPerl_PlayerBuffs_OnUpdate(self, elapsed)
	if (buffsUpdateFlag) then
		buffsUpdateFlag = nil

		-- The PLAYER_AURAS_CHANGED event is not given if an own buff is refreshed, hence we don't get expire times updated
		-- So we intercept UNIT_AURA for this, but will still have to catch PLAYER_AURAS_CHANGED because there's some
		-- latency between a buff expiring (according to UNIT_BUFF), and the aura fading (according to PLAYER_AURAS_CHANGED).
		if (pconf.buffs.enable) then
			XPerl_Player_Buffs_PushCooldownConfig()
			XPerl_Unit_UpdateBuffs(XPerl_Player, pconf.buffs.count, pconf.buffs.count, 0, 0)
			XPerl_Player_Buffs_Position(XPerl_Player)
			XPerl_Player_Buffs_PopCooldownConfig()

			UpdateBuffsTimeLeft(XPerl_Player)
		end
	end

	if (XPerl_Player.firstExpire) then
		local now = GetTime()
		if (XPerl_Player.firstExpire <= now + 30) then
			FlashExpiringBuffs(XPerl_Player, elapsed)
		end
	end
end

-- XPerl_Player_Buffs_Position
function XPerl_Player_Buffs_Position(self)
	if (self.buffFrame) then
		self.buffFrame:ClearAllPoints()
		if (pconf.buffs.above) then
			self.buffFrame:SetPoint("BOTTOMLEFT", self, "TOPLEFT", 3, 0)
		else
			if (self.runes and self.runes:IsShown() and not pconf.hideRunes) then
				self.buffFrame:SetPoint("TOPLEFT", self.runes, "BOTTOMLEFT", 3, 0)
			elseif (self.shards) then
				self.buffFrame:SetPoint("TOPLEFT", self.shards, "BOTTOMLEFT", 3, 0)
			elseif (self.holyp and self.holyp:IsShown()) then
				self.buffFrame:SetPoint("TOPLEFT", self.holyp, "BOTTOMLEFT", 3, -15)
			elseif (pconf.buffs.wrap and ((pconf.xpBar or pconf.repBar) and not pconf.extendPortrait)) then
				self.buffFrame:SetPoint("TOPLEFT", self.statsFrame, "BOTTOMLEFT", 3, 0)
			elseif (self.eclipse and self.eclipse:IsShown()) then
				self.buffFrame:SetPoint("TOPLEFT", self.eclipse, "BOTTOMLEFT", 3, 3)
			else
				self.buffFrame:SetPoint("TOPLEFT", self.portraitFrame, "BOTTOMLEFT", 3, 0)
			end
		end

		--if (not self.conf.buffs.wrap and self.buffFrame.buff and self.buffFrame.buff[1] and self.buffFrame.debuff and self.buffFrame.debuff[1]) then
		--	self.buffFrame.buff[1]:ClearAllPoints()
		--	self.buffFrame.debuff[1]:ClearAllPoints()
		--	if (pconf.buffs.above) then
		--		self.buffFrame.buff[1]:SetPoint("BOTTOMLEFT", 0, 0)
		--		self.buffFrame.debuff[1]:SetPoint("BOTTOMLEFT", self.buffFrame.buff[1], "TOPLEFT", 0, 2)
		--	else
		--		self.buffFrame.buff[1]:SetPoint("TOPLEFT", 0, 0)
		--		self.buffFrame.debuff[1]:SetPoint("TOPLEFT", self.buffFrame.buff[1], "BOTTOMLEFT", 0, -2)
		--	end
		--end

		if self.buffFrame.secureLayout and not secureHeader:IsVisible() then
			self.buffOptMix = nil
		end
		XPerl_Unit_BuffPositions(self, self.buffFrame.buff, self.buffFrame.debuff, pconf.buffs.size, pconf.debuffs.size)
		XPerl_Player_TempEnchantUpdate(self)
		UpdateSecureIcons(self)
	end
end

local function SetBlizzardBuffs(visible)
	for _, frame in ipairs({BuffFrame, DebuffFrame}) do
		if visible then
			frame:Show()
			frame:Update()
		else
			frame:Hide()
		end
	end
end

function XPerl_Player_BuffSetup(self)
	if InCombatLockdown() then
		XPerl_QueueOutOfCombat(XPerl_Player_BuffSetup, self)
		return
	end
	if (not pconf.buffs.enable) then
		if secureHeader then
			UnregisterStateDriver(secureHeader, "visibility")
			secureHeader:Hide()
		end
		self.firstExpire = nil
		if (self.buffFrame) then
			self.buffFrame:Hide()
			ev:UnregisterAllEvents()

			SetBlizzardBuffs(true)
		end
		return
	end

	if (not self.buffFrame) then
		self.buffFrame = CreateFrame("Frame", self:GetName().."buffFrame", self)
		self.buffFrame:SetScript("OnUpdate", XPerl_PlayerBuffs_OnUpdate)
		self.buffFrame:SetWidth(200)
		self.buffFrame:SetHeight(32)
		self.buffFrame.buff = {}
		self.buffFrame.debuff = {}

		self.debuffFrame = CreateFrame("Frame", self:GetName().."debuffFrame", self.buffFrame)
		self.tempEnchantFrame = CreateFrame("Frame", self:GetName().."tempEnchantFrame", self.buffFrame)

		XPerl_GetBuffButton(self, 1, 1, true)
		XPerl_GetBuffButton(self, 2, 1, true)
		self.buffFrame.tempEnchant = self.buffFrame.debuff
		self.buffFrame.debuff = {}

		self.buffFrame.tempEnchant[1]:SetParent(self.tempEnchantFrame)
		self.buffFrame.tempEnchant[2]:SetParent(self.tempEnchantFrame)

		for _, button in ipairs(self.buffFrame.tempEnchant) do
			button:SetScript("OnEnter", ShowEnchantTooltip)
			button:SetScript("OnClick", nil)
			button.UpdateTooltip = nil
		end

		XPerl_GetBuffButton(self, 1, 0, true)		-- Need at least 1 buff and debuff icon to anchor debuffs
		XPerl_GetBuffButton(self, 1, 1, true)
	end

	XPerl_SetBuffSize(self)
  
	SetBlizzardBuffs(not pconf.buffs.hideBlizzard)

	ev:RegisterEvent("UNIT_AURA")
	ev:RegisterEvent("UNIT_INVENTORY_CHANGED")
	ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
	ev:RegisterEvent("UNIT_ENTERED_VEHICLE")
	ev:RegisterEvent("UNIT_EXITED_VEHICLE")
	self.buffFrame:Show()

	XPerl_Player_Buffs_PushCooldownConfig()
	XPerl_Unit_UpdateBuffs(XPerl_Player, pconf.buffs.count, pconf.buffs.count, 0, 0)
	XPerl_Player_Buffs_PopCooldownConfig()

	self.buffOptMix = nil
	XPerl_Player_Buffs_Position(self)

	SetupSecureHeader(self)
	UpdateBuffsTimeLeft(XPerl_Player)
end

-- XPerl_Player_TempEnchantUpdate
function XPerl_Player_TempEnchantUpdate(self)
	if not self.buffFrame then return end
	local te = self.buffFrame.tempEnchant
	local main, mainTime, mainCharges, off, offTime, offCharges = GetWeaponEnchantInfo()
	local now = GetTime()
	local shaman = select(2, UnitClass("player")) == "SHAMAN"
	local last
	local changed = false

	local function UpdateHand(hand, slot, active, remaining, charges)
		local button = te[hand]
		if (not button:IsShown()) ~= (not active) then changed = true end
		button:ClearAllPoints()
		if not active then
			button.fullDuration = nil
			button.expireTime = nil
			button:Hide()
			return
		end

		local seconds = (remaining or 0) / 1000
		button:SetID(slot)
		button.icon:SetTexture(GetInventoryItemTexture("player", slot))
		button:SetAlpha(1)
		button.border:SetVertexColor(0.7, 0, 0.7)
		if charges and charges > 1 then
			button.count:SetText(charges)
			button.count:Show()
		else
			button.count:Hide()
		end
		if seconds > 0 and pconf.buffs.cooldown then
			if not button.fullDuration or seconds > button.fullDuration then
				button.fullDuration = shaman and (seconds <= 1800 and 1800 or 3600) or math.max(60, math.ceil(seconds))
			end
			XPerl_CooldownFrame_SetTimer(button.cooldown, now + seconds - button.fullDuration, button.fullDuration, 1)
		else
			button.cooldown:Hide()
		end
		if last then
			button:SetPoint(self.TOPLEFT, last, self.TOPRIGHT, 0, 0)
		else
			button:SetPoint(self.TOPLEFT, self.buffFrame, self.TOPLEFT, 0, 0)
		end
		button:Show()
		last = button
	end

	UpdateHand(1, 16, main, mainTime, mainCharges)
	UpdateHand(2, 17, off, offTime, offCharges)
	local first = self.buffFrame.buff[1]
	first:ClearAllPoints()
	if last then
		first:SetPoint(self.TOPLEFT, last, self.TOPRIGHT, 0, 0)
	else
		first:SetPoint(self.TOPLEFT, self.buffFrame, self.TOPLEFT, 0, 0)
	end
	return changed
end

-- XPerl_Player_SetBuffTooltip
function XPerl_Player_SetBuffTooltip(self)
	if (conf.tooltip.enableBuffs and XPerl_TooltipModiferPressed(true)) then
		if (not conf.tooltip.hideInCombat or not InCombatLockdown()) then
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
			GameTooltip:SetUnitBuff(XPerl_Player.partyid, self:GetID())
		end
	end
end

-- XPerl_Player_SetDeBuffTooltip
function XPerl_Player_SetDeBuffTooltip(self)
	if (conf.tooltip.enableBuffs and XPerl_TooltipModiferPressed(true)) then
		if (not conf.tooltip.hideInCombat or not InCombatLockdown()) then
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
			GameTooltip:SetUnitDebuff(XPerl_Player.partyid, self:GetID())
		end
	end
end

local function HideBlizzardBuffs(self)
	if pconf and pconf.buffs.enable and pconf.buffs.hideBlizzard and XPerl_Player.buffFrame then
		if InCombatLockdown() and self:IsProtected() then
			XPerl_QueueOutOfCombat(HideBlizzardBuffs, self)
		else
			self:Hide()
		end
	end
end

-- PlayerBuffsInit
local function PlayerBuffsInit(self)
	local BuffOnUpdate, DebuffOnUpdate, BuffUpdateTooltip, DebuffUpdateTooltip
	BuffUpdateTooltip = XPerl_Player_SetBuffTooltip
	DebuffUpdateTooltip = XPerl_Player_SetDeBuffTooltip

	XPerl_Player.buffSetup = {
		buffScripts = {
			OnEnter = XPerl_Player_SetBuffTooltip,
			OnUpdate = BuffOnUpdate,
			OnLeave = XPerl_PlayerTipHide,
		},
		debuffScripts = {
			OnEnter = XPerl_Player_SetDeBuffTooltip,
			OnUpdate = DebuffOnUpdate,
			OnLeave = XPerl_PlayerTipHide,
		},
		updateTooltipBuff = BuffUpdateTooltip,
		updateTooltipDebuff = DebuffUpdateTooltip,
		debuffParent = true,
		buffSizeOpt = "PlayerBuffSize",
		debuffSizeMod = 0.2,
		buffAnchor1 = function(self, b)
			if (pconf.buffs.above) then
				self.buffFrame:SetPoint("BOTTOMLEFT", self, "TOPLEFT", 3, 0)
			else
				--if ((self.statsFrame.repBar and self.statsFrame.repBar:IsShown()) or (self.statsFrame.xpBar and self.statsFrame.xpBar:IsShown()) or (self.statsFrame.druidBar and self.statsFrame.druidBar:IsShown())) then
				--	self.buffFrame:SetPoint("TOPLEFT", self.statsFrame, "BOTTOMLEFT", 3, 0)
				--else
					self.buffFrame:SetPoint("TOPLEFT", self.portraitFrame, "BOTTOMLEFT", 3, 0)
				--end
			end

			b:ClearAllPoints()
			if (pconf.buffs.above) then
				b:SetPoint("BOTTOMLEFT", 0, 0)
			else
				b:SetPoint("TOPLEFT", 0, 0)
			end
			self.buffSetup.buffAchor1 = nil
		end,
		debuffAnchor1 = function(self, b)
			b:ClearAllPoints()
			if (pconf.buffs.above) then
				b:SetPoint("BOTTOMLEFT", self.buffFrame.buff[1], "TOPLEFT", 0, 0)
			else
				b:SetPoint("TOPLEFT", self.buffFrame.buff[1], "BOTTOMLEFT", 0, 0)
			end
			self.buffSetup.debuffAchor1 = nil
		end,
	}

	XPerl_RegisterOptionChanger(function()
			XPerl_Player.buffOptMix = nil
			XPerl_Player_BuffSetup(XPerl_Player)
		end
	)

	XPerl_Player.GetBuffSpacing = function(self)
		local w = self.statsFrame:GetWidth()
		if (pconf.portrait) then
			w = w - 2 + self.portraitFrame:GetWidth()
		end
		if (not self.buffSpacing) then
			self.buffSpacing = XPerl_GetReusableTable()
		end
		self.buffSpacing.rowWidth = w

		local srs = 0
		if ((not self.runes or pconf.hideRunes) and not self.conf.buffs.above and pconf.portrait and not pconf.extendPortrait) then
			if (self.statsFrame.xpBar and self.statsFrame.xpBar:IsShown()) then
				srs = 10
			end
			if (self.statsFrame.repBar and self.statsFrame.repBar:IsShown()) then
				srs = srs + 10
			end
			if (self.statsFrame.druidBar and self.statsFrame.druidBar:IsShown()) then
				srs = srs + 10
			end
		end
                
		if (srs > 0 and pconf.portrait) then
			self.buffSpacing.smallRowHeight = srs
			self.buffSpacing.smallRowWidth = self.portraitFrame:GetWidth() - 2
		else
			self.buffSpacing.smallRowHeight = 0
			self.buffSpacing.smallRowWidth = w
		end
	end

	BuffFrame:HookScript("OnShow", HideBlizzardBuffs)
	if (DebuffFrame) then
		DebuffFrame:HookScript("OnShow", HideBlizzardBuffs)
	end

	XPerl_Player_BuffSetup(XPerl_Player)

	PlayerBuffsInit = nil
end

local function PlayerBuffsOnEvent(self, event, unit)
--XPerl_ShowMessage("PlayerBuffs")

	if (event == "UNIT_AURA" and (unit == "player" or unit == "vehicle")) then
		-- The PLAYER_AURAS_CHANGED event is not given if an own buff is refreshed, hence we don't get expire times updated
		-- So we intercept UNIT_AURA for this, but will still have to catch PLAYER_AURAS_CHANGED because there's some
		-- latency between a buff expiring (according to UNIT_BUFF), and the aura fading (according to PLAYER_AURAS_CHANGED).

		-- So, instead of doing double work we'll set a flag and do it during the OnUpdate
		if (pconf.buffs.enable) then
			buffsUpdateFlag = true
		end

	elseif event == "PLAYER_EQUIPMENT_CHANGED" or (event == "UNIT_INVENTORY_CHANGED" and unit == "player") then
		if XPerl_Player.partyid == "player" and pconf.buffs.enable then
			buffsUpdateFlag = true
		end

	elseif (event == "PLAYER_ENTERING_WORLD") then
		self:UnregisterEvent("PLAYER_ENTERING_WORLD")
		PlayerBuffsInit(self)

	elseif (event == "UNIT_ENTERED_VEHICLE" or event == "UNIT_EXITED_VEHICLE") then
		-- We want to insure that and update to buffs happen uppone entering a Vehicle
		if (pconf.buffs.enable) then
			buffsUpdateFlag = true
		end
	end
end

ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", PlayerBuffsOnEvent)
ev:Show()
