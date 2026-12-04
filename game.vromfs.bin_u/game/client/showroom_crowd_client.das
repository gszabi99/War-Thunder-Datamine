require ecs
require ecs.safe
require ecs.common
require MotionMatching
require %gameLibs.anim.motionMatching.das.tags_common
require %game.events

[es(tag=render, on_appear, REQUIRE=civilVisitorPaintableWear, before=dynamic_sheen_camo_override_params_es)]
def civil_visitor_wear_paint_es(evt : Event;
                                item__ownerEid : EntityId;
                                item__equipToSlots : Array;
                                var camouflage_override : Array)
  query(item__ownerEid) <| $ [es] (civil_visitor__wearPaints : Object)
    for slotIt in item__equipToSlots
      let paint = civil_visitor__wearPaints[get_string(slotIt, "")] ?as Object
      if paint != null
        camouflage_override |> push(*paint)
        return


[es(tag=gameClient, before=update_human_mm_tags_es, after=wait_motion_matching_job_es, REQUIRE=civil_visitor)]
def civil_visitor_idle_tags_update_es(evt : ParallelUpdateFrameDelayed;
                                      civil_visitor__idleTag : string;
                                      var civil_visitor__tagIdleTag : das_string&;
                                      var civil_visitor__tagApplied : bool&;
                                      var motion_matching__controller : MotionMatchingController)
  if motion_matching__controller.dataBase == null
    return 
  if civil_visitor__tagApplied && civil_visitor__tagIdleTag == civil_visitor__idleTag
    return
  if civil_visitor__tagIdleTag != ""
    remove_tag(motion_matching__controller, string(civil_visitor__tagIdleTag))
  civil_visitor__tagIdleTag := civil_visitor__idleTag
  civil_visitor__tagApplied = true
  if civil_visitor__idleTag != ""
    set_tag(motion_matching__controller, "museum_idle", true)
    set_tag(motion_matching__controller, civil_visitor__idleTag, true)
  else
    
    set_tag(motion_matching__controller, "museum_idle", false)
