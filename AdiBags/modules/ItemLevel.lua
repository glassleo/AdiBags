--[[
AdiBags - Adirelle's bag addon.
Copyright 2013-2021 Adirelle (adirelle@gmail.com)
All rights reserved.

This file is part of AdiBags.

AdiBags is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version.

AdiBags is distributed in the hope that it will be useful,
but WITHOUT ANY WARRANTY; without even the implied warranty of
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
GNU General Public License for more details.

You should have received a copy of the GNU General Public License
along with AdiBags.  If not, see <http://www.gnu.org/licenses/>.
--]]

local addonName, addon = ...
local L = addon.L

--<GLOBALS
local _G = _G
local abs = _G.math.abs
local GetItemInfo = _G.C_Item.GetItemInfo
local ITEM_QUALITY_HEIRLOOM
local ITEM_QUALITY_POOR

if addon.isRetail then
	ITEM_QUALITY_HEIRLOOM = _G.Enum.ItemQuality.Heirloom
	ITEM_QUALITY_POOR = _G.Enum.ItemQuality.Poor
else
	ITEM_QUALITY_HEIRLOOM = _G.LE_ITEM_QUALITY_HEIRLOOM
	ITEM_QUALITY_POOR = _G.LE_ITEM_QUALITY_POOR
end

local QuestDifficultyColors = _G.QuestDifficultyColors
local UnitLevel = _G.UnitLevel
local modf = _G.math.modf
local max = _G.max
local min = _G.min
local pairs = _G.pairs
local select = _G.select
local unpack = _G.unpack
local wipe = _G.wipe
local ExtractLink
if addon.isRetail then
	ExtractLink = _G.LinkUtil.ExtractLink
end
--GLOBALS>

local mod = addon:NewModule('ItemLevel', 'ABEvent-1.0')
mod.uiName = L['Item level']
mod.uiDesc = L['Display the level of equippable item in the top left corner of the button.']

local colorSchemes = {
	none = function() return 1, 1 ,1 end
}

local texts = {}
local updateCache = {}

local SyLevel = _G.SyLevel
local SyLevelBypass
if SyLevel then
	function SyLevelBypass() return mod:IsEnabled() and mod.db.profile.useSyLevel end
else
	function SyLevelBypass() return false end
end

function mod:OnInitialize()
	self.db = addon.db:RegisterNamespace(self.moduleName, {
		profile = {
			useSyLevel = false,
			equippableOnly = true,
			colorScheme = 'level',
			minLevel = 1,
			ignoreJunk = true,
			ignoreHeirloom = true,
			showBattlePetLevels = true,
		},
	})
	if self.db.profile.colored == true then
		self.db.profile.colorScheme = 'original'
		self.db.profile.colored = nil
	elseif self.db.profile.colored == false then
		self.db.profile.colorScheme = 'none'
		self.db.profile.colored = nil
	end
	if SyLevel then
		SyLevel:RegisterPipe(
			'Adibags',
			function() self.db.profile.useSyLevel = true end,
			function() self.db.profile.useSyLevel = false end,
			function() self:SendMessage('AdiBags_UpdateAllButtons') end,
			'AdiBags'
		)
		SyLevel:RegisterFilterOnPipe('Adibags', 'Item level text')
		SyLevelDB.EnabledFilters['Item level text']['Adibags'] = true
	end
end

function mod:OnEnable()
	self:RegisterMessage('AdiBags_UpdateButton', 'UpdateButton')
	if SyLevel and self.db.profile.useSyLevel and not SyLevel:IsPipeEnabled('Adibags') then
		SyLevel:EnablePipe('Adibags')
	end
	self:SendMessage('AdiBags_UpdateAllButtons')
end

function mod:OnDisable()
	wipe(updateCache)
	for _, text in pairs(texts) do
		text:Hide()
	end
end

