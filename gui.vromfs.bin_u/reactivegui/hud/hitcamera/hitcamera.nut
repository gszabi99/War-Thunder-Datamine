import "%rGui/style/cssColor.nut" as cssColor
from "%rGui/globals/ui_library.nut" import *
from "%globalScripts/gameRendObjs.nut" import ROBJ_HIT_CAMERA
from "%sqstd/underscore.nut" import isEqual
from "%globalScripts/unitTypeConsts.nut" import ES_UNIT_TYPE_TANK, ES_UNIT_TYPE_SHIP, ES_UNIT_TYPE_BOAT
from "%appGlobals/hud/hitCameraState.nut" import hitCameraBox, hitCameraSettings
from "%rGui/hud/hitCamera/hitCameraState.nut" import hitCameraVisibility, hitCameraUnitType, hitCameraTitle,
  critFlash, CRIT_FLASH_GROW_MSEC, debuffs, crewLifebar, crewLoss, damageStatuses, fireIndicators, lightDmHealth
from "%rGui/hud/hitCamera/hitCameraSize.nut" import hitCameraWidth, hitCameraHeight, iconSize

let bgColor = cssColor("hudTextBgShade")
let healthyColor = cssColor("debuffLabelHealthy")
let criticalColor = cssColor("debuffLabelCritical")
let fadedColor = cssColor("hitCamFadedColor")
const killedColor = 0xFFFF4040
const offColor = 0x500C0E11

let titleFontSize = getFontDefHt("small_text_hud")
let labelFontSize = getFontDefHt("very_tiny_text_hud")

let debuffIconSize = shHud(2)
let debuffPadding = fsh(0.3)
let debuffPaddingBig = 2 * debuffPadding
let debuffHeight = debuffIconSize + debuffPadding

let roundPx = @(v) (v + 0.5).tointeger()
let statusPanelWidth = roundPx(0.98 * hitCameraWidth)
let statusWidth = roundPx(0.98 * hitCameraWidth / 10.5)
let statusHeight = roundPx(0.12 * hitCameraWidth)
let statusGap = roundPx(0.01 * hitCameraWidth)
let statusCircleGap = roundPx(0.1 * statusWidth)
let fireIconSize = statusWidth / 2

let titleColors = freeze({
  none = 0xFF9EE000
  ricochet = 0xFF9EE000
  bounce = 0xFF9EE000
  invulnerable = 0xFF9EE000
  intercepted = 0xFF9EE000
  burn = 0xFFFFC000
  critical = 0xFFDC143C
  hit = 0xFFFFE600
  fuse = 0xFFFFE600
  breaking = 0xFFFFFFFF
})

let stateColors = freeze({
  off = offColor
  killed = killedColor
  critical = criticalColor
})

let getStateColor = @(state) stateColors?[state] ?? healthyColor
let getIconColor = @(state) (state == "off" || state == "killed") ? stateColors[state] : healthyColor

let labelStyle = freeze({
  rendObj = ROBJ_TEXT
  font = Fonts.very_tiny_text_hud
  fontSize = labelFontSize
})

function title() {
  let t = hitCameraTitle.get()
  return t == null ? { watch = hitCameraTitle } : {
    watch = hitCameraTitle
    size = FLEX_H
    padding = const [1, 0]
    children = {
      size = FLEX_H
      rendObj = ROBJ_TEXTAREA
      behavior = Behaviors.TextArea
      halign = ALIGN_CENTER
      text = t.text
      color = titleColors?[t.style] ?? killedColor
      font = Fonts.small_text_hud
      fontSize = titleFontSize
      fontFx = FFT_SHADOW
      fontFxColor = 0xAA000000
      fontFxFactor = 24
      fontFxOffsX = 1
      fontFxOffsY = 1
    }
  }
}

let mkFireIcon = @(fire) {
  key = fire.partId
  pos = fire.pos
  children = [
    {
      size = fireIconSize
      pos = [-fireIconSize / 2, -fireIconSize / 2]
      rendObj = ROBJ_IMAGE
      image = Picture("ui/gameuiskin#fire_indicator.avif")
      color = 0xFFFF6600
      animations = [{ prop = AnimProp.opacity, from = 0, to = 1, duration = 1.3, easing = InOutSine, play = true, loop = true }]
    }
    {
      size = fireIconSize
      pos = [-fireIconSize / 2, -fireIconSize / 2]
      rendObj = ROBJ_IMAGE
      image = Picture("ui/gameuiskin#fire_indicator_outline.avif")
      color = 0xFFFF6600
      opacity = 0
      transform = const {}
      animations = [
        { prop = AnimProp.opacity, from = 1, to = 0, delay = 0.5, duration = 0.8, easing = InCubic, play = true, loop = true, loopPause = 0.5 }
        { prop = AnimProp.scale, from = [1, 1], to = [1.6, 1.6], delay = 0.5, duration = 0.8, play = true, loop = true, loopPause = 0.5 }
      ]
    }
  ]
}

