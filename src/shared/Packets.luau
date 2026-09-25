--!strict

local Packet = require(script.Parent.Packet)

local Packets = {
	Ping = Packet("Ping"):Response(Packet.NumberF64):RateLimit(5, 1),
	PlayerDataReady = Packet("PlayerDataReady"):RateLimit(1, 5),
	PlayerDataLoaded = Packet("PlayerDataLoaded", Packet.Any),
	PlayerDataChanged = Packet("PlayerDataChanged", Packet.String, Packet.Any),
}

return Packets
