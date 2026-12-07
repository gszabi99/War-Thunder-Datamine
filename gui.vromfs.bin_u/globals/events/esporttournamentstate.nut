from "%appGlobals/dargScreenModel.nut" import mkScreenModel
from "%sqstd/underscore.nut" import isEqual
from "%sqstd/frp.nut" import watchedTable2TableOfWatched


let { screen, setField, reset } = mkScreenModel("eSportTournament", @() {
  backSceneName = ""
  view = null
  timeText = null
  top = null
  action = null
  canLeave = false
  queueText = null
})

let eSportTournamentFields = freeze(watchedTable2TableOfWatched(screen))

function setESportTournamentField(name, value) {
  if (!isEqual(screen.get()[name], value))
    setField(name, value)
}

return freeze({
  eSportTournamentFields
  setESportTournamentField
  resetESportTournamentScreen = reset
})
