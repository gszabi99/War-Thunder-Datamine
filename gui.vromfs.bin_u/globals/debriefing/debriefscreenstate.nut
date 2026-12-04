from "%sqstd/underscore.nut" import isEqual
from "%appGlobals/dargScreenModel.nut" import mkScreenModel

enum AwardGroupId {
  challenges = "awards_list_challenges"
  unlocks = "awards_list_unlocks"
  streaks = "awards_list_streaks"
}

let mkFields = @() {
  header = null
  isDone = false
  canShowAwardTooltips = false
  tab = null
  tabs = null
  totals = null
  premiumTeaser = null
  totalsMeasure = null
  info = null
  bonus = null
  footer = null
  nav = null
  rowIds = []
  scrollTarget = null
  my_place = null
  leaderboard_changes = null
  premium_award = null
  no_awards = null
  my_awards = null
  hasChallenges = false
  gifts = null
  extraction_resources = null
  wager = null
  pve_reward = null
  pve_progress = null
  modifications = null
  research_units = null
  players_stats = null
  battle_log = null
  chat_history = null
  awards_list = null
  battle_tasks_list = null
  ww_casualties = null
}

let { screen, items, itemW, setField, setItem, reset } = mkScreenModel("debrief", mkFields)
local owner = null

let ownsDebriefScreen = @(token) token != null && owner == token

function claimDebriefScreen(token) {
  owner = token
  reset()
}

function setDebriefField(token, field, value) {
  if (ownsDebriefScreen(token) && !isEqual(screen.get()?[field], value))
    setField(field, value)
}

function setDebriefItem(token, id, field, value) {
  if (ownsDebriefScreen(token))
    setItem(id, field, value)
}

function clearDebriefScreen(token) {
  if (!ownsDebriefScreen(token))
    return false
  owner = null
  reset()
  return true
}

return freeze({
  AwardGroupId
  debriefScreen = screen
  debriefItems = items
  debriefItemW = itemW
  claimDebriefScreen
  ownsDebriefScreen
  setDebriefField
  setDebriefItem
  clearDebriefScreen
})
