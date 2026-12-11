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


[es(tag=render, before=update_human_mm_tags_es, after=wait_motion_matching_job_es)]
def civil_visitor_idle_tags_update_es(evt : ParallelUpdateFrameDelayed;
                                      civil_visitor__idleVariant : int;
                                      civil_visitor__idleTagPrefix : string;
                                      var civil_visitor__tagIdleVariant : int&;
                                      var motion_matching__controller : MotionMatchingController)
  if motion_matching__controller.dataBase == null
    return 
  if civil_visitor__tagIdleVariant == civil_visitor__idleVariant
    return
  if civil_visitor__tagIdleVariant > 0
    remove_tag(motion_matching__controller, "{civil_visitor__idleTagPrefix}{civil_visitor__tagIdleVariant}")
  civil_visitor__tagIdleVariant = civil_visitor__idleVariant
  if civil_visitor__idleVariant > 0
    set_tag(motion_matching__controller, "museum_idle", true)
    set_tag(motion_matching__controller, "{civil_visitor__idleTagPrefix}{civil_visitor__idleVariant}", true)
  else
    
    set_tag(motion_matching__controller, "museum_idle", false)
