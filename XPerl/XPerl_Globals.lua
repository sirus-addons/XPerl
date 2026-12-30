-- X-Perl UnitFrames
-- Author: Zek <Boodhoof-EU>
-- License: GNU GPL v3, 29 June 2007 (see LICENSE.txt)

XPerlLocked		= 1
local conf
local ConfigRequesters = {}
XPerl_OutOfCombatQueue	= {}
local playerName
local iFixed1
local totalBlocked = 0
local xperlBlocked = 0
local lastConfigMode
local maxRevision

function XPerl_GetRevision()
	return (maxRevision and "r"..maxRevision) or ""
end
function XPerl_SetModuleRevision(rev)
	if (rev) then
		rev = strmatch(rev, "Revision: (%d+)")
		if (rev) then
			rev = tonumber(rev)
			if (not maxRevision or rev > maxRevision) then
				maxRevision = rev
			end
		end
	end
end
local raidClasses = {"WARRIOR", "ROGUE", "HUNTER", "MAGE", "WARLOCK", "PRIEST", "DRUID", "SHAMAN", "PALADIN", "DEATHKNIGHT", "MONK"}
XPerl_RaidClassCount = #raidClasses

function XPerl_NormalizeRaidClasses(raid)
	local classes = type(raid.class) == "table" and raid.class or {}
	local missing, ordered = {}, {}
	for _, name in ipairs(raidClasses) do
		missing[name] = true
	end
	for i = 1, XPerl_RaidClassCount do
		local item = classes[i]
		if (type(item) == "table" and missing[item.name]) then
			ordered[#ordered + 1] = item
			missing[item.name] = nil
		end
	end
	if (not next(missing)) then
		return
	end
	for _, name in ipairs(raidClasses) do
		if (missing[name]) then
			ordered[#ordered + 1] = {name = name, enable = 1}
		end
	end
	raid.class = ordered
end

function XPerl_RaidCount()
	return IsInRaid() and GetNumGroupMembers() or 0
end

function XPerl_IsRaidOfficer()
	return IsInRaid() and (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player"))
end

local AddRevision = XPerl_SetModuleRevision

XPerl_SetModuleRevision("$Revision: 384 $")

function XPerl_Notice(...)
	if (DEFAULT_CHAT_FRAME) then
		DEFAULT_CHAT_FRAME:AddMessage(XPerl_ProductName.." - |c00FFFF80"..format(...))
	end
end

-- XPerl_RequestConfig
-- Setup a callback to give config around to local variables
function XPerl_RequestConfig(getConfig, rev)
	tinsert(ConfigRequesters, getConfig)
	if (XPerlDB) then
		getConfig(XPerlDB)
	end
	AddRevision(rev)
end

local configSections = {"player", "pet", "colour", "target", "targettarget", "focus", "party", "partypet", "raid",
	"rangeFinder", "highlight", "highlightDebuffs", "buffs", "buffHelper", "bar", "minimap", "transparency"}

local function HasConfigSections(set)
	if type(set) ~= "table" then return false end
	for _, section in ipairs(configSections) do
		if type(set[section]) ~= "table" then return false end
	end
	return true
end

-- CurrentConfig()
local function CurrentConfig()
	local ret

	local function CompleteConfig(set)
		if HasConfigSections(set) then return set end
		local defaults = {}
		XPerl_Defaults(defaults)
		if type(set) ~= "table" then return defaults end
		for key, value in pairs(defaults) do
			if type(value) == "table" and type(set[key]) ~= "table" then
				set[key] = value
			end
		end
		return set
	end

	if (not XPerlConfigNew) then return CompleteConfig() end
	if (XPerlConfigSavePerCharacter) then
		if (not XPerlConfigNew[GetRealmName()]) then
			XPerlConfigNew[GetRealmName()] = {}
		end

		ret = CompleteConfig(XPerlConfigNew[GetRealmName()][playerName])
		XPerlConfigNew[GetRealmName()][playerName] = ret
	else
		ret = CompleteConfig(XPerlConfigNew.global)
		XPerlConfigNew.global = ret
	end

	return ret
end

-- GiveConfig
local function GiveConfig()
	conf = CurrentConfig()
	if conf.showTutorials == 0 then conf.showTutorials = false end
	XPerl_NormalizeRaidClasses(conf.raid)
	XPerlDB = conf

	if (conf.minimap.minimapPos == nil) then
		conf.minimap.minimapPos = (180 - (conf.minimap.pos or 186)) % 360
		conf.minimap.hide = not conf.minimap.enable
		conf.minimap.pos, conf.minimap.radius, conf.minimap.enable = nil, nil, nil
	end
	LibStub("LibDBIcon-1.0"):Refresh("X-Perl UnitFrames", conf.minimap)

	for k,v in pairs(ConfigRequesters) do
		v(conf)
	end
end

XPerl_GiveConfig = GiveConfig

-- XPerl_ResetDefaults
function XPerl_ResetDefaults()
	if not XPerlConfigNew then return end

	local conf = {}

	XPerl_Defaults(conf)

	if (XPerlConfigSavePerCharacter) then
		XPerlConfigNew[GetRealmName()][playerName] = conf
	else
		XPerlConfigNew.global = conf
	end

	GiveConfig()

	XPerl_OptionActions()

	if (XPerl_Options and XPerl_Options:IsShown()) then
		XPerl_Options:Hide()
		XPerl_Options:Show()
	end
end

-- CopyTable
function XPerl_CopyTable(old)
	if (not old) then
		return
	end

	local new = XPerl_GetReusableTable()

	for k,v in pairs(old) do
		if (type(v) == "table") then
			new[k] = XPerl_CopyTable(v)
		else
			new[k] = v
		end
	end

	return new
end

-- ImportOldConfigs()
local function ImportOldConfigs()
	local config = {}
	if (XPerlConfig_Global) then
		for realm,realmList in pairs(XPerlConfig_Global) do
			config[realm] = {}
			for player,settings in pairs(realmList) do
				local converted = XPerl_ImportOldConfig(settings)
				if not HasConfigSections(converted) then return end
				config[realm][player] = converted
			end
		end
	end
	if (XPerlConfig) then
		config.global = XPerl_ImportOldConfig(XPerlConfig)
		if not HasConfigSections(config.global) then return end
	end
	return config
end

-- XPerl_UnitEvents
local unitEvents = {}
function XPerl_UnitEvents(self, eventArray, eventList)

	local unit = self.partyid
	if (not unit) then
		unit = self:GetAttribute("unit")
		if (not unit) then
			return
		end
	end

	local a = unitEvents[unit]
	if (not a) then
		a = {}
		unitEvents[unit] = a
	end

	a.array = eventArray
	for k,v in pairs(eventList) do
		local selves = a[v]
		if (not selves) then
			selves = {}
			a[v] = selves
		end
		tinsert(selves, self)
		XPerl_Globals:RegisterEvent(v)
	end
end

-- XPerl_UnitEvent
local function XPerl_UnitEvent(unit, event, ...)
	local a = unitEvents[unit]
	local selves = a and a[event]
	if (selves) then
		for i, frame in ipairs(selves) do
			a.array[event](frame, ...)
		end
		return true
	end
end

-- XPerl_RegisterBasics
function XPerl_RegisterBasics(self, eventArray)
	XPerl_UnitEvents(self, eventArray, {"UNIT_POWER", "UNIT_MAXPOWER", "UNIT_HEALTH",
			"UNIT_MAXHEALTH", "UNIT_LEVEL", "UNIT_DISPLAYPOWER", "UNIT_NAME_UPDATE"})
end

-- onEventPostSetup
local function onEventPostSetup(self, event, unit, ...)
	if (unit and XPerl_UnitEvent(unit, event, ...)) then
		return
	end

	if (event == "PLAYER_REGEN_ENABLED") then
		if (not XPerlDB) then
			return
		end
		if (XPerl_OutOfCombatOptionSet) then
			XPerl_OutOfCombatOptionSet = nil
			XPerl_OptionActions()
		end
		local queue = XPerl_OutOfCombatQueue
		XPerl_OutOfCombatQueue = {}
		for i,v in ipairs(queue) do
			if (v[2] == nil) then
				v[1]()
			else
				v[1](v[2])
			end
		end

	--elseif (event == "ADDON_ACTION_BLOCKED") then
		--totalBlocked = totalBlocked + 1
		--if (strfind(arg2, "^XPerl")) then
		--	xperlBlocked = xperlBlocked + 1
		--end
		--if (not iFixed1) then
		--	if (strfind(arg2, "PetActionBarFrame")) then
		--		if (not PetActionBarFrame:GetAttribute("unit", "pet")) then
		--			iFixed1 = true
		--			--XPerl_Notice("Pet Frame Issue Detected: Setting up workaround")
		--			XPerl_ProtectedCall(function()
		--				PetActionBarFrame:SetAttribute("unit", "pet")
		--				RegisterUnitWatch(PetActionBarFrame)
		--			end)
		--		end
		--	end
		--end
	end
end

-- XPerl_RegisterLDB
local function XPerl_RegisterLDB()
	local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
	if (LDB) then
		local ldbSource = LDB:NewDataObject("X-Perl UnitFrames", {
			type = "launcher",
			text = XPerl_ShortProductName,
			icon = XPerl_ModMenuIcon,
		})

		if (ldbSource) then
			function ldbSource:Update()
				self.text = XPerl_Version
			end
			ldbSource.OnClick = XPerl_MinimapButton_OnClick
			ldbSource.OnEnter = XPerl_MinimapButton_OnEnter
			ldbSource.OnLeave = XPerl_MinimapButton_OnLeave
			LibStub("LibDBIcon-1.0"):Register("X-Perl UnitFrames", ldbSource, conf.minimap)
		end
	end
	XPerl_RegisterLDB = nil
end

local function startupCheckSettings(self,event)
	playerName = UnitName("player")
	self:UnregisterEvent(event)

	local newUser = not XPerlConfigNew and not XPerlConfig and not XPerlConfig_Global

	if newUser then
		XPerlConfigNew = {ConfigVersion = XPerl_VersionNumber}
	elseif not XPerlConfigNew or XPerlConfigNew.ConfigVersion ~= XPerl_VersionNumber then
		XPerl_pcall(XPerl_UpgradeSettings)
	end

	GiveConfig()

	ImportOldConfigs = nil
	XPerl_ImportOldConfig = nil
	XPerl_UpgradeSettings = nil

	XPerl_pcall(XPerl_ValidateSettings)

	if (newUser) then
		conf.showTutorials = true
	end

	XPerl_Init()
	XPerl_BlizzFrameDisable = nil
	XPerl_RegisterLDB()

	lastConfigMode = XPerlConfigSavePerCharacter
	XPerl_Globals_AddonLoaded = nil
end

-- XPerl_Globals_OnEvent
function XPerl_Globals_OnEvent(self, event, ...)

	--if (event == "ADDON_LOADED") then
	--	if (... == "XPerl") then
    --
	--	end

	if (event == "VARIABLES_LOADED") then
		self:UnregisterEvent(event)

		--XPerl_Init()
		--XPerl_BlizzFrameDisable = nil
		--XPerl_RegisterLDB()

	elseif (event == "PLAYER_LOGIN") then
		self:UnregisterEvent(event)
		startupCheckSettings(self,event)
		XPerl_MinimapButton_Init(LibStub("LibDBIcon-1.0"):GetMinimapButton("X-Perl UnitFrames"))
		XPerl_InitHealPrediction()

	elseif (event == "PLAYER_ENTERING_WORLD") then
		self:UnregisterEvent(event)

		self:SetScript("OnEvent", onEventPostSetup)
		XPerl_Globals_OnEvent = nil
	end
end

-- XPerl_GetBlocked()
-- debug
--function XPerl_GetBlocked()
--	return xperlBlocked, totalBlocked
--end

-- XPerl_SetMyGlobal
function XPerl_SetMyGlobal()
	if not XPerlConfigNew then return end
	local realm = GetRealmName()

	if (not lastConfigMode and XPerlConfigSavePerCharacter) then
		if (not XPerlConfigNew[realm]) then
			XPerlConfigNew[realm] = {}
		end
		if (XPerlConfigNew.global) then
			XPerlConfigNew[realm][playerName] = XPerl_CopyTable(XPerlConfigNew.global)
		else
			XPerlConfigNew[realm][playerName] = {}
			XPerl_Defaults(XPerlConfigNew[realm][playerName])
		end

	elseif (lastConfigMode and not XPerlConfigSavePerCharacter) then
		if (XPerlConfigNew[realm] and XPerlConfigNew[realm][playerName]) then
			XPerlConfigNew.global = XPerl_CopyTable(XPerlConfigNew[realm][playerName])
		else
			XPerlConfigNew.global = {}
			XPerl_Defaults(XPerlConfigNew.global)
		end
	end

	lastConfigMode = XPerlConfigSavePerCharacter

	GiveConfig()
end

function XPerl_TutorialAvailable()
	if IsAddOnLoaded("XPerl_Tutorial") then return true end
	local name, _, _, enabled, loadable = GetAddOnInfo("XPerl_Tutorial")
	return not not (name and enabled and loadable)
end

local function LoadOptionsModule()
	local unit = UnitName("player")
	local disabled
	if unit then
		for i = 1, GetNumAddOns() do
			if GetAddOnInfo(i) == "XPerl_Options" then
				if GetAddOnEnableState(unit, i) == 0 then
					EnableAddOn(i, unit)
					disabled = i
				end
				break
			end
		end
	end
	local called, loaded, reason = pcall(LoadAddOn, disabled or "XPerl_Options")
	if disabled then DisableAddOn(disabled, unit) end
	if not called then return nil, loaded end
	return loaded, reason
end

-- XPerl_LoadOptions
function XPerl_LoadOptions()
	if (not IsAddOnLoaded("XPerl_Options")) then
		local ok, reason = LoadOptionsModule()

		if (not ok) then
			XPerl_Notice("Failed to load X-Perl Options ("..tostring(reason)..")")
			return
		else
			collectgarbage()			-- Reclaims about 1.4Mb from loading options
		end
	end

	return XPerl_Options_Defaults
end

-- XPerl_ImportOldConfig
function XPerl_ImportOldConfig(old)
	if type(old) == "table" and XPerl_Options_ImportOldConfig then
		return XPerl_Options_ImportOldConfig(XPerl_CopyTable(old))
	end
end

function XPerl_UpgradeSettings()
	if not XPerl_LoadOptions() or not XPerl_Options_UpgradeSettings then return end
	local importing = not XPerlConfigNew
	local config
	if importing then
		config = ImportOldConfigs()
		if not config then return end
	else
		config = XPerl_CopyTable(XPerlConfigNew)
	end
	if not XPerl_Options_UpgradeSettings(config) then return end
	config.ConfigVersion = XPerl_VersionNumber
	XPerlConfigNew = config
	if importing then
		XPerlConfig_Global = nil
		XPerlConfig = nil
	end
end

-- XPerl_ValidateSettings()
function XPerl_ValidateSettings()

	local function validate(set)
		if (set) then
			if (not set.buffs) then
				set.buffs = {enable = 1, size = 20, maxrows = 2}
			else
				if (not set.buffs.size) then
					set.buffs.size = 20
				end
				if (not set.buffs.maxrows) then
					set.buffs.maxrows = 2
				end
			end
			if (not set.debuffs) then
				set.debuffs = {enable = 1, size = 20}
			elseif (not set.debuffs.size) then
				set.debuffs.size = set.buffs.size
			end

			if (not set.healerMode) then
				set.healerMode = {type = 1}
			end
			if (not set.size) then
				set.size = {width = 0}
			end
		end
	end

	local list = {"player", "pet", "party", "partypet", "target", "focus", "targettarget", "targettargettarget", "focustarget", "pettarget", "raid"}

	for k,v in pairs(list) do
		validate(conf[v])
	end

	if (not conf.pet) then
		conf.pet = {enable = 1}
	end
	if (not conf.pet.castBar) then
		conf.pet.castBar = {enable = 1}
	end

	if (conf.colour and not conf.colour.gradient) then
		conf.colour.gradient = {
			enable	= 1,
			s	= {r = 0.25, g = 0.25, b = 0.25, a = 1},
			e	= {r = 0.1, g = 0.1, b = 0.1, a = 0}
		}
	end

	if (not conf.custom) then
		conf.custom = {
			enable = true,
			alpha = 0.5,
			blend = "ADD",
		}
	end

	if (XPerl_HiddenDebuffs_EnsureConfig) then
		XPerl_HiddenDebuffs_EnsureConfig(conf)
	end

	if (XPerl_Absorb_EnsureConfig) then
		XPerl_Absorb_EnsureConfig(conf)
	end

	-- Existing characters: keep previous always-on heal prediction until toggled off
	if (conf.healPrediction == nil) then
		conf.healPrediction = 1
	end

	XPerl_ValidateSettings = nil
end
