from "%rGui/style/airHudStyle.nut" import hudFontHgt
from "%rGui/radarState.nut" import MfdRadarHideBkg, MfdRadarFontScale, MfdViewMode, IsCScopeVisible, IsBScopeVisible, IsEsm, ViewMode
from "%rGui/planeState/planeToolsState.nut" import CustomPages
from "%rGui/utils/cacheDasScriptForView.nut" import getDasScriptByPath
from "%rGui/radarButtons.nut" import isRadarButtonsVisible, isRadarFiltersButtonsVisible, filtersButtons
from "%rGui/hudState.nut" import unitType
from "dagor.math" import IPoint3
from "wt.behaviors" import ButtonExtendUpdatePress
from "%rGui/globals/ui_library.nut" import *

require("%rGui/radarZoom.nut")
let { radarButtonsAir, radarButtonsAirMinimized, radarButtonsHeliMinimized, radarButtonsHeli } = require("%rGui/radarButtons.nut")

let radarButtonsComps = {
  aircraft = radarButtonsAir
  helicopter = radarButtonsHeli
}

let radarButtonsCompsMinimized = {
  aircraft = radarButtonsAirMinimized
  helicopter = radarButtonsHeliMinimized
}

let radarOffsets = Computed(function() {
  if (radarButtonsComps?[unitType.get()] == null)
    return [0, 0]
  if (IsBScopeVisible.get() && ViewMode.get() == RadarViewMode.B_SCOPE_ROUND)
    return [hdpx(21), hdpx(-20)]
  if (IsEsm.get())
    return [0, 0]
  if (IsCScopeVisible.get())
    return [hdpx(-3), hdpx(-30)]
  return [0, 0]
})

function radarCanvas(color_watched, ovr = {}, handle_clicks = false) {
  let planeTargetPicture = Picture($"ui/gameuiskin#tws_filter_aircraft.svg")
  let helicopterTargetPicture = Picture($"ui/gameuiskin#tws_filter_helicopter.svg")
  let rocketTargetPicture = Picture($"ui/gameuiskin#tws_filter_ammunition.svg")
  return function() {
    let radarScriptDas = getDasScriptByPath("%rGui/radar.das")
    let radarHandleClick = DasFunction(radarScriptDas, "handle_click")
    let radarHandleDoubleClick = DasFunction(radarScriptDas, "handle_double_click")
    let radarHandlePress = DasFunction(radarScriptDas, "handle_press")
    let radarHandlePressEnd = DasFunction(radarScriptDas, "handle_press_end")
    let radarHandleMouseWheel = DasFunction(radarScriptDas, "handle_mouse_wheel")
    return {
      watch = [color_watched, radarOffsets]
      size = FLEX
      pos = radarOffsets.get()
      rendObj = ROBJ_DAS_CANVAS
      script = radarScriptDas
      drawFunc = "draw_radar_hud"
      setupFunc = "setup_radar_data"
      color = color_watched?.get()
      font = Fonts.hud
      fontSize = hudFontHgt

      hdpxBase = hdpx(1080)
      usePictureTargets = true
      planeTargetPicture
      helicopterTargetPicture
      rocketTargetPicture

      handleClicks = handle_clicks
      behavior = handle_clicks ? [ButtonExtendUpdatePress, Behaviors.Button, Behaviors.TrackMouse, Behaviors.JoystickScroll] : null
      skipDirPadNav = true
      onClick = handle_clicks ? function(evt){
        let elem = evt.target
        radarHandleClick(elem, evt.screenX, evt.screenY, evt.devId, evt.button)
      } : null
      onDoubleClick = handle_clicks ? function(evt){
        let elem = evt.target
        radarHandleDoubleClick(elem, evt.screenX, evt.screenY, evt.devId, evt.button)
      } : null
      onUpdatePress = handle_clicks ? function(evt){
        let elem = evt.target
        radarHandlePress(elem, evt.screenX, evt.screenY, evt.devId, evt.button)
      } : null
      onPressEnd = handle_clicks ? function(evt){
        let elem = evt.target
        radarHandlePressEnd(elem, evt.screenX, evt.screenY, evt.devId, evt.button)
      } : null

      function onJoystickScroll(evt) {
        let elem = evt.target
        const joystickSensetivity = 0.01
        let delta = -evt.delta.y * joystickSensetivity
        radarHandleMouseWheel(elem, evt.screenX, evt.screenY, delta)
      }
      function onMouseWheel(evt) {
        let elem = evt.target
        let delta = evt.button > 0.0 ? 1.0 : -1.0
        radarHandleMouseWheel(elem, evt.screenX, evt.screenY, delta)
      }
    }.__update(ovr)
  }
}