local function CreateText(button)
	local text = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	text:SetPoint("TOPLEFT", button, 3, -1)
	text:Hide()
	texts[button] = text
	return text
end

function mod:UpdateButton(event, button)
	if addon.isRetail then
		mod:UpdateButton_Retail(event, button)
	else
		mod:UpdateButton_Classic(event, button)
	end
end

function mod:UpdateButton_Retail(event, button)
	local settings = self.db.profile
	local text = texts[button]
	local link = button:GetItemLink()
	-- Integration with SyLevel. If useSyLevel then let SyLevel handle item level logic.
	if SyLevel then
		if settings.useSyLevel then
			if text then
				text:Hide()
			end
			SyLevel:CallFilters('Adibags', button, link)
			return
		else
			SyLevel:CallFilters('Adibags', button, nil)
		end
	end
	if updateCache[button] == link then return end
	local level -- The level to display for this item
	local color -- should be a table of color values to be passed to SetTextColor like returned by C_Item.GetItemQualityColor()
	local shouldShow = false -- Set to true if this text should be shown
	-- Item Logic
	if link then
		local linkType, linkOptions = ExtractLink(link)
		if linkType == "item" then
			local _, _, quality, _, reqLevel, _, _, _, loc = GetItemInfo(link)
			local item = Item:CreateFromBagAndSlot(button.bag, button.slot)
			level = item and item:GetCurrentItemLevel() or 0
			if loc == "INVTYPE_BAG" then
				local id = button:GetItemID() or 0

				--! bags
				local bags = {
					[212335] = 36, -- Collector's Carryall
					[194020] = 36, -- Chronocloth Reagent Bag
					[60218]  = 36, -- Lure Master Tackle Box
					[54446]  = 36, -- Hyjal Expedition Bag
					[70138]  = 36, -- Luxurious Silk Gem Bag
					[54445]  = 36, -- Otherworldly Bag
					[206003] = 36, -- Horadric Haversack
					[95536]  = 36, -- Magnificent Hide Pack
					[174969] = 36, -- Alpaca Saddlebag
					[70137]  = 36, -- Triple-Reinforced Mining Bag
					[216653] = 36, -- Timerunner's Satchel
					[60217]  = 36, -- Elementium Toolbox
					[116260] = 36, -- Burnished Mining Bag
					[116259] = 36, -- Burnished Leather Bag
					[70136]  = 36, -- Royal Scribe's Satchel
					[92747]  = 36, -- Advanced Refrigeration Unit
					[116261] = 36, -- Burnished Inscription Bag
					[202194] = 34, -- Misty Satchel
					[194018] = 34, -- Azureweave Expedition Pack
					[138300] = 34, -- Madman's Luggage
					[183634] = 34, -- Papa's Mint Condition Bag
					[202287] = 34, -- Paw-Made Winterpelt Reagent Bag
					[194017] = 32, -- Wildercloth Bag
					[194019] = 32, -- Simply Stitched Reagent Bag
					[184480] = 32, -- Lightless Silk Pouch
					[154696] = 32, -- Embroidered Deep Sea Bag
					[187442] = 32, -- Scholar's Ancient Pack
					[45773]  = 32, -- Emerald Bag
					[92748]  = 32, -- Portable Refrigerator
					[44446]  = 32, -- Pack of Endless Pockets
					[38347]  = 32, -- Mammoth Mining Bag
					[41598]  = 32, -- Mysterious Bag
					[183960] = 32, -- Portable Pocket Dimension
					[186560] = 32, -- Semi-Permeable Gelatinous Storage Pouch
					[130943] = 32, -- Reusable Tote Bag
					[23775]  = 32, -- Titanium Toolbox
					[180375] = 32, -- Hopebreaker's Pack
					[154695] = 30, -- Deep Sea Bag
					[114821] = 30, -- Hexweave Bag
					[142075] = 30, -- Imbued Silkweave Bag
					[184479] = 30, -- Shrouded Cloth Bag
					[184033] = 30, -- Extra-Spacious Knapsack
					[161999] = 30, -- Pack of Many Pockets
					[140335] = 30, -- Totem Tote
					[161976] = 30, -- Admiralty Marine's Duffel
					[166699] = 30, -- Desert Rucksack
					[182716] = 30, -- Messenger's Satchel
					[162588] = 30, -- Weathered Scrollcase
					[166700] = 30, -- Durable Sailor's Duffel
					[82446]  = 28, -- Royal Satchel
					[38225]  = 28, -- Mycah's Botanical Bag
					[160452] = 28, -- Goat's Tote
					[113094] = 28, -- Gronnskin Bag
					[129195] = 28, -- Vile Stalkerskin Pouch
					[38399]  = 28, -- Trapper's Traveling Pack
					[21858]  = 28, -- Spellfire Bag
					[29540]  = 28, -- Reinforced Mining Bag
					[142544] = 28, -- Horadric Satchel
					[54444]  = 26, -- Illusionary Bag
					[194715] = 26, -- Gatherer's Reagent Pouch
					[130320] = 26, -- Addie's Ink-Stained Satchel
					[24270]  = 24, -- Bag of Jewels
					[51809]  = 24, -- Portable Hole
					[88397]  = 24, -- Grummlepack
					[22252]  = 24, -- Satchel of Cenarius
					[127035] = 24, -- Silkweave Satchel
					[34490]  = 24, -- Bag of Many Hides
					[98059]  = 24, -- Kor'kron Supply Satchel
					[23774]  = 24, -- Fel Iron Toolbox
					[18714]  = 24, -- Ancient Sinew Wrapped Lamina
					[69748]  = 24, -- Tattered Hexcloth Bag
					[130156] = 24, -- Crane Bag
					[22249]  = 24, -- Big Bag of Enchantment
					[188213] = 24, -- Large Green Bag
					[38082]  = 22, -- Gigantique Bag
					[54443]  = 22, -- Embersilk Bag
					[41600]  = 22, -- Glacial Bag
					[50316]  = 22, -- Papa's Brand New Bag
					[49295]  = 22, -- Enlarged Onyxia Hide Backpack
					[41597]  = 22, -- Abyssal Bag
					[43345]  = 22, -- Dragon Hide Bag
					[170475] = 22, -- Mardivas's Retention Dimension Invention
					[30746]  = 20, -- Mining Sack
					[22251]  = 20, -- Cenarion Herb Bag
					[41599]  = 20, -- Frostweave Bag
					[67389]  = 20, -- Carriage - Exclusive Enchanting Evening Purse
					[202188] = 20, -- Storm-Battered Reagent Bag
					[30747]  = 20, -- Gem Pouch
					[34482]  = 20, -- Leatherworker's Satchel
					[21872]  = 20, -- Ebon Shadowbag
					[30748]  = 20, -- Enchanter's Satchel
					[30745]  = 20, -- Heavy Toolbox
					[34105]  = 20, -- Quiver of a Thousand Feathers
					[44447]  = 20, -- Dragonscale Ammo Pouch
					[67392]  = 20, -- Carriage - Exclusive Gem Studded Clutch
					[21876]  = 20, -- Primal Mooncloth Bag
					[34845]  = 20, -- Pit Lord's Satchel
					[67393]  = 20, -- Carriage - Going Green Herb Tote Bag
					[35516]  = 20, -- Sun Touched Satchel
					[50317]  = 20, -- Papa's New Bag
					[44448]  = 20, -- Nerubian Reinforced Quiver
					[34106]  = 20, -- Netherscale Ammo Pouch
					[22248]  = 20, -- Enchanted Runecloth Bag
					[118235] = 20, -- Ogre Diving Cap
					[67395]  = 20, -- Carriage - Meeya Leather Bag
					[34067]  = 20, -- Tattered Hexcloth Sack
					[67390]  = 20, -- Carriage - Maddy High Tech Bag
					[123958] = 20, -- Demon Hide Satchel
					[67396]  = 20, -- Carriage - Christina Precious Metal Bag
					[67394]  = 20, -- Carriage - Xandera Student's Satchel
					[138293] = 18, -- Explorer's Pack
					[21843]  = 18, -- Imbued Netherweave Bag
					[17966]  = 18, -- Onyxia Hide Backpack
					[14156]  = 18, -- Bottomless Bag
					[22679]  = 18, -- Supply Bag
					[21342]  = 18, -- Core Felcloth Bag
					[27680]  = 18, -- Halaani Bag
					[33117]  = 18, -- Jack-o'-Lantern
					[19914]  = 18, -- Panther Hide Sack
					[34099]  = 18, -- Knothide Ammo Pouch
					[29118]  = 18, -- Smuggler's Ammo Pouch
					[21841]  = 16, -- Netherweave Bag
					[4500]   = 16, -- Traveler's Backpack
					[39489]  = 16, -- Scribe's Satchel
					[14155]  = 16, -- Mooncloth Bag
					[22246]  = 16, -- Enchanted Mageweave Pouch
					[19291]  = 16, -- Darkmoon Storage Box
					[67533]  = 16, -- Orgrimmar Satchel
					[21341]  = 16, -- Felcloth Bag
					[208031] = 16, -- Convenient Crate
					[92070]  = 16, -- Huojin Satchel
					[67535]  = 16, -- Silvermoon Satchel
					[20400]  = 16, -- Pumpkin Bag
					[67526]  = 16, -- Darnassian Satchel
					[11742]  = 16, -- Wayfarer's Knapsack
					[67529]  = 16, -- Undercity Satchel
					[67528]  = 16, -- Ironforge Satchel
					[67527]  = 16, -- Exodar Satchel
					[67532]  = 16, -- Gilnean Satchel
					[117445] = 16, -- Clefthoof Hide Satchel
					[2663]   = 16, -- Ribbly's Bandolier
					[67531]  = 16, -- Stormwind Satchel
					[67534]  = 16, -- Thunder Bluff Satchel
					[34100]  = 16, -- Knothide Quiver
					[10959]  = 16, -- Demon Hide Sack
					[67525]  = 16, -- Bilgewater Satchel
					[67530]  = 16, -- Gnomeregan Satchel
					[67536]  = 16, -- Darkspear Satchel
					[2662]   = 16, -- Ribbly's Quiver
					[19319]  = 16, -- Harpy Hide Quiver
					[19320]  = 16, -- Gnoll Skin Bandolier
					[92071]  = 16, -- Tushui Satchel
					[103629] = 16, -- Lucky Satchel
					[14046]  = 14, -- Runecloth Bag
					[3914]   = 14, -- Journeyman's Backpack
					[60335]  = 14, -- Thick Hide Pack
					[30744]  = 14, -- Draenic Leather Pack
					[1685]   = 14, -- Troll-Hide Bag
					[21340]  = 14, -- Soul Pouch
					[67387]  = 14, -- Carriage Signature Bag
					[29144]  = 14, -- Worg Hide Quiver
					[29143]  = 14, -- Clefthoof Hide Quiver
					[11324]  = 14, -- Explorer's Knapsack
					[9587]   = 14, -- Thawpelt Sack
					[22250]  = 12, -- Herb Pouch
					[4499]   = 12, -- Huge Brown Sack
					[178176] = 12, -- Tunk's Trunk
					[10050]  = 12, -- Mageweave Bag
					[8217]   = 12, -- Quickdraw Quiver
					[1652]   = 12, -- Sturdy Lunchbox
					[1725]   = 12, -- Large Knapsack
					[38145]  = 12, -- Deathweave Bag
					[3605]   = 12, -- Quiver of the Night Watch
					[8218]   = 12, -- Thick Leather Ammo Pouch
					[10051]  = 12, -- Red Mageweave Bag
					[3604]   = 12, -- Bandolier of the Night Watch
					[4497]   = 10, -- Heavy Brown Bag
					[202691] = 10, -- Henry's Handbag
					[4245]   = 10, -- Small Silk Pack
					[933]    = 10, -- Large Rucksack
					[3352]   = 10, -- Ooze-Covered Bag
					[932]    = 10, -- Fel Steed Saddlebags
					[1470]   = 10, -- Murloc Skin Bag
					[5576]   = 10, -- Large Brown Sack
					[5764]   = 10, -- Green Silk Pack
					[5765]   = 10, -- Black Silk Pack
					[857]    = 10, -- Large Red Sack
					[22244]  = 10, -- Box of Souls
					[1729]   = 10, -- Gunnysack of the Night Watch
					[7371]   = 10, -- Heavy Quiver
					[7372]   = 10, -- Heavy Leather Ammo Pouch
					[5575]   = 10, -- Large Green Sack
					[6446]   = 10, -- Snakeskin Bag
					[804]    = 10, -- Large Blue Sack
					[918]    = 10, -- Deviate Hide Pack
					[175239] = 10, -- Standard Issue Knapsack
					[157787] = 10, -- Large Red Sack
					[4240]   = 8, -- Woolen Bag
					[57251]  = 8, -- Collecting Bag
					[4241]   = 8, -- Green Woolen Bag
					[5763]   = 8, -- Red Woolen Bag
					[4498]   = 8, -- Brown Leather Satchel
					[56149]  = 8, -- Empty Town-In-A-Box
					[60242]  = 8, -- Kron's New Hunting Bag
					[1537]   = 8, -- Old Blanchy's Feed Pouch
					[5574]   = 8, -- White Leather Bag
					[3233]   = 8, -- Gnoll Hide Sack
					[5573]   = 8, -- Green Leather Bag
					[73242]  = 8, -- Master's Haversack
					[3574]   = 8, -- Hunting Ammo Sack
					[11362]  = 8, -- Medium Quiver
					[3343]   = 8, -- Captain Sanders' Booty Bag
					[2657]   = 8, -- Red Leather Bag
					[11363]  = 8, -- Medium Shot Pouch
					[22243]  = 8, -- Small Soul Pouch
					[60240]  = 8, -- Dream Carrier
					[60731]  = 8, -- Message Carrier
					[3573]   = 8, -- Hunting Quiver
					[11845]  = 8, -- Handmade Leather Bag
					[52039]  = 8, -- Shipwright's Bag
					[856]    = 8, -- Blue Leather Bag
					[23852]  = 8, -- Nolkai's Bag
					[57549]  = 8, -- Prospector's Bag
					[57791]  = 8, -- Headsman's Bag
					[57793]  = 8, -- Kodo Saddlebag
					[175240] = 8, -- Tattered Leather Bag
					[4496]   = 6, -- Small Brown Pouch
					[208016] = 6, -- Deviate Scale Pouch
					[5572]   = 6, -- Small Green Pouch
					[4238]   = 6, -- Linen Bag
					[5571]   = 6, -- Small Black Pouch
					[5441]   = 6, -- Small Shot Pouch
					[828]    = 6, -- Small Blue Pouch
					[2101]   = 6, -- Light Quiver
					[5439]   = 6, -- Small Quiver
					[805]    = 6, -- Small Red Pouch
					[73241]  = 6, -- Merchant's Satchel
					[174780] = 6, -- Emptied First Aid Kit
					[176398] = 6, -- Torgok's Reagent Pouch
					[5081]   = 6, -- Kodo Hide Bag
					[6756]   = 6, -- Jewelry Box
					[46753]  = 6, -- Melithar's Supply Bag
					[57542]  = 6, -- Coldridge Mountaineer's Pouch
					[2082]   = 6, -- Wizbang's Gunnysack
					[2102]   = 6, -- Small Ammo Pouch
					[57790]  = 6, -- Pumpkin Bag
					[60239]  = 6, -- Foul Bag
					[60260]  = 6, -- Sea Witch's Bag
					[5762]   = 6, -- Red Linen Bag
					[7278]   = 6, -- Light Leather Quiver
					[22571]  = 6, -- Courier's Bag
					[60241]  = 6, -- Dusty Bag
					[7279]   = 6, -- Small Leather Ammo Pouch
					[56148]  = 6, -- Bank Robber's Bag
					[4957]   = 6, -- Old Moneybag
					[52040]  = 6, -- Salvager's Bag
					[59053]  = 6, -- Airfield Courier Bag
					[57247]  = 6, -- Grape-Picking Sack
					[57792]  = 6, -- Bag of Thorns
					[23389]  = 4, -- Empty Draenei Supply Pouch
					[20474]  = 4, -- Sunstrider Book Satchel
					[56147]  = 4, -- Fatcandle Bag
					[22976]  = 4, -- Magister's Pouch
					[37606]  = 1, -- Penny Pouch
					[187407] = 1, -- Satchel of Security
				}

				level = bags[id] or 0
				if level > 0 then
					shouldShow = true
				end
			elseif level >= settings.minLevel
				and (quality ~= ITEM_QUALITY_POOR or not settings.ignoreJunk)
				and (loc ~= "" or not settings.equippableOnly)
				and (loc ~= "INVTYPE_NON_EQUIP_IGNORE" or not settings.equippableOnly)
				and (quality ~= ITEM_QUALITY_HEIRLOOM or not settings.ignoreHeirloom)
				and colorSchemes[settings.colorScheme] ~= nil
			then
				color = {colorSchemes[settings.colorScheme](level, quality, reqLevel, (loc ~= ""))}
				shouldShow = true
			end
		elseif linkType == "battlepet" then
			if settings.showBattlePetLevels then
				local _, petLevel, breedQuality = strsplit(":", linkOptions)
				level = petLevel
				shouldShow = true
			end
		end
	end
	-- Display Logic
	if shouldShow then
		if not text then
			text = CreateText(button)
		end
		if level then
			text:SetText(level)
		end
		if settings.colorScheme ~= "none" then
			if color and #color >= 3 then
				text:SetTextColor(unpack(color))
			else
				text:SetTextColor(1, 1, 1)
			end
		else
			text:SetTextColor(colorSchemes["none"]())
		end
		text:Show()
	else
		if text then text:Hide() end
	end
	updateCache[button] = link
