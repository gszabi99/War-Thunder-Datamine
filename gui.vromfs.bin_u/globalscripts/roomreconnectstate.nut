from "%sqstd/globalState.nut" import hardPersistWatched
from "%sqstd/uint64Id.nut" import normalizeLegacyUint64Id

let reconnectData = hardPersistWatched("session.reconnectData", null)
let rejectedRoomsIds = hardPersistWatched("session.rejectedRoomsIds", [])
let saved = reconnectData.get()
let roomId = normalizeLegacyUint64Id(saved?.roomId)
if (roomId != saved?.roomId)
  reconnectData.set({ ...saved, roomId })
let rejected = rejectedRoomsIds.get()
if (rejected.findindex(@(id) id != normalizeLegacyUint64Id(id)) != null)
  rejectedRoomsIds.set(rejected.map(normalizeLegacyUint64Id))

return { reconnectData, rejectedRoomsIds }