let radarHud = @(width, height, x, y, color_watched, ovr = {}, handle_clicks = false) @() {
  watch = [isRadarButtonsVisible, unitType, isRadarFiltersButtonsVisible]
  size = [width, height]
  pos = [x, y]
  children = [
    radarCanvas(color_watched, ovr, handle_clicks)
    isRadarButtonsVisible.get() ? radarButtonsComps?[unitType.get()] : radarButtonsCompsMinimized?[unitType.get()]
    isRadarFiltersButtonsVisible.get()
      ? filtersButtons(radarOffsets)
      : null
  ]
}

let targetFormTypes = {
  "triangle" : 1,
  "square" : 2
}

let beamShapes = {
  "beam" : 0,
  "caret" : 1
}

let customPages = {
  su27tactic = "%rGui/planeCockpit/radarPage/su27tactic.das"
  jas39radar = "%rGui/planeCockpit/radarPage/mfdJas39radar.das"
  jas39Eradar = "%rGui/planeCockpit/radarPage/mfdJas39Eradar.das"
  rafaelRadar = "%rGui/planeCockpit/radarPage/mfdRafaelRadar.das"
  typhoonRadar = "%rGui/planeCockpit/radarPage/mfdTyphoonRadar.das"
  su30Radar = "%rGui/planeCockpit/radarPage/mfdSu30Radar.das"
  fa18cRadarATTK = "%rGui/planeCockpit/radarPage/mfdfa18cRadarATTK.das"
  f106Radar = "%rGui/planeCockpit/radarPage/F106Radar.das"
  f4Radar = "%rGui/planeCockpit/radarPage/mfdF4Radar.das"
  mig25Radar = "%rGui/planeCockpit/radarPage/mfdMig25Radar.das"
  ka52Radar = "%rGui/planeCockpit/radarPage/mfdKa52Radar.das"
  mfdF102Radar = "%rGui/planeCockpit/radarPage/mfdF102Radar.das"
  f8eRadar = "%rGui/planeCockpit/radarPage/mfdF8eRadar.das"
  lightningRadar = "%rGui/planeCockpit/radarPage/mfdLightningRadar.das"
  mfdF15exRadar = "%rGui/planeCockpit/radarPage/mfdF15exRadar.das"
  mfdF35Radar = "%rGui/planeCockpit/radarPage/mfdF35Radar.das"
  mfdJ35Radar = "%rGui/planeCockpit/radarPage/mfdJ35Radar.das"
  mfdSu15Radar = "%rGui/planeCockpit/radarPage/mfdSu15Radar.das"
  mfdF3h2Radar = "%rGui/planeCockpit/radarPage/mfdF3h2Radar.das"
  f101Radar = "%rGui/planeCockpit/radarPage/F101Radar.das"
  mfdMirageF1Radar = "%rGui/planeCockpit/radarPage/mfdMirageF1Radar.das"
  mfdF1Radar = "%rGui/planeCockpit/radarPage/mfdF1Radar.das"
  mfdF104Radar = "%rGui/planeCockpit/radarPage/mfdF104Radar.das"
}

let radarSettings = Watched({
    pageName = ""
    lineWidth = 1.0
    lineColor = IPoint3(0, 255, 0)
    modeColor = IPoint3(0, 255, 0)
    verAngleColor = IPoint3(0, 255, 0)
    horAngleColor = IPoint3(0, 255, 0)
    scaleColor = IPoint3(0, 255, 0)
    targetColor = IPoint3(0, 255, 0)
    hideVerAngle = false
    hideHorAngle = false
    hideLaunchZone = false
    hideScale = false
    hideBeam = false
    hasAviaHorizont = false
    fontId = Fonts.hud
    fontSize = -1
    targetFormType = 0
    backgroundColor = IPoint3(0, 0, 0)
    textColor = IPoint3(0, 0, 0)
    radarBackgroundColor = IPoint3(0, 0, 0)
    radarScanColor = IPoint3(0, 0, 0)
    beamShape = 0
    netRowCnt = 0
    netColor = IPoint3(0, 255, 0)
    hideWeaponIndication = false
    showScanAzimuth = false
    cueHeights = false
    scriptPath = "%rGui/radar.das"
    centerRadar = false
    cueTopHeiColor = IPoint3(0, 255, 0)
    cueLowHeiColor = IPoint3(0, 255, 0)
    cueUndergroundColor = IPoint3(0, 255, 0)
    isMetricUnits = false
    radarModeNamesEnglish = false
    stretchFull = false
    cScopeIndicatorHeightMult = 1.0
    vignettePath = ""
    chinaLang = false
  })