end

function mod:UpdateButton_Classic(event, button)
	local settings = self.db.profile
	local link = button:GetItemLink()
	local text = texts[button]

	if link then
		local _, _, quality, _, reqLevel, _, _, _, loc = GetItemInfo(link)
		local item = Item:CreateFromBagAndSlot(button.bag, button.slot)
		local level = item and item:GetCurrentItemLevel() or 0
		if level >= settings.minLevel
			and (quality ~= LE_ITEM_QUALITY_POOR or not settings.ignoreJunk)
			and (loc ~= "" or not settings.equippableOnly)
			and colorSchemes[settings.colorScheme] ~= nil
		then
			if SyLevel then
				if settings.useSyLevel then
					if text then
						text:Hide()
					end
					SyLevel:CallFilters('Adibags', button, link)
					return
				else
					SyLevel:CallFilters('Adibags', button, nil)
				end
			end
			if not text then
				text = CreateText(button)
			end
			text:SetText(level)
			text:SetTextColor(colorSchemes[settings.colorScheme](level, quality, reqLevel, (loc ~= "")))
			return text:Show()
		end
	end
	if SyLevel then
		SyLevel:CallFilters('Adibags', button, nil)
	end
	if text then
		text:Hide()
	end
end

local function SetOptionAndUpdate(info, value)
	mod.db.profile[info[#info]] = value
	wipe(updateCache)
	for button, text in pairs(texts) do
		mod:UpdateButton(nil, button)
	end
end

function mod:GetOptions()
	return {
		useSyLevel = SyLevel and {
			name = L['Use SyLevel'],
			desc = L['Let SyLevel handle the the display.'],
			type = 'toggle',
			order = 5,
			set = SetOptionAndUpdate,
		} or nil,
		equippableOnly = {
			name = L['Only equippable items'],
			desc = L['Do not show level of items that cannot be equipped.'],
			type = 'toggle',
			order = 10,
			set = SetOptionAndUpdate,
		},
		colorScheme = {
			name = L['Color scheme'],
			desc = L['Which color scheme should be used to display the item level ?'],
			type = 'select',
			hidden = SyLevelBypass,
			values = {
				none     = L['None'],
				original = L['Same as InventoryItemLevels'],
				level    = L['Related to player level'],
			},
			order = 20,
			set = SetOptionAndUpdate,
		},
		minLevel = {
			name = L['Mininum level'],
			desc = L['Do not show levels under this threshold.'],
			type = 'range',
			min = 1,
			max = 1000,
			step = 1,
			bigStep = 10,
			order = 30,
			set = SetOptionAndUpdate,
		},
		ignoreJunk = {
			name = L['Ignore low quality items'],
			desc = L['Do not show level of poor quality items.'],
			type = 'toggle',
			order = 40,
			set = SetOptionAndUpdate,
		},
		ignoreHeirloom = {
			name = L['Ignore heirloom items'],
			desc = L['Do not show level of heirloom items.'],
			type = 'toggle',
			order = 50,
			set = SetOptionAndUpdate,
		},
		showBattlePetLevels = {
			name = L['Show battle pet levels'],
			desc = L['Shows the levels of caged battle pets.'],
			type = 'toggle',
			order = 60,
			set = SetOptionAndUpdate,
		},
	}, addon:GetOptionHandler(self)
end

-- Color scheme inspired from InventoryItemLevels
do
	local colors = {
		-- { upper bound, r, g, b }
		{  30, 0.55, 0.55, 0.55 }, -- gray
		{  54, 1.00, 0.00, 0.00 }, -- red
		{  72, 1.00, 0.70, 0.00 }, -- orange
		{ 140, 1.00, 1.00, 0.00 }, -- yellow
		{ 158, 0.00, 1.00, 0.00 }, -- green
		{ 188, 0.00, 1.00, 1.00 }, -- cyan
		{ 218, 0.00, 0.80, 1.00 }, -- blue
		{ 233, 1.00, 0.50, 1.00 }, -- purple,
		{ 273, 1.00, 0.75, 1.00 }, -- pink
		{ 999, 1.00, 1.00, 1.00 }, -- white
	}

	colorSchemes.original = function(level)
		for i, tuple in pairs(colors) do
			if level < tuple[1] then
				return unpack(tuple, 2, 4)
			end
		end
	end
end

local maxLevelRanges = {}
do
	if addon.isRetail then
		maxLevelRanges = {
			[50] = {  72, 140 }, -- Battle for Azeroth
			[60] = { 158, 233 }, -- Shadowlands
			[70] = { 252, 434 }, -- Dragonflight
		}
	else
		maxLevelRanges = {
			[60]  = {  66,  92 },
			[70]  = { 100, 164 },
			[80]  = { 187, 284 },
			[85]  = { 333, 416 },
			[90]  = { 450, 616 },
			[100] = { 615, 735 },
			[110] = { 805, 905 },
			[120] = { 310, 350 },
		}
	end
end

-- Color scheme based on player Level
do
	-- Color gradient function taken from my customized oUF
	local colorGradient
	do
		local function GetY(r, g, b)
			return 0.3 * r + 0.59 * g + 0.11 * b
		end

		local function RGBToHCY(r, g, b)
			local min, max = min(r, g, b), max(r, g, b)
			local chroma = max - min
			local hue
			if chroma > 0 then
				if r == max then
					hue = ((g - b) / chroma) % 6
				elseif g == max then
					hue = (b - r) / chroma + 2
				elseif b == max then
					hue = (r - g) / chroma + 4
				end
				hue = hue / 6
			end
			return hue, chroma, GetY(r, g, b)
		end

		local function HCYtoRGB(hue, chroma, luma)
			local r, g, b = 0, 0, 0
			if hue then
				local h2 = hue * 6
				local x = chroma * (1 - abs(h2 % 2 - 1))
				if h2 < 1 then
					r, g, b = chroma, x, 0
				elseif h2 < 2 then
					r, g, b = x, chroma, 0
				elseif h2 < 3 then
					r, g, b = 0, chroma, x
				elseif h2 < 4 then
					r, g, b = 0, x, chroma
				elseif h2 < 5 then
					r, g, b = x, 0, chroma
				else
					r, g, b = chroma, 0, x
				end
			end
			local m = luma - GetY(r, g, b)
			return r + m, g + m, b + m
		end

		colorGradient = function(a, b, ...)
			local perc
			if(b == 0) then
				perc = 0
			else
				perc = a / b
			end

			if perc >= 1 then
				local r, g, b = select(select('#', ...) - 2, ...)
				return r, g, b
			elseif perc <= 0 then
				local r, g, b = ...
				return r, g, b
			end

			local num = select('#', ...) / 3
			local segment, relperc = modf(perc*(num-1))
			local r1, g1, b1, r2, g2, b2 = select((segment*3)+1, ...)

			local h1, c1, y1 = RGBToHCY(r1, g1, b1)
			local h2, c2, y2 = RGBToHCY(r2, g2, b2)
			local c = c1 + (c2-c1) * relperc
			local	y = y1 + (y2-y1) * relperc
			if h1 and h2 then
				local dh = h2 - h1
				if dh < -0.5  then
					dh = dh + 1
				elseif dh > 0.5 then
					dh = dh - 1
				end
				return HCYtoRGB((h1 + dh * relperc) % 1, c, y)
			else
				return HCYtoRGB(h1 or h2, c, y)
			end

		end
	end

	local maxLevelColors = {}
	do
		local t = maxLevelColors
		t[1], t[2], t[3] = C_Item.GetItemQualityColor(2)
		t[4], t[5], t[6] = C_Item.GetItemQualityColor(3)
		t[7], t[8], t[9] = C_Item.GetItemQualityColor(4)
		t[10], t[11], t[12] = C_Item.GetItemQualityColor(5)
	end

	colorSchemes.level = function(level, quality, reqLevel, equipabble)
		if not equipabble then return 1, 1, 1 end
		local playerLevel = UnitLevel('player')
		if playerLevel == _G.MAX_PLAYER_LEVEL then
			-- Use the item level range for that level
			local minLevel, maxLevel = unpack(maxLevelRanges[playerLevel])
			if level < minLevel then
				local r, g, b = C_Item.GetItemQualityColor(0)
				return r, g, b
			else
				return colorGradient(level - minLevel, maxLevel - minLevel, unpack(maxLevelColors))
			end
		elseif reqLevel and reqLevel > 1 then
			-- Use the
			local delta, color = playerLevel - reqLevel
			if delta < 0 then
				color = QuestDifficultyColors.trivial
			elseif delta == 0 then
				color = QuestDifficultyColors.standard
			elseif delta == 1 then
				color = QuestDifficultyColors.difficult
			elseif delta == 2 then
				color = QuestDifficultyColors.verydifficult
			else
				color = QuestDifficultyColors.impossible
			end
			return color.r, color.g, color.b
		else
			-- Would this happen ?
			return 1, 1, 1
		end
	end
end
