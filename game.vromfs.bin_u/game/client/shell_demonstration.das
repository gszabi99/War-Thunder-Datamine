require ecs
require ecs.safe
require ecs.extra_set
require %game.unit.unit_events
require DagorDataBlock
require Unit
require Mission
require DagorMath
require math
require math.base
require strings
require Weapon
require WTDamageModel
require WTHangar
require level
require %appGame.shell_demonstration_common
require %appGame.wt_events
require %appGame.expo_showcase
require GuiOptions
require WTBallistics
require app

struct ShellParam
  name : string
  bulletName : string
  bulletType : string
  prio : int
  mass : float
  caliber : float
  len : float
  blkName : string
  presetName : string
  unitName : string
  customCart : string
  hideNodes : array<string>
  roll : float
  offset : float3
  scale : float = 1.
  vertical : bool = false
  animChar : string
  penetration : float = 0.
  bullets : int = 1

let maxCnt = 14
let maxBulletCnt = 8
let maxShellCntExpo = 4

let minimalCaliber = 0.019
let maxShotFreq = 50.

let targetsRotation = 0. * DEG_TO_RAD
let tankBulletRotation = -90. * DEG_TO_RAD
let tankTargetMinGap = 0.5

def get_prio_by_trigger(trigger_no : int)
  if trigger_no == int(WeaponTriggerType.AGM_TRIGGER)
    return 5
  if trigger_no == int(WeaponTriggerType.GUIDED_BOMBS_TRIGGER)
    return 4
  if trigger_no == int(WeaponTriggerType.BOMBS_TRIGGER)
    return 3
  if trigger_no == int(WeaponTriggerType.ROCKETS_TRIGGER)
    return 2
  if trigger_no == int(WeaponTriggerType.TORPEDOES_TRIGGER)
    return 1
  return 0

def get_aam_priotity(rocket_blk : DataBlock&)
  let guidanceType = rocket_blk |> datablock_getStr("guidanceType", "")
  if guidanceType == "radar"
    let guidanceBlk = rocket_blk |> datablock_get_block_by_name("guidance")
    if guidanceBlk != null
      let seekerBlk = *guidanceBlk |> datablock_get_block_by_name("radarSeeker")
      if seekerBlk != null
        let active = *seekerBlk |> datablock_getBool("active", true)
        let semiActive = *seekerBlk |> datablock_getBool("semiActive", !(*seekerBlk |> datablock_getBool("active", false)))
        return (active && !semiActive) ? 3 : 2
  return 1

def check_same_shell(var list : array<ShellParam>&; check_name : string; bullet_name : string = "")
  return find_index_if(list) <| $(p) : bool
    if bullet_name != "" && p.bulletName != ""
      return p.bulletName == bullet_name;
    return p.name == check_name;

def check_broken_cap(blk : DataBlock&; var hide_nodes : array<string>&)
  let brCapBlk = blk |> datablock_get_block_by_name("brokenCaps")
  if brCapBlk != null
    for bc_i in 0u..brCapBlk.paramCount
      hide_nodes.push(clone_string(*brCapBlk |> datablock_getStr(int(bc_i))))

def check_container(container_blk : DataBlock&; var weapon_blk_name : string&; var ground_weapon : array<ShellParam>&; trigger_no : int; preset_name : string)
  let childBlkName = container_blk |> datablock_getStr("blk", "")
  weapon_blk_name = clone_string(childBlkName)
  if trigger_no == int(WeaponTriggerType.ROCKETS_TRIGGER) || trigger_no == int(WeaponTriggerType.AGM_TRIGGER)
    let containerMesh = container_blk |> datablock_getStr("mesh", "")
    if childBlkName != ""
      var res = false
      using() <| $(var nextBlk : DataBlock)
        datablock_load(nextBlk, clone_string(childBlkName))
        if nextBlk |> datablock_getBool("container", false)
          res = check_container(nextBlk, weapon_blk_name, ground_weapon, trigger_no, preset_name)
        else
          if containerMesh != "" && container_blk |> datablock_param_exists("dragCx", -1) && !container_blk |> datablock_getBool("dontDemonstrate", false)
            if check_same_shell(ground_weapon, containerMesh, childBlkName) == -1
              let priority = get_prio_by_trigger(trigger_no)
              var hideNodes : array<string>
              check_broken_cap(container_blk, hideNodes)
              let customCart = container_blk |> datablock_getStr("bombCart", "")
              let roll = container_blk |> datablock_getReal("rollForDemonstration", 0.)
              let offset = container_blk |> datablock_getPoint3("offsetForDemonstration", float3(0.))
              ground_weapon.emplace(ShellParam(name = clone_string(containerMesh), bulletName = clone_string(childBlkName), prio = priority, blkName = clone_string(childBlkName),
              customCart = customCart, hideNodes <- hideNodes, roll = roll, offset = offset, presetName = clone_string(preset_name),
              bullets = container_blk |> datablock_getInt("bullets", 1)))
            res = true
      return res
  return false

