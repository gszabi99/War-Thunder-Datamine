from "%rGui/missionState.nut" import localTeam
from "%rGui/hud/scoreboard/hudElemsPkg.nut" import mkConfrontationScore
from "%rGui/hud/capZones/capZonesState.nut" import startPollingZonesState, stopPollingZonesState,
  scoreCountByTeam
from "%rGui/hud/state/confrontation_es.nut" import isConfrontation
from "%rGui/respawnWndState.nut" import isInRespawnWnd

let confrontationScore = @() {
  watch = isInRespawnWnd
  children = isInRespawnWnd.get() ? null
    : mkConfrontationScore(scoreCountByTeam, localTeam)
  onAttach = @() startPollingZonesState()
  onDetach = @() stopPollingZonesState()
}

function mkConfrontationScorePlace(params = {}) {
  let { placement = null, watch = [] } = params
  let placeWatch = [isConfrontation].extend(watch)
  return function() {
    let res = { watch = placeWatch }
    if (!isConfrontation.get())
      return res
    return res.__update(placement?() ?? {}, { children = confrontationScore })
  }
}

return freeze({ mkConfrontationScorePlace })
