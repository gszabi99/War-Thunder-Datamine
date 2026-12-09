require ecs
require WTInput
require %game.input.input_events

require %appGame.wt_events

[es(tag=input, REQUIRE=controlledHero)]
def human_inventory_input_medkit_terminated_es(evt : EventOnKeyUp;
                                               eid : EntityId;
                                               heal__continuousInput : bool)
  if int(evt.eventId) == int(ShortcutEventId.ID_HUMAN_USE_MEDKIT) && heal__continuousInput
    static_if typeinfo(has_field<holdUseMedkitForHuman> type<JoystickParams>)
      let joyParams = get_current_joy_param()
      if joyParams != null && !joyParams.holdUseMedkitForHuman
        return
    sendEvent(eid, CmdMedkitUseCancel())