def read_weapon_blk(blk : DataBlock&; blk_name : string; trigger_no : int; preset_name : string;
                    var air_weapon : array<ShellParam>&; var ground_weapon : array<ShellParam>&)
  let useDeployed = blk |> datablock_getBool("demonstrateDeployedMesh", false)
  let mesh = useDeployed ? blk |> datablock_getStr("mesh_deployed", blk |> datablock_getStr("mesh", "")) : blk |> datablock_getStr("mesh", "")
  if mesh == "" || mesh == "empty_mesh"
    return
  let rocketBlk = blk |> datablock_get_block_by_name("rocket")
  var caliber = -1.
  var leng = -1.
  var mass = -1.
  var bulletName = ""
  if rocketBlk != null
    caliber = rocketBlk |> datablock_getReal("caliber", -1.0)
    leng = rocketBlk |> datablock_getReal("length", -1.0)
    mass = rocketBlk |> datablock_getReal("mass", -1.0)
    bulletName = rocketBlk |> datablock_getStr("bulletName", "")
  else
    let bombBlk = blk |> datablock_get_block_by_name("bomb")
    if bombBlk != null
      caliber = bombBlk |> datablock_getReal("caliber", -1.0)
      leng = bombBlk |> datablock_getReal("length", -1.0)
      mass = bombBlk |> datablock_getReal("mass", -1.0)
    else
      let torpedoBlk = blk |> datablock_get_block_by_name("torpedo")
      if torpedoBlk != null
        caliber = torpedoBlk |> datablock_getReal("caliber", -1.0)
        leng = torpedoBlk |> datablock_getReal("length", -1.0)
        mass = torpedoBlk |> datablock_getReal("mass", -1.0)
  let customCart = blk |> datablock_getStr("bombCart", "")
  let roll = blk |> datablock_getReal("rollForDemonstration", 0.)
  let offset = blk |> datablock_getPoint3("offsetForDemonstration", float3(0.))
  if trigger_no == int(WeaponTriggerType.AAM_TRIGGER)
    var prio = 0
    if rocketBlk != null
      prio = get_aam_priotity(*rocketBlk)
    if check_same_shell(air_weapon, mesh, bulletName) == -1
      air_weapon.emplace(ShellParam(name = clone_string(mesh), bulletName = clone_string(bulletName), prio = prio, mass = mass, caliber = caliber,
      len = leng, blkName = clone_string(blk_name), customCart = clone_string(customCart),
      roll = roll, offset = offset, presetName = clone_string(preset_name),
      bullets = blk |> datablock_getInt("bullets", 1)))
  else
    if check_same_shell(ground_weapon, mesh, bulletName) == -1
      let priority = get_prio_by_trigger(trigger_no)
      var hideNodes : array<string>
      check_broken_cap(blk, hideNodes)
      ground_weapon.emplace(ShellParam(name = clone_string(mesh), bulletName = clone_string(bulletName), prio = priority, mass = mass, caliber = caliber,
      len = leng, blkName = clone_string(blk_name), customCart = clone_string(customCart), hideNodes <- hideNodes, roll = roll,
      offset = offset, presetName = clone_string(preset_name),
      bullets = blk |> datablock_getInt("bullets", 1)))

def read_weapon_preset(preset_blk : DataBlock&; var air_weapon : array<ShellParam>&; var ground_weapon : array<ShellParam>&; preset_name : string)
  let weaponBlockId = preset_blk |> datablock_getNameId("Weapon")
  for weapon_i in 0u..preset_blk.blockCount
    let weaponBlk = preset_blk |> datablock_get_block(weapon_i)
    if *weaponBlk |> datablock_getBlockNameId() != weaponBlockId
      continue
    if weaponBlk != null
      let blkName = *weaponBlk |> datablock_getStr("blk", "")
      if blkName == ""
        continue
      let trigger = *weaponBlk |> datablock_getStr("trigger", "")
      let triggerNo = get_trigger_no_by_name(trigger)
      datablock_load_cached(blkName) <| $(blk : DataBlock)
        if blk |> datablock_getBool("fuelTankGun", false) || blk |> datablock_getBool("boosterGun", false)
          return
        if blk |> datablock_getBool("container", false)
          var newBlkName = ""
          if check_container(blk, newBlkName, ground_weapon, triggerNo, preset_name)
            return 
          if newBlkName != ""
            datablock_load_cached(newBlkName) <| $(containedBlk : DataBlock)
              read_weapon_blk(containedBlk, newBlkName, triggerNo, preset_name, air_weapon, ground_weapon)
            return
        elif blk |> datablock_getBool("dontDemonstrate", false)
          return
        read_weapon_blk(blk, blkName, triggerNo, preset_name, air_weapon, ground_weapon)

