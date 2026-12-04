module entity_damage_common shared
require ecs

[event(unicast, routing=ROUTING_CLIENT_TO_SERVER)]
struct EventNotifyServerOnHitEntity
  offender : EntityId
  gunEid : EntityId
  projPropsId : uint
  pos : float3
  dir : float3
  collNodeId : int
  vel : float3
  distance : float
  piercingShift : float
  startPos : float3
  startVel : float3
  atTime : float