function radarSettingsUpd(page_blk, chinaLangFromBlk = false) {
  let targetType = page_blk.getStr("targetForm", "")
  let beamType = page_blk.getStr("beamShape", "beam")
  let scriptType = page_blk.getStr("customRadar", "")
  radarSettings.set({
    pageName = page_blk.getStr("pageName", "")
    lineWidth = page_blk.getReal("lineWidth", 1.0)
    lineColor = page_blk.getIPoint3("lineColor", IPoint3(-1, -1, -1))
    modeColor = page_blk.getIPoint3("modeColor", IPoint3(-1, -1, -1))
    verAngleColor = page_blk.getIPoint3("verAngleColor", IPoint3(-1, -1, -1))
    horAngleColor = page_blk.getIPoint3("horAngleColor", IPoint3(-1, -1, -1))
    scaleColor = page_blk.getIPoint3("scaleColor", IPoint3(-1, -1, -1))
    targetColor = page_blk.getIPoint3("targetColor", IPoint3(-1, -1, -1))
    hideVerAngle = page_blk.getBool("hideVerAngle", false)
    hideHorAngle = page_blk.getBool("hideHorAngle", false)
    hideLaunchZone = page_blk.getBool("hideLaunchZone", false)
    hideScale = page_blk.getBool("hideScale", false)
    hideBeam = page_blk.getBool("hideBeam", false)
    hasAviaHorizont = page_blk.getBool("hasAviaHorizont", false)
    fontId = Fonts?[page_blk.getStr("font", "hud")] ?? Fonts.hud
    fontSize = page_blk.getInt("fontSize", -1)
    targetFormType = targetFormTypes?[targetType] ?? 0
    backgroundColor = page_blk.getIPoint3("backgroundColor", IPoint3(0, 0, 0))
    textColor = page_blk.getIPoint3("textColor", IPoint3(0, 0, 0))
    radarBackgroundColor = page_blk.getIPoint3("radarBackgroundColor", IPoint3(0, 0, 0))
    radarScanColor = page_blk.getIPoint3("radarScanColor", IPoint3(0, 0, 0))
    beamShape = beamShapes?[beamType] ?? 0
    netRowCnt = page_blk.getInt("netRowCnt", 0)
    netColor = page_blk.getIPoint3("netColor", IPoint3(-1, -1, -1))
    hideWeaponIndication = page_blk.getBool("hideWeaponIndication", false)
    showScanAzimuth = page_blk.getBool("showScanAzimuth", false)
    cueHeights = page_blk.getBool("showCueHeights", false)
    scriptPath = customPages?[scriptType] ?? "%rGui/radar.das"
    centerRadar = page_blk.getBool("centerRadar", false)
    cueTopHeiColor = page_blk.getIPoint3("cueTopHeiColor", IPoint3(-1, -1, -1))
    cueLowHeiColor = page_blk.getIPoint3("cueLowHeiColor", IPoint3(-1, -1, -1))
    cueUndergroundColor = page_blk.getIPoint3("cueUndergroundColor", IPoint3(-1, -1, -1))
    isMetricUnits = page_blk.getBool("isMetricUnits", false)
    radarModeNamesEnglish = page_blk.getBool("radarModeNamesEnglish", false)
    stretchFull = page_blk.getBool("stretchFull", false)
    cScopeIndicatorHeightMult = page_blk.getReal("cScopeIndicatorHeightMult", 1.0)
    vignettePath = page_blk.getStr("vignettePath", "")
    chinaLang = chinaLangFromBlk
  })
}

