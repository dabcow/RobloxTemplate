--!strict

local Packet = require(script.Parent.Packet)

local Packets = {
	PlayerDataReady = Packet("PlayerDataReady"):RateLimit(1, 5),
	PlayerDataLoaded = Packet("PlayerDataLoaded", Packet.Any),
	PlayerDataChanged = Packet("PlayerDataChanged", Packet.String, Packet.Any),
}

return Packets
