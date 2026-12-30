-- X-Perl UnitFrames
-- Author: Zek <Boodhoof-EU>
-- License: GNU GPL v3, 29 June 2007 (see LICENSE.txt)

local conf

XPerl_Tutorial = setmetatable({}, {__call = function(self, n) self:Start(n) end})
local xpTut = XPerl_Tutorial

-- XPerl_Tutorial:Reset()
function xpTut:Reset()
	if (conf) then
		self:ClearPending()
		conf.showTutorials = true
		conf.tutorialFlags = nil
	end
end

-- XPerl_Tutorial:Notified
function xpTut:Flagged(id)
	return conf and conf.tutorialFlags and strsub(conf.tutorialFlags, id, id) == "1"
end

-- xpTut:FlagTutorial(id)
function xpTut:FlagTutorial(id)
	if (not conf) then
		return
	end
	conf.tutorialFlags = string.sub((conf.tutorialFlags or "")..string.rep("0", id), 1, id - 1).."1"..string.sub((conf.tutorialFlags or ""), id + 1)
end

local pending = {}
local alert = CreateFrame("Button", nil, UIParent, "UIPanelButtonTemplate")
alert:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -40, 170)
alert:SetSize(250, 24)
alert:Hide()

local panel = CreateFrame("Frame", nil, UIParent)
panel:SetFrameStrata("DIALOG")
panel:SetPoint("BOTTOMRIGHT", alert, "BOTTOMRIGHT")
panel:SetSize(360, 160)
panel:SetBackdrop({
	bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
	edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
	tile = true, tileSize = 32, edgeSize = 24,
	insets = {left = 6, right = 6, top = 6, bottom = 6}
})
panel:EnableMouse(true)
panel:Hide()

local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", -3, -3)

local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 18, -18)
title:SetWidth(308)
title:SetJustifyH("LEFT")
local text = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -12)
text:SetWidth(324)
text:SetJustifyH("LEFT")

local toggle = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
toggle:SetPoint("BOTTOMLEFT", 12, 8)
local label = toggle:CreateFontString(nil, "ARTWORK", "GameFontNormal")
label:SetPoint("LEFT", toggle, "RIGHT", 0, 0)
toggle:SetScript("OnClick", function(self)
	conf.showTutorials = not not self:GetChecked()
	if not conf.showTutorials then
		xpTut:ClearPending()
	end
end)

local function NextAlert()
	if pending[1] and not panel:IsShown() then
		alert:SetText(XPerl_ShortProductName.." - ".._G["XPERL_TUTORIAL_TITLE"..pending[1]])
		alert:SetWidth(alert:GetTextWidth() + 28)
		alert:Show()
	end
end

function xpTut:ClearPending()
	wipe(pending)
	alert:Hide()
	panel:Hide()
end

function xpTut:Start(id)
	if not id or not conf or not conf.showTutorials or self:Flagged(id) then
		return
	end
	if not _G["XPERL_TUTORIAL_TITLE"..id] or not _G["XPERL_TUTORIAL"..id] then
		return
	end
	for _, queued in ipairs(pending) do
		if queued == id then
			return
		end
	end
	tinsert(pending, id)
	NextAlert()
end

alert:SetScript("OnClick", function(self)
	local id = tremove(pending, 1)
	if id then
		xpTut:FlagTutorial(id)
		self:Hide()
		title:SetText(self:GetText())
		text:SetText((_G["XPERL_TUTORIAL"..id]:gsub("\r", "\n")))
		panel:SetHeight(title:GetStringHeight() + text:GetStringHeight() + 76)
		label:SetText(XPERL_CONF_SHOW_TUTORIAL or TUTORIALS or XPerl_ShortProductName)
		toggle:SetChecked(conf.showTutorials)
		panel:Show()
	end
end)
panel:SetScript("OnHide", NextAlert)

XPerl_RequestConfig(function(new)
	if conf ~= new then
		xpTut:ClearPending()
		conf = new
	end
end, "$Revision: 382 $")