def create_list_of_demonstrated_shell(unit_blk : DataBlock&; var air_weapon : array<ShellParam>&; var ground_weapon : array<ShellParam>&)
  let weaponSlotsBlk = unit_blk |> datablock_get_block_by_name("WeaponSlots")
  if weaponSlotsBlk != null
    for blk_i in 0u..weaponSlotsBlk.blockCount
      let slot_blk = *weaponSlotsBlk |> datablock_get_block(blk_i)
      for wp_i in 0u..slot_blk.blockCount
        let wpBlk = *slot_blk |> datablock_get_block(wp_i)
        let presetName = wpBlk |> datablock_getStr("name", "")
        read_weapon_preset(*wpBlk, air_weapon, ground_weapon, presetName)
  else
    let weaponPresetBlk = unit_blk |> datablock_get_block_by_name("weapon_presets")
    if weaponPresetBlk != null
      for blk_i in 0u..weaponPresetBlk.blockCount
        let presetBlk = *weaponPresetBlk |> datablock_get_block(blk_i)
        let presetName = presetBlk |> datablock_getStr("name", "")
        let presetBlkName = presetBlk |> datablock_getStr("blk", "")
        if presetBlkName != ""
          using() <| $(var blk : DataBlock)
            if datablock_load(blk, presetBlkName)
              read_weapon_preset(blk, air_weapon, ground_weapon, presetName)

def spawn_shell(shell : ShellParam&; var tm : float3x4; for_tank : bool)
  drop_object_on_ground_normal(tm, true, 3.)
  tm[3].y += 0.5
  let shellEid = createEntity("demonstrated_shell") <| $(var init : ComponentsInitializer)
    set(init, "simpleObject__resName", shell.name)
    set(init, "transform", tm)
    set(init, "demonstrated_shell__caliber", shell.caliber)
    set(init, "demonstrated_shell__length", shell.len)
    set(init, "demonstrated_shell__blk", shell.blkName)
    set(init, "demonstrated_shell__presetName", shell.presetName)
    set(init, "demonstrated_shell__bulletType", shell.bulletType)
    set(init, "demonstrated_shell__bullets", shell.bullets)
    set(init, "demonstrated_shell__unitName", shell.unitName)
    set(init, "simpleObject__hideNodes", shell.hideNodes)
    set(init, "demonstrated_shell__cart", shell.customCart)
    set(init, "demonstrated_shell__offset", shell.offset)
    set(init, "demonstrated_shell__roll", shell.roll)
    set(init, "simpleObject__scale", shell.scale)
    set(init, "demonstrated_shell__forTank", for_tank)
    set(init, "demonstrated_shell__isVertical", shell.vertical)
    set(init, "simpleObject__charName", shell.animChar)
  add_expo_showcase_pending(shellEid)

def sort_shells(var shells : array<ShellParam>&)
  sort(shells) <| $(a, b)
    if a.prio == b.prio
      return a.mass > b.mass
    return a.prio > b.prio


def set_shell_on_pos(shell : ShellParam&; utm : float3x4&; pos : int; total : int; dist : float; ang_step : float; is_pair_demonstration : bool = true)
  let startAng = 0.12 * PI
  let offset = total % 2 == 0 ? 0.5 : 0.
  var rotTm = IDENT_TM
  if is_pair_demonstration
    for j in 0..2
      var tm = utm
      tm[1] = float3(0., 1., 0.)
      tm[0] = cross(tm[1], tm[2])
      tm[2] = cross(tm[0], tm[1])
      let mult = j == 0 ? 1. : -1.
      rotyTM(((float(pos) + 0.5) * ang_step + startAng) * mult, rotTm)
      tm = tm * rotTm
      let shellPos = utm[3] + tm[0] * dist
      tm[3] = shellPos
      spawn_shell(shell, tm, false)
  else
    var tm = utm
    tm[1] = float3(0., 1., 0.)
    tm[0] = cross(tm[1], tm[2])
    tm[2] = cross(tm[0], tm[1])
    let posI = (pos + 1) / 2 * (pos % 2 == 1 ? -1 : 1)
    rotyTM((float(posI) + offset) * ang_step, rotTm)
    tm = tm * rotTm
    let shellPos = utm[3] + tm[0] * dist
    tm[3] = shellPos
    spawn_shell(shell, tm, false)

def is_need_extend_radius(weapon : array<ShellParam>&)
  var prevIsBig = false
  for shell in weapon
    if shell.len > 2. && shell.caliber >= 0.6
      if prevIsBig
        return true
      else
        prevIsBig = true
    else
      prevIsBig = false
  return false

