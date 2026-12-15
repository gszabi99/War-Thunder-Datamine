module remove_rendinst_in_area_common shared public

require Mission
require DagorDataBlock


def remove_rendinst_in_areas(areas : array<string>)
  using() <| $(var blk : DataBlock)
    add(blk, "target_type", "permanent_rendinst")
    for areaName in areas
      add(blk, "area", areaName)
    call_mission_action("missionDestroyArea", blk)
