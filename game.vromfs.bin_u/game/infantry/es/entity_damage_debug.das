options no_aot

require ecs
require ecs.ecs_template
require net
require DagorConsole
require %appGame.infantry.es.server_debug_common

[ecs_template]
struct projectile_hp_damage_debug
  projectileHpDamageDebug : Tag

[console_cmd(name="projectile.hp_damage_debug")]
def projectile_hp_damage_debug(v : int = -1)
  var isEnabled = false
  let wasEnabled = find_query() <| $ [es(REQUIRE=projectileHpDamageDebug)] (eid : EntityId)
    isEnabled = true
    if v != 1
      destroyEntity(eid)
      isEnabled = false
    return true
  if !wasEnabled && v != 0
    createEntity("projectile_hp_damage_debug")
    isEnabled = true
  if isEnabled
    console_print("on")
  else
    console_print("off")

[ecs_template]
struct human_hit_log_debug
  human_hit_log__level : int

let HUMAN_HIT_LOG_SERVER_LEVEL_SAME = -2

[console_cmd(name="human.hit_log", hint="<level> [server_level = level]: 0 off, 1 bullet hits, 2 also fragments, blast, melee, collision, bleeding. A client sets its own level and sends server_level to the server; server_level -1 leaves the server as it is. No argument prints the local level")]
def human_hit_log_cmd(level : int = -1; server_level : int = -2)
  var curLevel = 0
  let exists = find_query() <| $ [es] (var human_hit_log__level : int&)
    if level >= 0
      human_hit_log__level = level
    curLevel = human_hit_log__level
    return true
  if !exists && level > 0
    createEntity("human_hit_log_debug") <| $(var init : ComponentsInitializer)
      set(init, "human_hit_log__level", level)
    curLevel = level
  console_print("human.hit_log {curLevel}")
  if is_server() || level < 0
    return
  let serverLevel = server_level == HUMAN_HIT_LOG_SERVER_LEVEL_SAME ? level : server_level
  if serverLevel >= 0
    exec_server_cmd("human.hit_log {serverLevel}")
    console_print("server: human.hit_log {serverLevel} sent")
