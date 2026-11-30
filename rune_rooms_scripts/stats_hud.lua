local HudStat = {}

local font = Font("font/luaminioutlined.fnt")

local HudSprite = Sprite("gfx/ui/hudstats2.anm2", true)
HudSprite.Color = Color(1, 1, 1, 0.5)
--HudSprite.Offset = Vector(-8, -8)
HudSprite:Stop(true)
HudSprite:SetFrame("Idle", 8)

local initialOffest = Vector(0, 0)
local previousChance = 0
local currentChance = 0

local statMaxDuration = 150

local statColor = {
	Normal = KColor(1, 1, 1, 0.5),
	Positive = KColor(0, 1, 0, 0),
	Negative = KColor(1, 0, 0, 0),
}

--[[local element = FoundHUDHelper:Register(RuneRooms, HudSprite, -10)
element.Sprite:Stop(true)
element.Sprite:SetFrame("Idle", 8)


function HudStat:OldRender()
	element.Visible = (
		(RuneRooms:RoomsUnlocked() or RuneRooms.Helpers:IsDebugEnabled()) and not RuneRooms.Game:IsGreedMode()
	) and RuneRooms:ShowIcon()

	local currentChance = RuneRooms.API:GetRoomSpawnChance() * 100

	if not RuneRooms.API:CanSpawnRuneRoom() then
		currentChance = 0
	end
	element.PrimaryText = FoundHUDHelper:GetFormattedPercentage(currentChance)
	previousChance = previousChance or currentChance

	if previousChance ~= currentChance then
		local diff = currentChance - previousChance
		local color = diff > 0 and FoundHUDHelper.COLOR_STAT_CHANGE_POSITIVE
			or FoundHUDHelper.COLOR_STAT_CHANGE_NEGATIVE
		local index = FoundHUDHelper:GetIndex(element)
		FoundHUDHelper:DisplayStatChange(index, FoundHUDHelper:GetFormattedPercentage(diff, true), color)
		previousChance = currentChance
	end
end]]

local function Lerp(a, b, t)
	return a + (b - a) * t
end

local function FormatDifferenceString(diff)
	local s = string.format("%.1f%%", diff)
	if diff > 0 then
		s = "+" .. s
	end
	return s
end

local stats_change = {}

function HudStat:UpdateChance(isStarted)
	if not RuneRooms.API:CanSpawnRuneRoom() then
		currentChance = 0
	else
		currentChance = RuneRooms.API:GetRoomSpawnChance() * 100
	end

	if currentChance ~= previousChance then
		if stats_change.lifespan ~= nil then
			if stats_change.previous == currentChance then
				stats_change = {}
			else
				stats_change.difference = currentChance - stats_change.difference
				local a = stats_change.color.Alpha
				stats_change.color = stats_change.difference > 0 and statColor.Positive or statColor.Negative
				stats_change.color.Alpha = a
			end
		else
			local difference = currentChance - previousChance
			stats_change = {
				previousChance = previousChance,
				difference = difference,
				lifespan = 0,
				offset = Vector(16, 0),
				color = difference > 0 and statColor.Positive or statColor.Negative,
			}
		end
		previousChance = currentChance
	end

	if stats_change.lifespan ~= nil then
		if stats_change.lifespan >= 0 and stats_change.lifespan < statMaxDuration then
			stats_change.lifespan = stats_change.lifespan + 1
			if stats_change.lifespan < 30 then
				stats_change.color.Alpha = Lerp(stats_change.color.Alpha, 0.5, 0.0155 * stats_change.lifespan)
				stats_change.offset.X = Lerp(stats_change.offset.X, 30, 0.032 * stats_change.lifespan)
			elseif stats_change.lifespan > statMaxDuration - 30 then
				stats_change.color.Alpha =
					Lerp(stats_change.color.Alpha, 0, 0.005 * (stats_change.lifespan - (statMaxDuration - 30)))
			end
			if stats_change.lifespan >= statMaxDuration then
				stats_change = {}
			end
		end
	end
end
RuneRooms:AddCallback(ModCallbacks.MC_POST_UPDATE, HudStat.UpdateChance)
RuneRooms:AddCallback(ModCallbacks.MC_POST_GAME_STARTED, function(isStarted)
	stats_change = {}
	HudStat:UpdateChance()
end)

local hud_shifts = {
	bombs = 0,
	poops = 0,
	bethany_red = 0,
	bethany_blue = 0,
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
	if #players == 0 then
		HudHelper.PopulateHUDPlayers()
	end
	local xOffset, yOffset = 0, 0

	if not PlayerManager.AnyoneIsPlayerType(PlayerType.PLAYER_BLUEBABY_B) then
		hud_shifts.bombs = 1
	else
		hud_shifts.poops = 1
		for i, player in ipairs(players) do
			if player:GetPlayerType() ~= PlayerType.PLAYER_BLUEBABY_B then
				hud_shifts.bombs = 1
				break
			end
		end
	end
	hud_shifts.esau = players[1]:GetPlayerType() == PlayerType.PLAYER_JACOB
	hud_shifts.coop = not hud_shifts.esau and #players > 1
	hud_shifts.bethany_blue = PlayerManager.AnyoneIsPlayerType(PlayerType.PLAYER_BETHANY) and 1 or 0
	hud_shifts.bethany_red = PlayerManager.AnyoneIsPlayerType(PlayerType.PLAYER_BETHANY_B) and 1 or 0
	hud_shifts.duality = PlayerManager.AnyoneHasCollectible(CollectibleType.COLLECTIBLE_DUALITY)

	local shifts = hud_shifts.bombs + hud_shifts.poops + hud_shifts.bethany_blue + hud_shifts.bethany_red - 1
	yOffset = 11 * shifts - 1

	if hud_shifts.esau then
		yOffset = yOffset + 30
	elseif hud_shifts.coop then
		yOffset = yOffset + 16
		if hud_shifts.duality then
			yOffset = yOffset - 2
		end
	end
	if hud_shifts.duality then
		yOffset = yOffset - 12
	end

	if RuneRooms.Game.Difficulty > 0 or RuneRooms.Game:AchievementUnlocksDisallowed() then
		yOffset = 16
	end
	
	if Options.StatHUDPlanetarium and RuneRooms.PGD:Unlocked(Achievement.PLANETARIUMS) then
		initialOffest.Y = 10
	else
		initialOffest.Y = -2
	end

	HudSprite.Offset.X, HudSprite.Offset.Y = initialOffest.X + xOffset, initialOffest.Y + yOffset

	local pos = HudHelper.RenderHUDIcon(HudSprite, HudHelper.IconType.STAT)
	if pos ~= nil then
		font:DrawString(
			string.format("%.1f%%", currentChance),
			pos.X + HudSprite.Offset.X + 16,
			pos.Y + HudSprite.Offset.Y + 1,
			statColor.Normal
		)
		if stats_change.lifespan ~= nil then
			font:DrawString(
				FormatDifferenceString(stats_change.difference),
				pos.X + HudSprite.Offset.X + 16 + stats_change.offset.X,
				pos.Y + HudSprite.Offset.Y + 1 + stats_change.offset.Y,
				stats_change.color
			)
		end
	end
end

RuneRooms:AddCallback(ModCallbacks.MC_HUD_RENDER, HudStat.Render)
