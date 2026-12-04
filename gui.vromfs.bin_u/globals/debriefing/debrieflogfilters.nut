enum BATTLE_LOG_FILTER {
  HERO      = 0x0001
  SQUADMATE = 0x0002
  ALLY      = 0x0004
  ENEMY     = 0x0008
  OTHER     = 0x0010

  SQUAD     = 0x0003
  ALL       = 0x001F
}


const DEBRIEF_LOG_FILTERS = [
  { id = BATTLE_LOG_FILTER.ALL, title = "chat/all" }
  { id = BATTLE_LOG_FILTER.SQUAD, title = "chat/squad" }
  { id = BATTLE_LOG_FILTER.HERO, title = "debriefing/battle_log/filter/local_player" }
]

return freeze({
  BATTLE_LOG_FILTER
  getDebriefLogFilters = @[pure] () DEBRIEF_LOG_FILTERS
})