let fires = @() {
  watch = fireIndicators
  children = fireIndicators.get().map(mkFireIcon)
}

let statusIcons = freeze([
  { id = "engine_health", icon = "dm_ship_engine_destroy" }
  { id = "rudders_health", icon = "dm_ship_bridge_destroy" }
  { id = "artillery_health", icon = "dm_ship_main_caliber_destroy" }
  { id = "auxiliary_health", icon = "dm_ship_second_caliber_destroy" }
  { id = "torpedo_tubes_health", icon = "dm_ship_torpedo_tube_destroy" }
  { id = "ammo_fire_status", icon = "dm_ship_ammo_fire" }
  { id = "ammo_explosion_status", icon = "dm_ship_ammo_explosion" }
  { id = "fire_status", icon = "dm_ship_fire", criticalIcon = "dm_ship_critical_fire", isCircle = true }
  { id = "breach_status", icon = "dm_ship_drown", isCircle = true }
  { id = "thrust_status", icon = "dm_ship_transmission", isCircle = true }
])

let statusBgSize = roundPx(0.85 * statusHeight)
let statusIconSize = roundPx(0.8 * statusHeight)
let statusBlinkAnim = [{ prop = AnimProp.opacity, from = 0, to = 1, duration = 0.5, easing = InQuad, play = true, loop = true, loopPause = 0.5 }]

function mkStatus(cfg, status) {
  let { damage = "none", isBlinking = false } = status
  let isDamaged = damage != "none"
  let icon = damage == "critical" ? (cfg?.criticalIcon ?? cfg.icon) : cfg.icon
  return {
    key = cfg.id
    size = [statusWidth, statusHeight]
    margin = [0, 0, statusGap, cfg?.isCircle ? statusCircleGap : 0]
    children = [
      !isDamaged ? null : {
        key = isBlinking
        size = statusBgSize
        hplace = ALIGN_CENTER
        vplace = ALIGN_CENTER
        rendObj = ROBJ_IMAGE
        image = Picture($"ui/gameuiskin#{cfg?.isCircle ? "dm_ship_border_circle" : "dm_ship_border_hexagon"}.svg:{statusBgSize}:{statusBgSize}:K")
        color = 0xFFFF4338
        animations = isBlinking ? statusBlinkAnim : null
      }
      {
        size = statusIconSize
        hplace = ALIGN_CENTER
        vplace = ALIGN_CENTER
        rendObj = ROBJ_IMAGE
        image = Picture($"ui/gameuiskin#{icon}.svg:{statusIconSize}:{statusIconSize}:K")
        color = isDamaged ? 0xFFFFFFFF : 0x55666666
        picSaturate = (isDamaged || cfg?.criticalIcon == null) ? 1.0 : 0.0
      }
    ]
  }
}

function damageStatusRow() {
  let statuses = damageStatuses.get()
  return {
    watch = damageStatuses
    hplace = ALIGN_CENTER
    flow = FLOW_HORIZONTAL
    children = statusIcons.map(@(cfg) mkStatus(cfg, statuses?[cfg.id]))
  }
}

let hpColors = freeze([
  { below = 0.25, color = 0xFFFD0001 }
  { below = 0.75, color = 0xFFF6B236 }
])
let hpRowPadding = [0, shHud(1)]
let hpRowGap = shHud(1)
let hpBarSize = [FLEX, shHud(0.5)]
let hpBarBgColor = cssColor("cardProgressBGColor")
let hpBarBorderColor = cssColor("commonTextColor")

