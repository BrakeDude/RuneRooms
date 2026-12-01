-- Rewritten to use some logic from FoundHUDHelper and offset placement logic from Planetarium Chance
local HudStat = {}

local font = Font("font/luaminioutlined.fnt")

local RUNE_ROOM_ICON_ANM2 = "gfx/ui/rune_room_icon.anm2"
local HudSprite = Sprite(RUNE_ROOM_ICON_ANM2, true)
HudSprite.Color = Color(1, 1, 1, 0.5)
HudSprite.Scale = Vector(1.5, 1.5)
HudSprite:Stop(true)
HudSprite:SetFrame("Idle", 0)

local PreviousChance = 0
local CurrentChance = 0

local StatMaxDuration = 150

local StatColor = {
	Normal = KColor(1, 1, 1, 0.5),
	Positive = KColor(0, 1, 0, 0),
	Negative = KColor(1, 0, 0, 0),
}

local function InverseLerp(a, b, t)
	if (b - a) == 0 then
		b = b + 0.01
	end
	return (t - a) / (b - a)
end

local function FormatDifferenceString(diff)
	local s = string.format("%.1f%%", diff)
	if diff > 0 then
		s = "+" .. s
	end
	return s
end

local stats_change = {}

function HudStat:Update()
	if not RuneRooms.API:CanSpawnRuneRoom() then
		CurrentChance = 0
	else
		CurrentChance = RuneRooms.API:GetRoomSpawnChance() * 100
	end

	if CurrentChance ~= PreviousChance then
		if stats_change.lifespan ~= nil then
			if stats_change.previous == CurrentChance then -- vanilla behavior
				stats_change = {}
			else
				stats_change.difference = CurrentChance - stats_change.difference
				local a = stats_change.color.Alpha
				stats_change.color = stats_change.difference > 0 and StatColor.Positive or StatColor.Negative
				stats_change.color.Alpha = a
			end
		else
			local difference = CurrentChance - PreviousChance
			stats_change = {
				previous = PreviousChance,
				difference = difference,
				lifespan = 0,
				offsetX = 0,
				color = difference > 0 and StatColor.Positive or StatColor.Negative,
			}
		end
		PreviousChance = CurrentChance
	end

	if stats_change.lifespan ~= nil then
		if stats_change.lifespan >= 0 and stats_change.lifespan < StatMaxDuration then
			local alpha = 1
			stats_change.lifespan = stats_change.lifespan + 1
			if stats_change.lifespan < 15 then
				alpha = InverseLerp(0, 15, stats_change.lifespan)
				stats_change.offsetX = 30 + ((1 - alpha) ^ 2) * -20
			elseif stats_change.lifespan > StatMaxDuration - 30 then
				alpha = InverseLerp(StatMaxDuration, StatMaxDuration - 30, stats_change.lifespan)
			end
			stats_change.color.Alpha = alpha * 0.5
			if stats_change.lifespan >= StatMaxDuration then
				stats_change = {}
			end
		end
	end
end
RuneRooms:AddCallback(ModCallbacks.MC_POST_UPDATE, HudStat.Update)
RuneRooms:AddCallback(ModCallbacks.MC_PRE_GAME_EXIT, function()
	stats_change = {}
end)
RuneRooms:AddCallback(ModCallbacks.MC_POST_GAME_STARTED, function(isStarted)
	stats_change = {}
	HudHelper.PopulateHUDPlayers() -- Popuating HUD to avoid errors
	HudStat:Update()
end)

local hud_shifts = {
	coop = 0,
	esau = 0,
	duality = 0,
}

function HudStat:Render()
	if
		not (
			((RuneRooms:RoomsUnlocked() or RuneRooms.Helpers:IsDebugEnabled()) and not RuneRooms.Game:IsGreedMode())
			and RuneRooms:ShowIcon()
		)
	then
		return
	end

	local players = HudHelper.GetHUDPlayers()
	if #players == 0 then -- double check to avoid errors
		HudHelper.PopulateHUDPlayers()
		players = HudHelper.GetHUDPlayers()
		HudStat:Update()
	end

	local xOffset, yOffset = -2, 0

	-- Hud Helper does heavy lifting so only coop and duality shifts are needed
	hud_shifts.coop = #players > 1
	hud_shifts.duality = PlayerManager.AnyoneHasCollectible(CollectibleType.COLLECTIBLE_DUALITY)

	if hud_shifts.coop or hud_shifts.duality then
		yOffset = yOffset + 2
	end
	if RuneRooms.Game.Difficulty > 0 or RuneRooms.Game:AchievementUnlocksDisallowed() then
		yOffset = yOffset + 16
	end

	if Options.StatHUDPlanetarium and RuneRooms.PGD:Unlocked(Achievement.PLANETARIUMS) then
		yOffset = yOffset + 10
		-- Greed Chance compatibility
		if GreedChanceModForConfigMenu and not GreedChanceModForConfigMenu.storage.MCMLocationDown then
			if GreedChanceModForConfigMenu.storage.MCMCurrentChance then
				yOffset = yOffset + 12
			end
			if GreedChanceModForConfigMenu.storage.MCMNextChance then
				yOffset = yOffset + 12
			end
		end
	else -- I hate this offset shit
		yOffset = yOffset - 2
		if hud_shifts.coop then
			yOffset = yOffset - 1
		end
		if hud_shifts.duality then
			yOffset = yOffset + 1
		end
	end

	HudSprite.Offset.X, HudSprite.Offset.Y = xOffset, yOffset - 2

	local pos = HudHelper.RenderHUDIcon(HudSprite, HudHelper.IconType.STAT)
	if pos ~= nil then
		font:DrawString(
			string.format("%.1f%%", CurrentChance),
			pos.X + HudSprite.Offset.X + 18,
			pos.Y + HudSprite.Offset.Y + 3,
			StatColor.Normal
		)
		if stats_change.lifespan ~= nil then
			font:DrawString(
				FormatDifferenceString(stats_change.difference),
				pos.X + HudSprite.Offset.X + 18 + stats_change.offsetX,
				pos.Y + HudSprite.Offset.Y + 3,
				stats_change.color
			)
		end
	end
end

RuneRooms:AddCallback(ModCallbacks.MC_HUD_RENDER, HudStat.Render)
