from "frp" import Watched
from "%sqstd/string.nut" import startsWith

const autosaveReplayPrefix = "#"

function isValidReplayName(name) {
  if ((name ?? "") == "" || startsWith(name, autosaveReplayPrefix))
    return false
  foreach (c in "\\|/<>:?*\"")
    if (name.indexof(c.tochar()) != null)
      return false
  return true
}

return freeze({
  replayName = Watched("")
  replayNameTitle = Watched("")
  autosaveReplayPrefix
  isValidReplayName
})