function lightDmHealthRow() {
  let health = lightDmHealth.get()
  if (health == null)
    return { watch = lightDmHealth }
  let { fullHp, currentHp, damage } = health
  let part = currentHp.tofloat() / fullHp
  let color = hpColors.findvalue(@(c) c.below > part)?.color ?? 0xFF909E35
  return {
    watch = lightDmHealth
    size = FLEX_H
    padding = hpRowPadding
    flow = FLOW_HORIZONTAL
    gap = hpRowGap
    valign = ALIGN_CENTER
    children = [
      { ...labelStyle, text = $"{currentHp}/{fullHp}", color = 0xFFFFFFFF }
      {
        size = hpBarSize
        rendObj = ROBJ_BOX
        fillColor = hpBarBgColor
        borderColor = hpBarBorderColor
        borderWidth = 1
        children = { size = [pw(100 * part), FLEX], rendObj = ROBJ_SOLID, color }
      }
      damage <= 0 ? null : { ...labelStyle, text = $"-{damage}", color }
    ]
  }
}

let statusPanel = @() {
  watch = hitCameraUnitType
  size = [statusPanelWidth, SIZE_TO_CONTENT]
  hplace = ALIGN_CENTER
  vplace = ALIGN_BOTTOM
  flow = FLOW_VERTICAL
  children = [
    lightDmHealthRow
    hitCameraUnitType.get() == ES_UNIT_TYPE_SHIP || hitCameraUnitType.get() == ES_UNIT_TYPE_BOAT
      ? damageStatusRow
      : null
  ]
}

let critFlashImageSize = [hitCameraWidth / 4, hitCameraHeight / 4]
let critGrowAnim = freeze([{ prop = AnimProp.scale, from = [0, 1], to = [1.5, 1], duration = 0.001 * CRIT_FLASH_GROW_MSEC, easing = OutQuad, play = true }])
let critFadeAnim = freeze([{ prop = AnimProp.opacity, from = 1, to = 0, duration = 0.2, easing = InQuad, play = true }])

let mkCritFlash = @(id, isFading) {
  key = isFading ? $"fade{id}" : id
  size = FLEX
  rendObj = ROBJ_IMAGE
  image = Picture($"ui/gameuiskin#hit_camera_critical_gradient.svg:{critFlashImageSize[0]}:{critFlashImageSize[1]}:K")
  color = 0xFFEB2014
  opacity = isFading ? 0 : 1
  transform = const { scale = [1.5, 1] }
  animations = isFading ? critFadeAnim : critGrowAnim
}

function critFlashView() {
  let { id, isFading } = critFlash.get()
  return {
    watch = critFlash
    size = FLEX
    clipChildren = true
    children = id == 0 ? null : mkCritFlash(id, isFading)
  }
}

let tankParts = freeze([
  { id = "tank_engine", icon = "engine_state_indicator" }
  { id = "tank_gun", icon = "gun_state_indicator" }
  { id = "tank_drive_turret", icon = "turret_gear_state_indicator" }
  { id = "tank_tracks", icon = "track_state_indicator" }
])

function mkTankPart(cfg, debuff) {
  let { isShown = true, state = "off" } = debuff
  return !isShown ? null : {
    size = iconSize
    rendObj = ROBJ_IMAGE
    image = Picture($"ui/gameuiskin#{cfg.icon}.svg:{iconSize}:{iconSize}:K")
    color = getIconColor(state)
  }
}

function mkTankCrew(debuff) {
  let { isShown = true, state = "healthy", alive = 0, total = 0, isKilled = false } = debuff
  if (!isShown)
    return null
  let color = getStateColor(state)
  return {
    hplace = ALIGN_RIGHT
    flow = FLOW_HORIZONTAL
    gap = iconSize / 4
    margin = [0, iconSize / 4, 0, 0]
    valign = ALIGN_CENTER
    children = [
      {
        size = iconSize
        rendObj = ROBJ_IMAGE
        image = Picture($"ui/gameuiskin#crew.svg:{iconSize}:{iconSize}:K")
        color = getIconColor(state)
      }
      {
        flow = FLOW_HORIZONTAL
        children = [
          { ...labelStyle, text = $"{alive}", color }
          { ...labelStyle, text = $"{loc("ui/slash")}{total}", color = isKilled ? color : fadedColor }
        ]
      }
    ]
  }
}

function tankDebuffRow() {
  let list = debuffs.get()
  return {
    watch = debuffs
    size = FLEX_H
    children = [
      {
        flow = FLOW_HORIZONTAL
        margin = [0, 0, 0, iconSize / 4]
        children = tankParts.map(@(cfg) mkTankPart(cfg, list?[cfg.id]))
      }
      mkTankCrew(list?.tank_crew)
    ]
  }
}

