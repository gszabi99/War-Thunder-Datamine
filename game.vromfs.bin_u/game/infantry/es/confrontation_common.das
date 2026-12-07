module confrontation_common shared

require ecs

def is_confrontation_mode() : bool
  return find_query() <| $ [es(REQUIRE=supplyBase)] () => true