def is_in_weaponry_menu()
  var isInMenu = false
  find_query() <| $ [es] (hangar__isInWeaponryMenu : bool)
    isInMenu = hangar__isInWeaponryMenu
    return true
  return isInMenu

[es(tag=hangar, REQUIRE=unit_tag__aircraft)]
def init_demonstrated_shells(evt : CmdInitComponent;
                             unit__ref : UnitRef;
                             unit__playerId : int)
  if !is_shell_demonstration_enabled()
    return
  if unit__playerId < 0
    return
  if !guioptions_getBool("OPTIONS_MODE_GAMEPLAY", "USEROPT_SHOW_DEMONSTRATED_SHELL", true)
    return
  if is_in_weaponry_menu()
    return
  assume unitBlk = *evt.modelBlk
  init_demonstrated_shells_impl(unitBlk, unit__ref)

def init_demonstrated_shells_impl(blk : DataBlock&;
                                  unit__ref : UnitRef)
  let unit = unit__ref.unit
  let unitPos = unit.pos
  if get_is_water(unitPos)
    return
  var airWeapon : array<ShellParam>
  var groundWeapon : array<ShellParam>
  create_list_of_demonstrated_shell(blk, airWeapon, groundWeapon)
  sort_shells(airWeapon)
  sort_shells(groundWeapon)
  if airWeapon |> length() <= 0 && groundWeapon |> length() <= 0
    return

  let angleStep = blk |> datablock_getReal("shellsAngleStep", 10.8) * DEG_TO_RAD
  let airWeaponOffset = blk |> datablock_getReal("airWeaponCircleOffset", 5.)
  let groundWpnAddOffset = blk |> datablock_getReal("gndWeaponCircleAddOffset", 0.)

  let minRad = is_need_extend_radius(groundWeapon) ? 12. : 7.
  let awCnt = min(length(airWeapon), maxCnt)
  let groundWeaponDist = max(minRad, unit.boundingBox.boxMax.x * 1.1) + groundWpnAddOffset 
  let airWeaponDist = length(groundWeapon) > 0 ? (groundWeaponDist + airWeaponOffset) : groundWeaponDist
  for shell, i in airWeapon, range(0, length(airWeapon))
    set_shell_on_pos(shell, unit.unitTm, i, awCnt, airWeaponDist, angleStep)
  let gwCnt = min(length(groundWeapon), maxCnt)
  for shell, i in groundWeapon, range(0, gwCnt)
    set_shell_on_pos(shell, unit.unitTm, i, gwCnt, groundWeaponDist, angleStep)

[es(on_disappear, REQUIRE=controlledHero)]
def destroy_demonstrated_shells(evt : Event)
  query() <| $ [es(REQUIRE=demonstrated_shell)] (eid : EntityId)
    destroyEntity(eid)

def create_cart(cart_templ : string; transform : float3x4; shell_eid : EntityId; angle : float)
  var ctm = transform
  ctm[1] = float3(0., 1., 0.)
  ctm[2] = cross(ctm[0], ctm[1])
  var rotTm = IDENT_TM
  rotyTM(angle, rotTm)
  ctm = ctm * rotTm
  drop_object_on_ground_normal(ctm, true, 1.)
  let cartEid = createEntity(cart_templ) <| $(var init : ComponentsInitializer)
    set(init, "transform", ctm)
    set(init, "bomb_cart__shellEid", shell_eid)
  add_expo_showcase_pending(cartEid)

[es(on_appear)]
def on_demonstrated_shell_appear(evt : Event;
                                 transform : float3x4;
                                 eid : EntityId;
                                 var demonstrated_shell__caliber : float&;
                                 var demonstrated_shell__length : float&;
                                 demonstrated_shell__forTank : bool;
                                 demonstrated_shell__isVertical : bool;
                                 simpleObject__bboxMax : float3;
                                 simpleObject__bboxMin : float3;
                                 simpleObject__scale : float;
                                 demonstrated_shell__cart : string)
  if demonstrated_shell__cart == "not"
    return
  if demonstrated_shell__cart |> length() > 0
    create_cart(demonstrated_shell__cart, transform, eid, demonstrated_shell__forTank ? tankBulletRotation : 0.)
    return
  if demonstrated_shell__caliber <= 0.
    demonstrated_shell__caliber = abs(simpleObject__bboxMax.y - simpleObject__bboxMin.y) * simpleObject__scale
  if demonstrated_shell__length <= 0.
    demonstrated_shell__length = abs(simpleObject__bboxMax.x - simpleObject__bboxMin.x) * simpleObject__scale
  query() <| $ [es] (shell_carts_params : Array; plane_demonstrated_shells : Tag const?; tank_demonstrated_shells : Tag const?)
    if demonstrated_shell__forTank && tank_demonstrated_shells == null
      return
    if !demonstrated_shell__forTank && plane_demonstrated_shells == null
      return
    for i in range(length(shell_carts_params))
      let obj = shell_carts_params[i] as Object
      if obj != null
        let vertical = obj?.isVertical ?? false
        if vertical != demonstrated_shell__isVertical
          continue
        let caliberRange = obj?.calibers ?? float2(-1.)
        let lenRange = obj?.length ?? float2(-1.)
        if (demonstrated_shell__caliber >= caliberRange.x && demonstrated_shell__caliber <= caliberRange.y &&
        demonstrated_shell__length >= lenRange.x && demonstrated_shell__length <= lenRange.y)
          let cartTempl = obj?.cartTemplate ?? ""
          if cartTempl != ""
            create_cart(cartTempl, transform, eid, demonstrated_shell__forTank ? tankBulletRotation : 0.)
            break