let lifebarHeight = fsh(0.8)
const LOST_BAR_HOLD_SEC = 0.5
const LOST_BAR_SHRINK_SEC = 0.75
const LOST_BAR_SHRINK_START = LOST_BAR_HOLD_SEC / (LOST_BAR_HOLD_SEC + LOST_BAR_SHRINK_SEC)

function lostBarEasing(t) {
  return t < LOST_BAR_SHRINK_START ? 0 : (t - LOST_BAR_SHRINK_START) / (1 - LOST_BAR_SHRINK_START)
}

let lostFlashAnim = freeze([{ prop = AnimProp.opacity, from = 1, to = 0, duration = 0.5, easing = InCubic, play = true }])
let lostTextAnim = freeze([
  { prop = AnimProp.scale, from = [0, 0], to = [1, 1], duration = 0.3, easing = OutBack, play = true }
  { prop = AnimProp.opacity, from = 1, to = 0, duration = 1.5, easing = @(t) t <= 0.5 ? 0 : 4.0 * (t - 0.5) * (t - 0.5), play = true }
])

function crewLossText() {
  let loss = crewLoss.get()
  return {
    watch = crewLoss
    size = FLEX
    children = loss == null ? null : {
      key = loss.id
      pos = [pw(100 * loss.pos), 0]
      vplace = ALIGN_CENTER
      opacity = 0
      transform = const { pivot = [0, 0.5] }
      children = {
        ...labelStyle
        pos = [-0.5 * calc_str_box($"{loss.count}", labelStyle)[0], 0]
        vplace = ALIGN_CENTER
        text = $"{loss.count}"
        color = criticalColor
        fontFx = FFT_BLUR
        fontFxColor = 0xFFFFFFFF
        fontFxFactor = 24
      }
      animations = lostTextAnim
    }
  }
}

function crewLifebarView() {
  let bar = crewLifebar.get()
  let { alive = 1.0, minAlive = 1.0 / 3, lostFrom = alive, animId = 0 } = bar
  let lostScale = lostFrom > 0 ? alive / lostFrom : 1.0
  return {
    watch = crewLifebar
    size = [FLEX, lifebarHeight]
    vplace = ALIGN_CENTER
    rendObj = ROBJ_SOLID
    color = 0xFF46555B
    padding = hdpx(1)
    children = {
      size = FLEX
      rendObj = ROBJ_SOLID
      color = 0xFF1C1C1C
      children = [
        {
          key = $"lost{animId}"
          size = [pw(100 * lostFrom), FLEX]
          rendObj = ROBJ_SOLID
          color = criticalColor
          transform = { pivot = 0, scale = [lostScale, 1] }
          animations = lostFrom == alive ? null
            : [{ prop = AnimProp.scale, from = const [1, 1], to = [lostScale, 1],
                duration = LOST_BAR_HOLD_SEC + LOST_BAR_SHRINK_SEC, easing = lostBarEasing, play = true }]
        }
        lostFrom == alive ? null : {
          key = $"flash{animId}"
          size = [pw(100 * lostFrom), FLEX]
          rendObj = ROBJ_SOLID
          color = 0xFFAA0000
          opacity = 0
          animations = lostFlashAnim
        }
        { size = [pw(100 * alive), FLEX], rendObj = ROBJ_SOLID, color = 0xFFC0C0C0 }
        { size = [pw(100 * minAlive), FLEX], rendObj = ROBJ_SOLID, color = 0xFF7C7F84 }
        crewLossText
      ]
    }
  }
}

let percentText = @(value) $"{(100.0 * value + 0.5).tointeger()}{loc("measureUnits/percent")}"
let buoyancyLabelWidth = calc_str_box(percentText(1.0), labelStyle)[0]

function mkShipCrew(debuff) {
  let { isShown = true, value = 0, total = 0, isCritical = false, state = "healthy" } = debuff
  let slash = loc("ui/slash")
  return !isShown ? null : {
    size = [FLEX, debuffHeight]
    padding = [0, debuffPaddingBig]
    rendObj = ROBJ_SOLID
    color = bgColor
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = [
      {
        size = debuffIconSize
        rendObj = ROBJ_IMAGE
        image = Picture($"ui/gameuiskin#ship_crew.svg:{debuffIconSize}:{debuffIconSize}:K")
        color = getIconColor(state)
      }
      {
        size = [calc_str_box($"{total}{slash}{total}", labelStyle)[0], SIZE_TO_CONTENT]
        margin = [0, debuffPaddingBig]
        children = debuff == null ? null : {
          ...labelStyle
          text = $"{value}{slash}{total}"
          color = isCritical ? criticalColor : healthyColor
        }
      }
      crewLifebarView
    ]
  }
}

