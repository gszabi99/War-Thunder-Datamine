import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/hints/hints.nut" as getHintContent
from "%rGui/dagui/units.nut" import px
from "%rGui/components/commonBg.nut" import commonBg, toColor
from "%rGui/components/textButton.nut" import commonTextButton
from "%appGlobals/hud/artilleryMapState.nut" import artilleryMapParams
from "%rGui/gamercard/gamercard.nut" import mkGamercardTop
from "%appGlobals/hud/hudMapColumnState.nut" import hudMapBgColor
from "%appGlobals/clientState/touchScreen.nut" import useTouchscreen
from "%appGlobals/style/cssColors.nut" import activeTextColor, goodTextColor, badTextColor, shadeBackgroundColor
from "%globalScripts/gameRendObjs.nut" import ROBJ_TACTICAL_MAP
from "%globalScripts/controls/shortcutActions.nut" import toggleShortcut
from "guiArtillery" import getArtilleryDispersion, callArtillery, getMapRelativePlayerPos, getArtilleryRange
from "hudActionBar" import getActionBarItems
from "hudActionBarConst" import EII_ARTILLERY_TARGET
from "%appGlobals/hud/actionBarViewState.nut" import getActionItemStatus
from "controls" import isXInputDevice
from "app" import is_dev_version
from "eventbus" import eventbus_send, eventbus_subscribe, eventbus_unsubscribe
from "dagor.workcycle" import deferOnce
from "%sqstd/underscore.nut" import isEqual
from "%rGui/globals/ui_library.nut" import *
import "%rGui/chat/battleVoiceChat.nut" as battleVoiceChat



const UPDATE_PERIOD = 0.1
const INVALID_TARGET_RADIUS_METERS = 60
const MAP_KEY = "artilleryMapView"
let panelW = px("1@rw")
let panelH = px("0.7@rh")

let panelTop = px("1@minYposWindow") + 2 * fontsState.getSizePx(36)
let blockGap = px("24@sf/@pf")
let mapSize = panelH - blockGap
let keyGap = px("10@sf/@pf_outdated")
let evenHudPx = @(v) (shHud(100) * v / 2160.0 + 0.5).tointeger() * 2
let arcSize = evenHudPx(20)
let arcOffset = evenHudPx(16)
let targetMinSize = max(evenHudPx(2), dp(4))
let superCenterSize = px("24@sf/@pf")
const superColor = 0xFFFFB751

let mapCoords = Watched(null)
let artilleryStatus = Watched({ isAvailable = true, isReady = true })
let avatarPos = Watched([0.5, 0.5])
let rangeDiameter = Watched(1.0)
let dispersion = Watched(-1.0)

let isPointAllowed = Computed(@() mapCoords.get() != null && dispersion.get() >= 0
  && artilleryStatus.get().isAvailable)
let canCallArtillery = Computed(@() isPointAllowed.get() && artilleryStatus.get().isReady)

let canUseShortcuts = @() !useTouchscreen || isXInputDevice()
let shouldMapClickDoApply = @() !useTouchscreen && !isXInputDevice()

let getStatus = @() getActionItemStatus(getActionBarItems()?.findvalue(@(i) i.type == EII_ARTILLERY_TARGET) ?? {})

function updateDispersion() {
  let coords = mapCoords.get()
  dispersion.set(coords == null ? -1.0 : getArtilleryDispersion(coords[0], coords[1]))
}
mapCoords.subscribe(@(_) updateDispersion())

function updateData() {
  let status = getStatus()
  if (!status.isAvailable)
    eventbus_send("artilleryMap.quit")
  if (!isEqual(status, artilleryStatus.get()))
    artilleryStatus.set(status)
  let pos = getMapRelativePlayerPos()
  if (pos.len() == 2 && !isEqual(pos, avatarPos.get()))
    avatarPos.set(pos)
  rangeDiameter.set(artilleryMapParams.get()?.isSuperArtillery ? 3.0 : getArtilleryRange() * 2)
  updateDispersion()
}


function apply() {
  let coords = mapCoords.get()
  if (coords == null || !getStatus().isReady || getArtilleryDispersion(coords[0], coords[1]) < 0)
    return
  callArtillery(coords[0], coords[1])
  eventbus_send("artilleryMap.quit")
}

let goBack = @() eventbus_send("artilleryMap.back")

function onShootShortcut(_) {
  if (canUseShortcuts())
    apply()
}


function onMapClick(evt) {
  if (evt.button == 1) {
    goBack()
    return
  }
  if (evt.button != 0)
    return
  let { l, t } = evt.targetRect
  mapCoords.set([(evt.screenX - l).tofloat() / mapSize, (evt.screenY - t).tofloat() / mapSize])
  if (shouldMapClickDoApply())
    apply()
}