[es(on_appear, REQUIRE=demonstrated_shell, after=on_demonstrated_shell_appear, after=on_shell_cart_appear)]
def expo_showcase_shell_appear_es(evt : Event;
                                  eid : EntityId)
  remove_expo_showcase_pending(eid)

[es(on_appear)]
def on_shell_cart_appear(evt : Event;
                         bomb_cart__shellEid : EntityId;
                         transform aka cart_transform : float3x4;
                         bomb_cart__linkPoint1 : float3;
                         bomb_cart__linkPoint2 : float3)
  if bomb_cart__shellEid == INVALID_ENTITY_ID
    return
  query(bomb_cart__shellEid) <| $ [es] (var transform aka shell_transform : float3x4&;
                                        simpleObject__bboxMax : float3;
                                        simpleObject__bboxMin : float3;
                                        demonstrated_shell__caliber : float;
                                        demonstrated_shell__offset : float3;
                                        demonstrated_shell__roll : float;
                                        demonstrated_shell__isVertical : bool;
                                        simpleObject__scale : float)
    if demonstrated_shell__isVertical
      shell_transform[0] = cart_transform[1]
      shell_transform[1] = cart_transform[0]
      shell_transform[2] = cross(shell_transform[0], shell_transform[1])
      let newPosition = cart_transform * bomb_cart__linkPoint1
      shell_transform[3] = newPosition - shell_transform[0] * simpleObject__bboxMin.x
      shell_transform[3] = shell_transform * demonstrated_shell__offset
    else
      let topPivot = abs(simpleObject__bboxMax.y) < abs(simpleObject__bboxMin.y) * 0.3
      let offset = (simpleObject__bboxMax.x + simpleObject__bboxMin.x) * 0.5 * simpleObject__scale
      let newPosition = cart_transform * ((bomb_cart__linkPoint1 + bomb_cart__linkPoint2) * 0.5)
      assert(length_sq(bomb_cart__linkPoint1 - bomb_cart__linkPoint2) > 0.)
      let newDir = quat_mul_vec(math::quat(cart_transform), normalize(bomb_cart__linkPoint1 - bomb_cart__linkPoint2))
      shell_transform[0] = newDir
      shell_transform[1] = cart_transform[1]
      shell_transform[2] = cross(shell_transform[0], shell_transform[1])
      var rotTm = IDENT_TM
      rotxTM(demonstrated_shell__roll * PI / 180., rotTm)
      shell_transform = shell_transform * rotTm
      let verticalOffset = 0.5 + (topPivot ? 0.5 : 0.) * cos(demonstrated_shell__roll * PI / 180.)
      shell_transform[3] = newPosition + demonstrated_shell__caliber * cart_transform[1] * verticalOffset - offset * cart_transform[0]
      shell_transform[3] = shell_transform * demonstrated_shell__offset

[es(tag=hangar)]
def on_demonstrated_shell_visible_update(evt : EventUpdateDemonstratedShellVisible;
                                         unit__ref : UnitRef;
                                         unit__playerId : int)
  if unit__playerId < 0
    return
  var isVisible = is_shell_demonstration_enabled() && !is_in_weaponry_menu()
  if isVisible
    if unit__ref.unit.isFlightModelWrap
      isVisible = guioptions_getBool("OPTIONS_MODE_GAMEPLAY", "USEROPT_SHOW_DEMONSTRATED_SHELL", true)
    elif unit__ref.unit.isTank
      isVisible = guioptions_getBool("OPTIONS_MODE_GAMEPLAY", "USEROPT_SHOW_DEMONSTRATED_SHELL_TANK", true)
  var found = false
  query() <| $ [es(REQUIRE=demonstrated_shell)] (var simpleObject__visible : bool&)
    simpleObject__visible = isVisible
    found = true
  if !found && isVisible && hangar_get_current_unit_name() == hangar_get_loaded_unit_name()
    using() <| $(var blk : DataBlock)
      if unit__ref.unit.isFlightModelWrap
        if datablock_load(blk, "gamedata/flightModels/{unit__ref.unit.props.fileName}.blk")
          init_demonstrated_shells_impl(blk, unit__ref)
      elif unit__ref.unit.isTank
        if datablock_load(blk, "gamedata/units/{unit__ref.unit.props.fileName}.blk")
          init_demonstrated_tank_bullets_impl(blk, unit__ref.unit.modBlk, unit__ref.unit.unitTm, unit__ref.unit.boundingBox.boxMax.z,
            get_tank_shells_hangar_side_offset(unit__ref.unit.boundingBox.boxMax.z))

