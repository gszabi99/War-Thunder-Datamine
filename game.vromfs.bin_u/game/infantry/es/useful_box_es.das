require ecs
require net
require %appGame.infantry.es.action_common
require app
require %appGame.wt_events
require %appGame.infantry.es.team_common
require %appGame.infantry.es.confrontation_common
require PropsManager
require ecs.common
require MPlayer


[es(tag=server, on_appear, REQUIRE_NOT=discardedItem)]
def init_useful_box_refill_count_es(evt : Event; useful_box__maxUseCount : int; var useful_box__useCount : int&)
  useful_box__useCount = useful_box__maxUseCount

[es(tag=server, REQUIRE_NOT=discardedItem)]
def useful_box_use_request_es(evt : CmdUse;
                              eid : EntityId;
                              useful_box__useCount : int;
                              team : int;
                              useful_box__cooldown : float;
                              useful_box__nextUseAtTimes : FloatList;
                              useful_box__requesters : EidList;
                              useful_box__anyTeam : Tag const?;
                              paid_box__price : int = -1)
  let requester = evt.requesterEid
  if !requester || useful_box__useCount <= 0
    return
  if useful_box__cooldown > 0.f
    let time = get_sync_time()
    let findIndex = useful_box__requesters |> find_index(requester)
    if findIndex >= 0 && findIndex < length(useful_box__nextUseAtTimes)
      let nextUseAtTime = useful_box__nextUseAtTimes[findIndex]
      if time < nextUseAtTime
        return

  let ownedByTeam = team
  var isValidTeam = false
  var canPay = true
  query(requester) <| $ [es] (team : int; possessedByPlr : EntityId = INVALID_ENTITY_ID)
    isValidTeam = useful_box__anyTeam != null || is_teams_friendly(team, ownedByTeam)
    if paid_box__price > 0
      static_if typeinfo(builtin_function_exists @@ < (arg0 : MPlayer&; arg1 : int) : bool > can_spend_player_spawn_score)
        let player = player_get_by_eid(possessedByPlr)
        canPay = player != null && can_spend_player_spawn_score(*player, paid_box__price)

  if !isValidTeam
    send_net_event(requester, CmdHeroLogEvent(event = "enemy_crate", text = "resupply/enemy_crate"))
    return

  if !canPay
    send_net_event(requester, CmdHeroLogEvent(event = "not_enough_score", text = "supply/not_enough_score"))
    return

  sendEvent(eid, CmdUseUsefulBox(requesterEid = requester))

[es(tag=server)]
def useful_box_use_finish_es(evt : CmdUseUsefulBox;
                             eid : EntityId;
                             useful_box__cooldown : float;
                             var useful_box__nextUseAtTimes : FloatList&;
                             var useful_box__requesters : EidList&;
                             var useful_box__requiredUseCount : int&;
                             var useful_box__useCount : int&;
                             var useful_box__successUse : bool&;
                             paid_box__price : int = -1)
  if !useful_box__successUse
    return
  let requester = evt.requesterEid
  if paid_box__price > 0
    query(requester) <| $ [es] (possessedByPlr : EntityId)
      var player = player_get_by_eid(possessedByPlr)
      if player != null
        spend_player_spawn_score(*player, paid_box__price)
  useful_box__useCount -= useful_box__requiredUseCount
  useful_box__requiredUseCount = 0
  useful_box__successUse = false
  if useful_box__cooldown > 0.f
    let timesLength = length(useful_box__nextUseAtTimes)
    let curTime = get_sync_time()
    for i in range(timesLength)
      let curIdx = timesLength - i - 1
      if curIdx >= 0 && curIdx < length(useful_box__requesters) && useful_box__nextUseAtTimes[curIdx ] <= curTime
        useful_box__requesters |> erase(curIdx)
        useful_box__nextUseAtTimes |> erase(curIdx)
    useful_box__requesters |> push(requester)
    useful_box__nextUseAtTimes |> push(curTime + useful_box__cooldown)
  send_net_event(evt.requesterEid, CmdUsefulBoxCompleteUse())
  sendEvent(eid, EventOnUsefulBoxSuccessfulUse(requester = evt.requesterEid))

[es(tag=server, REQUIRE=medBox)]
def resupply_box_use_reward_es(evt : EventOnUsefulBoxSuccessfulUse;
                               buildByPlayer : EntityId;
                               team aka box_team : int)
  if buildByPlayer == INVALID_ENTITY_ID || !is_confrontation_mode()
    return
  query(evt.requester) <| $ [es] (possessedByPlr : EntityId; team : int)
    if possessedByPlr == INVALID_ENTITY_ID || possessedByPlr == buildByPlayer || !is_teams_friendly(team, box_team)
      return
    let owner = player_get_by_eid(buildByPlayer)
    if owner != null
      award_resupply_box_use(*owner)

[es(tag=server)]
def resupply_box_placement_reward_es(evt : CmdFinishPlacePlaceableItem; possessedByPlr : EntityId)
  if possessedByPlr == INVALID_ENTITY_ID || !has(evt.itemEid, "medBox") || !is_confrontation_mode()
    return
  let player = player_get_by_eid(possessedByPlr)
  if player != null
    award_resupply_box_placement(*player)

[es(tag=gameClient, track=useful_box__useCount)]
def destroy_markers_for_empty_box(evt : Event; useful_box__useCount : int; var minimap__visibleForAll : bool&)
  if useful_box__useCount <= 0
    minimap__visibleForAll = false

[es(tag=gameClient, track=useful_box__useCount)]
def apply_amimvars_for_empty_box_es(evt : Event; eid : EntityId; useful_box__useCount : int)
  if useful_box__useCount <= 0
    sendEvent(eid, EventApplyCustomAnimcharVars())

[es(tag=gameClient, on_event=CmdUsefulBoxCompleteUse, REQUIRE=human)]
def useful_box_play_complete_animation_es(evt : Event; eid : EntityId)
  run_action(eid, "pickup")

[es(tag=server, track=useful_box__useCount, REQUIRE=useful_box__destroyEmpty)]
def destroy_useful_box_on_no_uses_left(evt : Event;
                                       eid : EntityId;
                                       useful_box__useCount : int)
  if useful_box__useCount <= 0
    destroyEntity(eid)