function onPointerMove(evt) {
  let { x, y, target } = evt
  mapCoords.set(!evt.hit ? null
    : [(x - target.getScreenPosX()).tofloat() / mapSize, (y - target.getScreenPosY()).tofloat() / mapSize])
}


function moveCursorToMap() {
  if (move_mouse_cursor(MAP_KEY, false))
    mapCoords.set([0.5, 0.5])
}

function onMapAttach() {
  eventbus_subscribe("artilleryCallByShortcut", onShootShortcut)
  mapCoords.set(null)
  updateData()
  gui_scene.setInterval(UPDATE_PERIOD, updateData)
  
  deferOnce(moveCursorToMap)
}

function onMapDetach() {
  eventbus_unsubscribe("artilleryCallByShortcut", onShootShortcut)
  gui_scene.clearTimer(updateData)
}

let pointer = {
  key = MAP_KEY
  size = FLEX
  behavior = [Behaviors.Button, Behaviors.ProcessPointingInput]
  onClick = onMapClick
  onPointerMove
  onHover = @(isHovered) eventbus_send("artilleryMap.cursor", { isHidden = isHovered })
  onAttach = onMapAttach
  onDetach = onMapDetach
}

let shade = @(pos, size) { pos, size, rendObj = ROBJ_SOLID, color = shadeBackgroundColor }

function rangeShade() {
  let diameter = rangeDiameter.get()
  let [ax, ay] = avatarPos.get()
  let size = (mapSize * diameter + 0.5).tointeger()
  let x = (mapSize * ax - size / 2 + 0.5).tointeger()
  let y = (mapSize * ay - size / 2 + 0.5).tointeger()
  return {
    watch = [rangeDiameter, avatarPos]
    size = FLEX
    clipChildren = true
    children = [
      {
        pos = [x, y]
        size
        rendObj = ROBJ_IMAGE
        image = Picture("ui/map_radius.ddsx") 
        color = shadeBackgroundColor
      }
      y <= 0 ? null : shade(const [0, 0], [mapSize, y])
      y + size >= mapSize ? null : shade([0, y + size], [mapSize, mapSize - y - size])
      x <= 0 ? null : shade([0, y], [x, size])
      x + size >= mapSize ? null : shade([x + size, y], [mapSize - x - size, size])
    ]
  }
}

let arcPlaces = [
  { hplace = ALIGN_CENTER, rotate = 0 }
  { hplace = ALIGN_RIGHT, vplace = ALIGN_CENTER, rotate = 90 }
  { hplace = ALIGN_CENTER, vplace = ALIGN_BOTTOM, rotate = 180 }
  { vplace = ALIGN_CENTER, rotate = 270 }
]
let mkArcs = @(image, color) arcPlaces.map(@(p) {
  size = arcSize
  hplace = p?.hplace
  vplace = p?.vplace
  rendObj = ROBJ_IMAGE
  image
  color
  transform = { rotate = p.rotate }
})

let targetArcs = @() {
  watch = canCallArtillery
  size = FLEX
  children = [...mkArcs(Picture("ui/gameuiskin#artillery_target_arc_bg"), 0xFFFFFFFF), 
    ...mkArcs(Picture($"ui/gameuiskin#artillery_target_arc.svg:{arcSize}:{arcSize}:P"), 
      canCallArtillery.get() ? goodTextColor : badTextColor)]
}

function getTargetRadius(params) {
  if (!isPointAllowed.get())
    return INVALID_TARGET_RADIUS_METERS.tofloat() / params.mapSizeMeters * rangeDiameter.get()
  return params.isSuperArtillery ? params.superStrikeRadius / params.mapSizeMeters : dispersion.get()
}

function target() {
  let watch = [mapCoords, isPointAllowed, dispersion, rangeDiameter, artilleryMapParams]
  let coords = mapCoords.get()
  let params = artilleryMapParams.get()
  if (coords == null || params == null)
    return { watch }
  let size = (mapSize * getTargetRadius(params) + 0.5).tointeger() * 2
  let pos = [(mapSize * coords[0]).tointeger(), (mapSize * coords[1]).tointeger()]
  if (params.isSuperArtillery)
    return {
      key = "artilleryMapSuperTarget"
      watch
      pos
      size
      transform = { translate = [-size / 2, -size / 2] }
      rendObj = ROBJ_IMAGE
      image = Picture($"ui/gameuiskin#{params.iconSuperArtilleryZone}")
      color = superColor
      children = {
        size = superCenterSize
        hplace = ALIGN_CENTER
        vplace = ALIGN_CENTER
        rendObj = ROBJ_IMAGE
        image = Picture($"ui/gameuiskin#{params.iconSuperArtilleryTarget}")
        color = superColor
      }
    }
  let boxSize = max(size, targetMinSize) + 2 * arcOffset
  return {
    key = "artilleryMapTarget"
    watch
    pos
    size = boxSize
    transform = { translate = [-boxSize / 2, -boxSize / 2] }
    children = targetArcs
  }
}