def check_same_bullet(var list : array<ShellParam>&; check_name : string)
  return find_index_if(list) <| $(p) : bool
    return p.blkName == check_name;

def read_rocket_prop(rocket_blk : DataBlock&; var bullets : array<ShellParam>&; mesh : string; bullet_name : string)
  if check_same_bullet(bullets, bullet_name) > -1
    return
  let mass = rocket_blk |> datablock_getReal("mass", -1.)
  let caliber = rocket_blk |> datablock_getReal("caliber", -1.)
  let customCart = rocket_blk |> datablock_getStr("bombCart", "")
  let offset = rocket_blk |> datablock_getPoint3("offsetForDemonstration", float3(0.))
  let charName = rocket_blk |> datablock_getStr("shellAnimChar", "")
  let penetration = calc_max_penetration(rocket_blk)
  let bulletType = rocket_blk |> datablock_getStr("bulletType", "")
  bullets.emplace(ShellParam(name = clone_string(mesh), mass = mass, caliber = caliber, prio = 1,
    blkName = clone_string(bullet_name), customCart = clone_string(customCart), vertical = true, offset = offset,
    animChar = clone_string(charName), penetration = penetration, bulletType = clone_string(bulletType)))

def read_bullet_prop(bullet_blk : DataBlock&; var bullets : array<ShellParam>&)
  let rocketBlk = bullet_blk |> datablock_get_block_by_name("rocket")
  let bulletName = bullet_blk |> datablock_getStr("bulletName", "")
  if rocketBlk != null
    let mesh = *rocketBlk |> datablock_getStr("mesh_deployed", *rocketBlk |> datablock_getStr("mesh", ""))
    if mesh == ""
      return
    read_rocket_prop(*rocketBlk, bullets, mesh, bulletName)
    return
  let calib = bullet_blk |> datablock_getReal("caliber", -1.)
  if calib <= minimalCaliber
    return
  var mesh = ""
  let bulletType = bullet_blk |> datablock_getStr("bulletType", "")
  if bullet_blk |> datablock_param_exists("cartridgeCaseModelName", -1)
    mesh = bullet_blk |> datablock_getStr("cartridgeCaseModelName", "")
  elif bullet_blk |> datablock_param_exists("gbufferModelName", -1)
    mesh = bullet_blk |> datablock_getStr("gbufferModelName", "")
  else
    if bulletType == ""
      return
    mesh = get_bullet_mesh_by_type(bulletType)
  if mesh == ""
    return
  if check_same_bullet(bullets, bulletName) > -1
    return
  let mass = bullet_blk |> datablock_getReal("mass", -1.)
  let caliber = bullet_blk |> datablock_getReal("ballisticCaliber", calib)
  let customCart = bullet_blk |> datablock_getStr("bombCart", "")
  let offset = bullet_blk |> datablock_getPoint3("offsetForDemonstration", float3(0.))
  let prio = bullet_blk |> datablock_getBool("smokeShell", false) ? 1 : (bullet_blk |> datablock_block_exists("cumulativeDamage") ? 2 : 3)
  let penetration = calc_max_penetration(bullet_blk)
  bullets.emplace(ShellParam(name = clone_string(mesh), mass = mass, caliber = caliber, bulletType = clone_string(bulletType),
    blkName = clone_string(bulletName), scale = 10. * caliber, customCart = clone_string(customCart), offset = offset, prio = prio,
    penetration = penetration))

def get_modification_list(unit_blk : DataBlock&; var mods : array<string>&)
  let modsBlk = unit_blk |> datablock_get_block_by_name("modifications")
  if modsBlk == null
    return
  datablock_for_each_block(*modsBlk) <| $(modBlk)
    let blkName = modBlk |> datablock_getBlockName()
    if blkName != ""
      mods.push(blkName)

