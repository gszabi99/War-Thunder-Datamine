module expo_showcase shared public

require ecs
require ecs.common
require %appGame.wt_events
require %appGame.es.showroom_crowd_common

enum ExpoShowcaseState
  PLACING_MODELS
  PLACING_SHELLS
  PLACING_CROWD_POINTS
  READY

def private update_expo_showcase_state(var expo_showcase__state : int&; var expo_showcase__pendingEids : EidList&)
  if expo_showcase__state == int(ExpoShowcaseState.PLACING_SHELLS) && length(expo_showcase__pendingEids) == 0
    expo_showcase__state = int(ExpoShowcaseState.PLACING_CROWD_POINTS)
    create_crowd_points(expo_showcase__pendingEids)
  if expo_showcase__state == int(ExpoShowcaseState.PLACING_CROWD_POINTS) && length(expo_showcase__pendingEids) == 0
    expo_showcase__state = int(ExpoShowcaseState.READY)
    broadcastEventImmediate(EventExpoShowcaseReady())

def remove_missing_expo_entities(var pending_eids : EidList&) : bool
  var isRemoved = false
  var idx = length(pending_eids) - 1
  while idx >= 0
    if !doesEntityExist(pending_eids[idx])
      pending_eids |> erase(idx)
      isRemoved = true
    idx--
  return isRemoved

def update_expo_showcase_after_failed_load(var expo_showcase__state : int&; var expo_showcase__pendingEids : EidList&)
  if expo_showcase__state != int(ExpoShowcaseState.READY) && remove_missing_expo_entities(expo_showcase__pendingEids)
    update_expo_showcase_state(expo_showcase__state, expo_showcase__pendingEids)

def add_expo_showcase_pending(eid : EntityId)
  query() <| $ [es] (expo_showcase__state : int; var expo_showcase__pendingEids : EidList&)
    if expo_showcase__state != int(ExpoShowcaseState.READY)
      expo_showcase__pendingEids |> push(eid)

def remove_expo_showcase_pending(eid : EntityId)
  query() <| $ [es] (var expo_showcase__state : int&; var expo_showcase__pendingEids : EidList&)
    let idx = find_index(expo_showcase__pendingEids, eid)
    if idx >= 0
      expo_showcase__pendingEids |> erase(idx)
      update_expo_showcase_state(expo_showcase__state, expo_showcase__pendingEids)

def set_expo_showcase_models_placed()
  query() <| $ [es] (var expo_showcase__state : int&; var expo_showcase__pendingEids : EidList&)
    if expo_showcase__state == int(ExpoShowcaseState.PLACING_MODELS)
      expo_showcase__state = int(ExpoShowcaseState.PLACING_SHELLS)
      update_expo_showcase_state(expo_showcase__state, expo_showcase__pendingEids)