function mkShipBuoyancy(debuff) {
  let { isShown = true, state = "healthy", value = 1.0 } = debuff
  return !isShown ? null : {
    size = [SIZE_TO_CONTENT, debuffHeight]
    margin = [0, 0, 0, debuffPadding / 2]
    padding = [0, debuffPaddingBig]
    rendObj = ROBJ_SOLID
    color = bgColor
    flow = FLOW_HORIZONTAL
    gap = debuffPaddingBig
    valign = ALIGN_CENTER
    children = [
      {
        size = [shHud(3), shHud(0.75)]
        rendObj = ROBJ_IMAGE
        image = Picture($"ui/gameuiskin#buoyancy_icon.svg:{shHud(3)}:{shHud(0.75)}:K")
        color = getIconColor(state)
      }
      {
        size = [buoyancyLabelWidth, SIZE_TO_CONTENT]
        halign = ALIGN_RIGHT
        children = { ...labelStyle, text = percentText(value), color = getStateColor(state) }
      }
    ]
  }
}

let shipDebuffRow = @() {
  watch = debuffs
  size = FLEX_H
  flow = FLOW_HORIZONTAL
  children = [
    mkShipCrew(debuffs.get()?.ship_crew)
    mkShipBuoyancy(debuffs.get()?.ship_buoyancy)
  ]
}

function debuffRow() {
  let unitType = hitCameraUnitType.get()
  let row = unitType == ES_UNIT_TYPE_SHIP || unitType == ES_UNIT_TYPE_BOAT ? shipDebuffRow
    : unitType == ES_UNIT_TYPE_TANK && hitCameraSettings.get().hasTankDebuffs ? tankDebuffRow
    : null
  return {
    watch = [hitCameraUnitType, hitCameraSettings]
    size = FLEX_H
    pos = [0, hitCameraHeight + debuffPadding / 2]
    children = row
  }
}

local layoutRect = null


function publishBox(isVisible) {
  if (layoutRect == null || (!isVisible && hitCameraBox.get() == null))
    return
  let box = layoutRect.__merge({ visible = isVisible })
  if (!isEqual(box, hitCameraBox.get()))
    hitCameraBox.set(box)
}

let setBoxVisibility = @(v) publishBox(v.isVisible)

function reportBox(_initial, elem) {
  layoutRect = { pos = [elem.getScreenPosX(), elem.getScreenPosY()], size = [elem.getWidth(), elem.getHeight()] }
  publishBox(hitCameraVisibility.get().isVisible)
}

function mkHitCamera(p = {}) {
  let content = [
    { size = FLEX, rendObj = ROBJ_SOLID, color = bgColor, children = {
      size = FLEX
      rendObj = ROBJ_HIT_CAMERA
      children = [fires, title, (p?.hasStatusPanel ?? true) ? statusPanel : null, critFlashView]
    } }
    debuffRow
  ]
  function hitCameraView() {
    let { isVisible, fadeSec, showId } = hitCameraVisibility.get()
    let isFading = fadeSec > 0
    return {
      watch = hitCameraVisibility
      size = FLEX
      children = !isVisible ? null : {
        key = isFading ? $"fade{showId}" : "shown"
        size = FLEX
        opacity = isFading ? 0 : 1
        animations = isFading
          ? [{ prop = AnimProp.opacity, from = 1, to = 0, duration = fadeSec, easing = InQuad, play = true }]
          : null
        children = content
      }
    }
  }
  return freeze({ size = [hitCameraWidth, hitCameraHeight], hplace = ALIGN_RIGHT, children = hitCameraView })
}


let hitCamera = freeze({
  ...mkHitCamera()
  behavior = Behaviors.RecalcHandler
  onRecalcLayout = reportBox
  onAttach = @() hitCameraVisibility.subscribe(setBoxVisibility)
  onDetach = @() hitCameraVisibility.unsubscribe(setBoxVisibility)
})

return freeze({ hitCamera, mkHitCamera })