def create_bullet_list_from_preset(preset_blk : DataBlock&; var bullets : array<ShellParam>&; modList : array<string>)
  datablock_for_each_block(preset_blk, "Weapon") <| $(weaponBlk)
    let blkName = weaponBlk |> datablock_getStr("blk", "")
    if blkName == ""
      return
    let triggerGr = weaponBlk |> datablock_getStr("triggerGroup", "primary")
    if triggerGr != "primary" && triggerGr != "special" && triggerGr != "secondary"
      return
    using() <| $(var blk : DataBlock)
      if datablock_load(blk, blkName)
        let isRocketGun = blk |> datablock_getBool("rocketGun", false)
        if isRocketGun
          let rocketBlk = blk |> datablock_get_block_by_name("rocket")
          if rocketBlk != null
            let mesh = blk |> datablock_getStr("mesh_deployed", blk |> datablock_getStr("mesh", ""))
            let bulletName = *rocketBlk |> datablock_getStr("bulletName", "")
            if mesh != ""
              read_rocket_prop(*rocketBlk, bullets, mesh, bulletName)
        else
          let shotFreq = blk |> datablock_getReal("shotFreq", 1.)
          let dontUseStock = blk |> datablock_getBool("notUseDefaultBulletInGui", false)
          if shotFreq > maxShotFreq
            return
          let stockBlockId = blk |> datablock_getNameId("bullet")
          datablock_for_each_block(blk) <| $(bulletBlk)
            if bulletBlk |> datablock_getBlockNameId() == stockBlockId
              if !dontUseStock
                read_bullet_prop(bulletBlk, bullets)
            else
              let modName = bulletBlk |> datablock_getBlockName()
              if modList |> find_index(modName) >= 0
                datablock_for_each_block(bulletBlk, "bullet") <| $(modBulletBlk)
                  read_bullet_prop(modBulletBlk, bullets)

def create_list_of_demonstrated_bullets(unit_or_mod_blk : DataBlock&; unit_blk : DataBlock&; var bullets : array<ShellParam>&)
  let presetBlk = unit_or_mod_blk |> datablock_get_block_by_name("commonWeapons")
  if presetBlk == null
    return
  var modList : array<string>
  get_modification_list(unit_blk, modList)
  create_bullet_list_from_preset(*presetBlk, bullets, modList)
  let pilonsBlk = unit_blk |> datablock_get_block_by_name("WeaponPilons")
  if pilonsBlk == null
    return
  datablock_for_each_block(*pilonsBlk, "WeaponSlot") <| $(slotBlk)
    datablock_for_each_block(slotBlk, "WeaponPreset") <| $(slotPresetBlk)
      create_bullet_list_from_preset(slotPresetBlk, bullets, modList)

def sort_bullets(var bullets : array<ShellParam>&)
  sort(bullets) <| $(a, b)
    if a.prio == b.prio
      return a.penetration > b.penetration
    return a.prio > b.prio

[es(tag=hangar, REQUIRE=unit_tag__tank)]
def init_demonstrated_tank_bullets(evt : CmdInitComponent;
                                   unit__ref : UnitRef;
                                   unit__playerId : int)
  if !is_shell_demonstration_enabled() || is_in_weaponry_menu()
    return
  if unit__playerId < 0
    return
  if !guioptions_getBool("OPTIONS_MODE_GAMEPLAY", "USEROPT_SHOW_DEMONSTRATED_SHELL_TANK", true)
    return
  assume unitBlk = *evt.modelBlk
  init_demonstrated_tank_bullets_impl(unitBlk, unit__ref.unit.modBlk, unit__ref.unit.unitTm, unit__ref.unit.boundingBox.boxMax.z,
    get_tank_shells_hangar_side_offset(unit__ref.unit.boundingBox.boxMax.z))


def init_demonstrated_tank_bullets_impl(blk : DataBlock&;
                                        mod_blk : DataBlock const?;
                                        transform : float3x4;
                                        edge_dist : float;
                                        side_offset : float;
                                        side : float = 1.;
                                        unit_name : string = "")
  var bulletList : array<ShellParam>
  let isModified = mod_blk != null && *mod_blk |> datablock_block_exists("commonWeapons")
  create_list_of_demonstrated_bullets(isModified ? *mod_blk : blk, blk, bulletList)
  if bulletList |> length() <= 0
    return
  sort_bullets(bulletList)
  let cnt = min(length(bulletList), maxBulletCnt)
  let offset = 1.0
  let outward = transform[2] * side
  let shellDist = edge_dist + side_offset
  let minTargetEdgeX = edge_dist + tankTargetMinGap - shellDist
  for bullet, i in bulletList, range(0, cnt)
    bullet.unitName = clone_string(unit_name)
    var tm = transform
    tm[3] = tm[3] + outward * shellDist + float(i - cnt / 2) * offset * cross(tm[2], float3(0., 1., 0.))
    tm[0] = outward
    tm[2] = cross(tm[0], tm[1])
    spawn_shell(bullet, tm, true)
    choose_bullet_target(bullet.penetration, bullet.caliber, bullet.bulletType, tm, minTargetEdgeX)