let mapBg = @() {
  watch = hudMapBgColor
  size = FLEX
  rendObj = hudMapBgColor.get() == null ? null : ROBJ_SOLID
  color = toColor(hudMapBgColor.get() ?? 0)
}

let mapView = {
  size = mapSize
  hplace = ALIGN_CENTER
  vplace = ALIGN_CENTER
  children = [
    mapBg
    { key = "artilleryMapRender", size = FLEX, rendObj = ROBJ_TACTICAL_MAP }
    rangeShade
    target
    pointer
  ]
}

let mkText = @(text, font, ovr = {}) { rendObj = ROBJ_TEXT, text, font, color = activeTextColor }.__update(ovr)

let title = mkText(loc("hints/use_artillery"), fontsState.get("bigBold"))
let titleBlock = {
  hplace = ALIGN_CENTER
  pos = [0, -(1.3 * calc_comp_size(title)[1] + 0.5).tointeger()]
  children = title
}

function statusText() {
  let { isAvailable, isReady } = artilleryStatus.get()
  let locId = canCallArtillery.get() ? "artillery_strike/allowed"
    : !isAvailable ? "artillery_strike/crew_lost"
    : !isReady ? "artillery_strike/not_ready"
    : "artillery_strike/not_allowed"
  return mkText(loc(locId), fontsState.get("normal"), {
    watch = [canCallArtillery, artilleryStatus]
    hplace = ALIGN_CENTER
    color = canCallArtillery.get() ? goodTextColor : badTextColor
  })
}

let keyHintStyle = freeze({ place = "controlsCell" })
let mkKeyHint = @(shortcutId, locId) {
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  gap = keyGap
  children = [
    getHintContent("".concat("{{", shortcutId, "}}"), keyHintStyle)
    mkText(loc(locId), fontsState.get("normal"))
  ]
}

let applyHotkeys = is_dev_version() ? ["^Enter"] : null
let applyButton = @() {
  watch = canCallArtillery
  children = commonTextButton(loc("hotkeys/ID_SHOOT_ARTILLERY"), apply,
    { isEnabled = canCallArtillery.get(), hotkeys = applyHotkeys })
}

let actions = [
  { shortcutId = "ID_SHOOT_ARTILLERY", locId = "hotkeys/ID_SHOOT_ARTILLERY", button = applyButton }
  { shortcutId = "ID_CHANGE_ARTILLERY_TARGETING_MODE", locId = "hotkeys/ID_CHANGE_ARTILLERY_TARGETING_MODE",
    onClick = @() toggleShortcut("ID_CHANGE_ARTILLERY_TARGETING_MODE"), isModeSwitch = true }
  { locId = "mainmenu/btnCancel", onClick = goBack }
]

let controlsMargin = [px("12@sf/@pf"), 0, 0, 0]

function controls() {
  let { canSwitchMode = false, cancelShortcutId = null } = artilleryMapParams.get() ?? {}
  let shown = actions.filter(@(a) canSwitchMode || !a?.isModeSwitch)
  
  let hasShortcuts = canUseShortcuts() 
  return {
    watch = artilleryMapParams
    hplace = ALIGN_CENTER
    margin = controlsMargin
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    gap = hasShortcuts ? 4 * keyGap : null
    children = shown.map(@(a) !hasShortcuts ? (a?.button ?? commonTextButton(loc(a.locId), a.onClick))
      : mkKeyHint(a?.shortcutId ?? cancelShortcutId, a.locId))
  }
}

let bottomBlock = {
  key = "artilleryMapControls"
  size = FLEX_H
  pos = [0, panelH + blockGap]
  flow = FLOW_VERTICAL
  children = [statusText, controls]
}

let panel = @() {
  size = [panelW, panelH]
  hplace = ALIGN_CENTER
  pos = [0, panelTop]
  children = [
    ...commonBg({ image = "#ui/gameuiskin#option_select_odd", position = "1, 5", repeat = "expand" })
    titleBlock
    mapView
    bottomBlock
  ]
}

function onOutsideClick(evt) {
  if (evt.button < 2 && shouldMapClickDoApply())
    goBack()
}

return {
  size = FLEX
  rendObj = ROBJ_SOLID
  color = shadeBackgroundColor
  behavior = Behaviors.Button
  onClick = onOutsideClick
  
  children = [panel, @() mkGamercardTop({ skipDirPadNav = true }), battleVoiceChat]
}
