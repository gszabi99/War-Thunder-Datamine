require ecs
require DngWeapon


[es(tag=server, on_disappear)]
def human_weap_destroy_es(evt : Event;
                          var human_weap__gunEids : EidList&;
                          var human_weap__gunMods : Array&)
  for i in iter_range(human_weap__gunEids)
    destroyEntity(human_weap__gunEids[i])
    human_weap__gunEids[i] = INVALID_ENTITY_ID
  for i in iter_range(human_weap__gunMods)
    var gunModEids = getRW_ecs_EidList(human_weap__gunMods[i])
    for gunMod in *gunModEids
      destroyEntity(gunMod)
    clear(*gunModEids)


[es(tag=server, on_disappear)]
def destroy_ammo_holder_in_real_gun_es(evt : Event; gun__ammoHolderEid : EntityId)
  if gun__ammoHolderEid != INVALID_ENTITY_ID
    destroyEntity(gun__ammoHolderEid)


[es(tag=server, on_disappear, REQUIRE=item__weapTemplate)]
def destroy_ammo_holder_on_ground_es(evt : Event; var customProps : Object)
  human_gun_custom_props_cleanup(customProps)