[es(tag=noHangar, after=background_model_move_es, REQUIRE=background_model__expo_anchor)]
def init_demonstrated_tank_bullets_expo(evt : EventExpoModelPlaced;
                                        transform : float3x4;
                                        background_model__bboxMin : float3;
                                        background_model__bboxMax : float3;
                                        background_model__unitName : string;
                                        background_model__isPlane : bool;
                                        background_model__isShip : bool;
                                        background_model__placingType : string)
  if background_model__isPlane || background_model__isShip || !is_shell_demonstration_enabled()
    return
  resolve_unit_creation_data_from_name(background_model__unitName,  true) <| $(cd : UnitCreationData)
    let is_left = is_tank_shells_on_left(background_model__placingType)
    let side = is_left ? 1. : -1.
    let edgeDist = is_left ? background_model__bboxMax.z : -background_model__bboxMin.z
    init_demonstrated_tank_bullets_impl(cd.modelBlk, null, transform, edgeDist, get_tank_shells_side_offset(edgeDist), side, background_model__unitName)

def choose_bullet_target(penetration : float; caliber : float; bullet_type : string; transform : float3x4; min_edge_x : float)
  query() <| $ [es] (bullet_targets_params : Array)
    for i in range(length(bullet_targets_params))
      let obj = bullet_targets_params[i] as Object
      if obj != null
        let typeList = get_ecs_StringList(obj, "bullet_type")
        if typeList == null
          continue
        let objByPenetration = obj?.targets ?as Array
        if objByPenetration == null
          continue
        for type_str in *typeList
          if type_str != bullet_type
            continue
          for j in range(length(*objByPenetration))
            let target = (*objByPenetration)[j] as Object
            let penetrationRange = target?.penetration ?? float2(-1.)
            let caliberRange = target?.calibers ?? float2(0., 10.0)
            if (penetration >= penetrationRange.x && penetration <= penetrationRange.y && caliber >= caliberRange.x && caliber <= caliberRange.y)
              let targetTemplate = target?.targetTemplate ?? ""
              if targetTemplate != ""
                let offset = target?.targetOffset ?? float3(0.)
                createEntity(targetTemplate) <| $(var init : ComponentsInitializer)
                  set(init, "transform", transform)
                  set(init, "bullet_target__offset", offset)
                  set(init, "bullet_target__minEdgeX", min_edge_x)
                return

[es(on_appear)]
def bullet_targets_on_appear(evt : Event;
                             bullet_target__offset : float3;
                             bullet_target__minEdgeX : float;
                             simpleObject__bboxMin : float3;
                             simpleObject__scale : float;
                             var transform : float3x4&)
  var offset = bullet_target__offset
  offset.x = max(offset.x, bullet_target__minEdgeX - simpleObject__bboxMin.x * simpleObject__scale)
  transform[3] = transform * offset
  var rotTm = IDENT_TM
  rotyTM(targetsRotation, rotTm)
  transform = transform * rotTm
  drop_object_on_ground_normal(transform, true, 1.)

[es(tag=noHangar, after=background_model_move_es, REQUIRE=background_model__expo_anchor)]
def init_demonstrated_plane_shells_expo(evt : EventExpoModelPlaced;
                                        transform : float3x4;
                                        background_model__bboxMax : float3;
                                        background_model__unitName : string;
                                        background_model__isPlane : bool)
  if !background_model__isPlane || !is_shell_demonstration_enabled()
    return
  resolve_unit_creation_data_from_name(background_model__unitName,  true) <| $(cd : UnitCreationData)
    var airWeapon : array<ShellParam>
    var groundWeapon : array<ShellParam>
    create_list_of_demonstrated_shell(cd.modelBlk, airWeapon, groundWeapon)
    sort_shells(airWeapon)
    sort_shells(groundWeapon)
    if airWeapon |> length() <= 0 && groundWeapon |> length() <= 0
      return

    let angleStep = cd.modelBlk |> datablock_getReal("shellsAngleStep", 10.8) * DEG_TO_RAD
    let minRad = is_need_extend_radius(groundWeapon) ? 12. : 7.
    let awCnt = length(airWeapon)
    let gwCnt = length(groundWeapon)

    let cnt = min(awCnt + gwCnt, maxShellCntExpo)
    let demonstrationRad = max(minRad, background_model__bboxMax.x * 1.1) 
    let center = cnt / 2
    let airCnt = clamp(center, cnt - gwCnt, min(awCnt, cnt))
    for i in range(0, cnt)
      if i < airCnt
        airWeapon[i].unitName = clone_string(background_model__unitName)
        set_shell_on_pos(airWeapon[i], transform, i, cnt, demonstrationRad, angleStep, false)
      elif i - airCnt < gwCnt
        groundWeapon[i - airCnt].unitName = clone_string(background_model__unitName)
        set_shell_on_pos(groundWeapon[i - airCnt], transform, i, cnt, demonstrationRad, angleStep, false)