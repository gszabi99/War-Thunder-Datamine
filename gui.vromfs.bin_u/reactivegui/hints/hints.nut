import "%rGui/hints/hintTags.nut" as hintTags
from "eventbus" import eventbus_subscribe, eventbus_send
from "%rGui/globals/ui_library.nut" import *






let hintsCache = {} 
let hintRequests = {} 
let pendingRequests = {} 
let mountedHints = {} 

function sendRequest(request) {
  pendingRequests[request.key] <- request
  eventbus_send("hints.requestConfig", request)
}

function addCacheEntry(request, cfgWatched) {
  hintsCache[request.key] <- cfgWatched
  hintRequests[request.key] <- request
  sendRequest(request)
  return cfgWatched
}

function onHintAttach(request, cfgWatched) {
  let { key } = request
  mountedHints[key] <- (mountedHints?[key] ?? 0) + 1
  
  if (key not in hintsCache)
    addCacheEntry(request, cfgWatched)
}

function onHintDetach(key) {
  let count = (mountedHints?[key] ?? 1) - 1
  if (count > 0) {
    mountedHints[key] = count
    return
  }
  foreach (list in [mountedHints, hintsCache, hintRequests, pendingRequests])
    list.$rawdelete(key)
}

eventbus_subscribe("hints.configResponse", function(msg) {
  pendingRequests.$rawdelete(msg.key)
  let cfg = hintsCache?[msg.key]
  if (cfg != null)
    cfg.set({ rows = msg.rows })
})



eventbus_subscribe("hints.providerReady", function(_) {
  foreach (req in pendingRequests)
    eventbus_send("hints.requestConfig", req)
})

local function mkHintComponent(request, cfgWatched, override, addChildren) {
  let { onAttach = null } = override
  let sliceOverride = onAttach == null ? override : override.filter(@(_, field) field != "onAttach")
  
  let { key } = request
  let onHintElemAttach = @() onHintAttach(request, cfgWatched)
  let onHintElemDetach = @() onHintDetach(key)
  return function() {
    let rows = cfgWatched.get()?.rows ?? []
    let children = rows.map(@(hint) hintTags(hint.slices, sliceOverride, addChildren))
      .filter(@(hint) hint != null)
    
    
    return {
      key
      watch = cfgWatched
      onAttach = onHintElemAttach
      onDetach = onHintElemDetach
      children = children.len() == 0 ? override?.fallback : {
        flow = FLOW_VERTICAL
        valign = ALIGN_CENTER
        halign = override?.halign ?? ALIGN_CENTER
        children
        onAttach
      }
    }
  }
}

function getHintContent(hintString, override = {}, addChildren = []) {
  
  
  
  
  let skipDeviceIds = (override?.skipDeviceIds ?? {}).keys().sort()
  let mouseAimMode = override?.mouseAimHelpersMode
  let isWrapInRowAllowed = override?.wrapWidth != null
  let showShortcutsNameIfNotAssign = override?.showShortcutsNameIfNotAssign ?? false
  
  
  let flags = $"{isWrapInRowAllowed ? "w" : ""}{showShortcutsNameIfNotAssign ? "n" : ""}"
  let cacheString = skipDeviceIds.reduce(@(res, id) $"{res};{id}",
    $"{flags}{mouseAimMode == null ? "" : $"m{mouseAimMode}:"}{hintString.len()}:{hintString}")
  
  let request = hintRequests?[cacheString] ?? { key = cacheString, text = hintString, skipDeviceIds,
    showKeyBoardShortcutsForMouseAim = mouseAimMode != null, isWrapInRowAllowed, showShortcutsNameIfNotAssign }
  let cfgWatched = hintsCache?[cacheString] ?? addCacheEntry(request, Watched(null))
  return mkHintComponent(request, cfgWatched, override, addChildren)
}


function refreshHints(_) {
  pendingRequests.__update(hintRequests)
  foreach (req in hintRequests)
    eventbus_send("hints.requestConfig", req)
}

eventbus_subscribe("controlsChanged", refreshHints)

eventbus_subscribe("recalculateTeamColors", refreshHints)

return getHintContent