function mkRadarMfdCanvas(size, color_watched) {
  let { lineWidth, lineColor, modeColor, verAngleColor, scaleColor, hideBeam, hideLaunchZone, hideScale,
    hideHorAngle, hideVerAngle, horAngleColor, targetColor, fontId, hasAviaHorizont, targetFormType,
    backgroundColor, textColor, radarBackgroundColor, radarScanColor, beamShape, netRowCnt, netColor, hideWeaponIndication,
    cueHeights, fontSize, showScanAzimuth, scriptPath, centerRadar, cueTopHeiColor, cueLowHeiColor, cueUndergroundColor, isMetricUnits,
    radarModeNamesEnglish, stretchFull, cScopeIndicatorHeightMult, vignettePath, chinaLang } = radarSettings.get()
  return {
    size
    rendObj = ROBJ_DAS_CANVAS
    script = getDasScriptByPath(scriptPath)
    drawFunc = "draw_radar_hud"
    setupFunc = "setup_radar_data"
    color = color_watched.get()
    font = fontId
    fontSize = fontSize > 0 ? fontSize : (MfdRadarFontScale.get() > 0 ? MfdRadarFontScale.get() : size[1] / 512.0) * 30
    hideBackground = MfdRadarHideBkg.get()
    enableByMfd = true
    mode = MfdViewMode.get()
    lineWidth
    lineColor = lineColor.x < 0 ? color_watched.get() : Color(lineColor.x, lineColor.y, lineColor.z, 255)
    modeColor = modeColor.x < 0 ? color_watched.get() : Color(modeColor.x, modeColor.y, modeColor.z, 255)
    verAngleColor = verAngleColor.x < 0 ? color_watched.get() : Color(verAngleColor.x, verAngleColor.y, verAngleColor.z, 255)
    horAngleColor = horAngleColor.x < 0 ? color_watched.get() : Color(horAngleColor.x, horAngleColor.y, horAngleColor.z, 255)
    scaleColor = scaleColor.x < 0 ? color_watched.get() : Color(scaleColor.x, scaleColor.y, scaleColor.z, 255)
    targetColor = targetColor.x < 0 ? color_watched.get() : Color(targetColor.x, targetColor.y, targetColor.z, 255)
    hideBeam
    hideLaunchZone
    hideScale
    hideHorAngle
    hideVerAngle
    hasAviaHorizont
    targetFormType
    backgroundColor = Color(backgroundColor.x, backgroundColor.y, backgroundColor.z, 255)
    textColor = Color(textColor.x, textColor.y, textColor.z, 255)
    radarBackgroundColor = Color(radarBackgroundColor.x, radarBackgroundColor.y, radarBackgroundColor.z, 255)
    radarScanColor = Color(radarScanColor.x, radarScanColor.y, radarScanColor.z, 255)
    beamShape
    netRowCnt
    netColor = netColor.x < 0 ? color_watched.get() : Color(netColor.x, netColor.y, netColor.z, 255)
    hideWeaponIndication
    showScanAzimuth
    cueHeights
    centerRadar
    cueTopHeiColor = cueTopHeiColor.x < 0 ? Color(modeColor.x, modeColor.y, modeColor.z, 255) : Color(cueTopHeiColor.x, cueTopHeiColor.y, cueTopHeiColor.z, 255)
    cueLowHeiColor = cueLowHeiColor.x < 0 ? Color(modeColor.x, modeColor.y, modeColor.z, 255) : Color(cueLowHeiColor.x, cueLowHeiColor.y, cueLowHeiColor.z, 255)
    cueUndergroundColor = cueUndergroundColor.x < 0 ? Color(modeColor.x, modeColor.y, modeColor.z, 255) : Color(cueUndergroundColor.x, cueUndergroundColor.y, cueUndergroundColor.z, 255)
    isMetricUnits
    radarModeNamesEnglish
    stretchFull
    cScopeIndicatorHeightMult
    chinaLang
    vignette = vignettePath != "" ? Picture(vignettePath) : null
  }
}

let radarMfd = @(pos_and_size, color_watched) function() {
  let pageName = radarSettings.get().pageName
  let watch = [color_watched, MfdRadarHideBkg, MfdRadarFontScale, MfdViewMode, radarSettings]
  if (pageName != "")
    watch.append(CustomPages)
  let placements = pageName != "" ? CustomPages.get()?[pageName] : null
  if ((placements?.len() ?? 0) == 0) {
    watch.append(pos_and_size)
    let rect = pos_and_size.get()
    return {
      ...mkRadarMfdCanvas([rect.w, rect.h], color_watched)
      watch
      pos = [rect.x, rect.y]
    }
  }
  return {
    watch
    size = FLEX
    children = placements.map(function(rect) {
      let size = [rect.z, rect.w]
      return {
        pos = [rect.x, rect.y]
        size
        clipChildren = true
        children = mkRadarMfdCanvas(size, color_watched)
      }
    })
  }
}

function radarIndication(color_watched, handle_clicks = false) {
  return @(){
    watch = color_watched
    size = FLEX
    rendObj = ROBJ_DAS_CANVAS
    script = getDasScriptByPath("%rGui/radarIndication.das")
    drawFunc = "draw_radar_indication"
    setupFunc = "setup_data"
    color = color_watched.get()
    font = Fonts.hud
    fontSize = hudFontHgt
    handleClicks = handle_clicks
  }
}

function mlwsIndication(color_watched) {
  return @(){
    watch = color_watched
    size = FLEX
    rendObj = ROBJ_DAS_CANVAS
    script = getDasScriptByPath("%rGui/mlwsIndication.das")
    drawFunc = "draw_mlws_indication"
    setupFunc = "setup_data"
    color = color_watched.get()
  }
}

return freeze({
  radarHud
  radarCanvas
  radarIndication
  mlwsIndication
  radarMfd
  radarSettingsUpd
})
