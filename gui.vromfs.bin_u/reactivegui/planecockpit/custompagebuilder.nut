import "%rGui/planeCockpit/instrumentsPage/ah64FltPage.nut" as ah64Flt
import "%rGui/planeCockpit/weaponPage/ah64WpnPage.nut" as ah64Wpn
import "%rGui/planeCockpit/targetingPage/mfdSu27Pod.nut" as su27Pod
import "%rGui/planeCockpit/targetingPage/mfdPlatan.nut" as platan
import "%rGui/planeCockpit/targetingPage/mfdCamSu35Ols.nut" as su35Ols
import "%rGui/planeCockpit/targetingPage/mfdMig35Ols.nut" as mig35OlsPage
from "%rGui/planeCockpit/targetingPage/mfdLitening2.nut" import litening2
import "%rGui/planeCockpit/weaponPage/ef2000WpnPage.nut" as ef2000Wpn
import "%rGui/planeCockpit/instrumentsPage/planeAttitude.nut" as planeAttitude
import "%rGui/planeCockpit/instrumentsPage/BaeHawkFltPage.nut" as BaeHawkFlt
import "%rGui/planeCockpit/instrumentsPage/mfdF16cAttitude.nut" as f16cAttitude
import "%rGui/planeCockpit/instrumentsPage/mfdF15exHsiTews.nut" as f15exHsiTews
from "%rGui/utils/builders.nut" import createScriptComponentWithPos
from "%rGui/planeMfdCamera.nut" import mfdCameraPage
from "%rGui/planeState/planeToolsState.nut" import CustomPages, CustomPagesBlk
from "%rGui/planeCockpit/weaponPage/f15cWpnPage.nut" import f15cWpn, f15jWpn, f15exWpn
from "%rGui/planeCockpit/instrumentsPage/hsd.nut" import hsdSettings
from "%rGui/utils/cacheDasScriptForView.nut" import getDasScriptByPath, getCachedDasScriptByPath
from "%sqStdLibs/helpers/u.nut" import copy
from "dagor.math" import E3DCOLOR
from "dagor.debug" import logerr
from "%rGui/globals/ui_library.nut" import *

let inputByPageName = {}
const f35InputScript = "%rGui/planeCockpit/instrumentsPage/mfdF35Input_common.das"
const f35PageControls = {
  scriptPath = f35InputScript
  buttonBound = "get_f35_page_button_bound"
}
let f35PageInput = freeze({
  scriptPath = f35InputScript
  props = {
    click = "handle_f35_page_click", navAnchor = "get_f35_page_nav_anchor"
    menuEnabled = true
    controls = { ...f35PageControls, buttonCount = 4 }
  }
})
let j35PageInput = f35PageInput
let f35MfdProps = freeze({ font = Fonts.hud, fontSize = 20, lineWidth = 1.5 })
let controlsByName = {
  f35Controls = createScriptComponentWithPos(f35InputScript, {
    drawFunc = "draw_f35_resize_arrows", setupFunc = "setup_f35_controls", font = Fonts.hud, zOrder = 1
    menuEnabled = f35PageInput.props.menuEnabled
  })
  j35Controls = createScriptComponentWithPos(f35InputScript, {
    drawFunc = "draw_f35_resize_arrows", setupFunc = "setup_f35_controls", font = Fonts.hud, zOrder = 1
    menuEnabled = j35PageInput.props.menuEnabled
    useJ35Menu = true
  })
}

function wrapWithClip(buildPage) {
  return function(pos, size) {
    return {
      pos = [pos[0], pos[1]]
      size = [size[0], size[1]]
      clipChildren = true
      children = buildPage([0, 0], size)
    }
  }
}

let fa18cRadarAzEl = createScriptComponentWithPos("%rGui/planeCockpit/radarPage/mfdfa18cRadarAzEl.das", {
  fontId = Fonts.hud
})
let rafaleWpn = createScriptComponentWithPos("%rGui/planeCockpit/weaponPage/mfdRafaleWpn.das", { fontId = Fonts.hud })
let f18Wpn = createScriptComponentWithPos("%rGui/planeCockpit/weaponPage/mfdF18Wpn.das", { fontId = Fonts.ah64 })
let su30smWpn = createScriptComponentWithPos("%rGui/planeCockpit/weaponPage/mfdSu30smWpn.das", { fontId = Fonts.hud })
let f2aWpn = createScriptComponentWithPos("%rGui/planeCockpit/weaponPage/mfdF2aWpn.das", { fontId = Fonts.hud })

let mi35acc = createScriptComponentWithPos("%rGui/planeCockpit/targetingPage/mfdMi35ACC.das", { fontId = Fonts.hud })

let mi35accEn = createScriptComponentWithPos("%rGui/planeCockpit/targetingPage/mfdMi35ACC.das", { fontId = Fonts.hud, english = true })
let f5ThWpn = createScriptComponentWithPos("%rGui/planeCockpit/weaponPage/mfdF5ThWpn.das", { fontId = Fonts.hud})
let f5ThWpnDclt = createScriptComponentWithPos("%rGui/planeCockpit/weaponPage/mfdF5ThWpn.das", { fontId = Fonts.hud, declutter = true })
let fa18Engine = createScriptComponentWithPos("%rGui/planeCockpit/instrumentsPage/mfdFA18Engine.das", { fontId = Fonts.hud })
let europeanAviaHorizont = createScriptComponentWithPos("%rGui/planeCockpit/instrumentsPage/mfdEuropeanHorizont.das", { fontId = Fonts.hud, isMetricUnits = false })
const f35HorizontScript = "%rGui/planeCockpit/instrumentsPage/mfdF35Horizont.das"
let f35HorizontProps = freeze({
  fontId = Fonts.hud, fontSize = 20, lineWidth = 1.5
})
let f35Horizont = createScriptComponentWithPos(f35HorizontScript, f35HorizontProps)
inputByPageName.f35Horizont <- f35PageInput

const j35HorizontScript = "%rGui/planeCockpit/instrumentsPage/mfdJ35Horizont.das"
let j35HorizontProps = freeze({
  fontId = Fonts.hud, fontSize = 20
})
let j35Horizont = createScriptComponentWithPos(j35HorizontScript, @() {
  ...j35HorizontProps
  spdDevImage = Picture($"!ui/gameuiskin#mfd_speed.avif")
  altDevImage = Picture($"!ui/gameuiskin#mfd_altitude.avif")
})
inputByPageName.j35Horizont <- j35PageInput

const f35CompassScript = "%rGui/planeCockpit/instrumentsPage/mfdF35Compass.das"
let f35Compass = createScriptComponentWithPos(f35CompassScript, f35HorizontProps)
inputByPageName.f35Compass <- f35PageInput

const f35TopBarScript = "%rGui/planeCockpit/instrumentsPage/mfdF35TopBar.das"
let f35TopBarProps = freeze({ font = Fonts.hud, fontSize = 20, lineWidth = 1.0, click = "handle_page_click" })
let f35TopBar = createScriptComponentWithPos(f35TopBarScript, @() {
  ...f35TopBarProps
  planeIcon = Picture("!ui/gameuiskin#aircraft_icon_mfd.svg")
})
inputByPageName.f35TopBar <- { scriptPath = f35TopBarScript, props = f35TopBarProps, menuPage = "f35Menu" }

const f35MechScript = "%rGui/planeCockpit/instrumentsPage/mfdF35Mech.das"
let f35Mech = createScriptComponentWithPos(f35MechScript, @() {
  ...f35MfdProps
  planeIcon = Picture("!ui/gameuiskin#aircraft_icon_mfd.svg")
  planeSideIcon = Picture("!ui/gameuiskin#aircraft_icon_profile_side_mfd.svg:512:109")
})
inputByPageName.f35Mech <- f35PageInput

const f35FuelScript = "%rGui/planeCockpit/instrumentsPage/mfdF35Fuel.das"
let f35Fuel = createScriptComponentWithPos(f35FuelScript, f35MfdProps)
inputByPageName.f35Fuel <- f35PageInput

const f35MenuScript = "%rGui/planeCockpit/instrumentsPage/mfdF35Menu_common.das"
let f35MenuProps = freeze({
  ...f35MfdProps
  drawFunc = "render_f35_menu"
  setupFunc = "setup_f35_menu"
  click = "handle_f35_menu_click"
  navAnchor = "get_f35_page_nav_anchor"
  controls = {
    scriptPath = f35InputScript
    buttonBound = "get_f35_menu_button_bound"
    buttonCount = 12 + 1
  }
})
let f35Menu = createScriptComponentWithPos(f35MenuScript, f35MenuProps)
inputByPageName.f35Menu <- { scriptPath = f35InputScript, props = f35MenuProps }

function hsdiUnitIcons() { return {
  allyFighter = Picture($"!ui/gameuiskin#def_fighter_radar.svg:64:64")
  allyBomber = Picture($"!ui/gameuiskin#def_bomber_radar.svg:64:64")
  allyHelicopter = Picture($"!ui/gameuiskin#tws_filter_helicopter.svg:64:64")
  enemyFighter = Picture($"!ui/gameuiskin#def_fighter_radar.svg:64:64")
  enemyBomber = Picture($"!ui/gameuiskin#def_bomber_radar.svg:64:64")
  enemyHelicopter = Picture($"!ui/gameuiskin#tws_filter_helicopter.svg:64:64")
  allyTank = Picture($"!ui/gameuiskin#def_nato_ally_tank_radar.svg:64:64")
  allyTankDestroyer = Picture($"!ui/gameuiskin#def_nato_ally_tank_destroyer_radar.svg:64:64")
  allySpaa = Picture($"!ui/gameuiskin#def_nato_ally_spaa_radar.svg:64:64")
  allySam = Picture($"!ui/gameuiskin#def_nato_ally_sam_radar.svg:64:64")
  allyIfv = Picture($"!ui/gameuiskin#def_nato_ally_ifv_radar.svg:64:64")
  allyMlrs = Picture($"!ui/gameuiskin#def_nato_ally_mlrs_radar.svg:64:64")
  allyArtillery = Picture($"!ui/gameuiskin#def_nato_ally_artillery_radar.svg:64:64")
  allyTruck = Picture($"!ui/gameuiskin#def_nato_ally_truck_radar.svg:64:64")
  enemyTank = Picture($"!ui/gameuiskin#def_nato_enemy_tank_radar.svg:64:64")
  enemyTankDestroyer = Picture($"!ui/gameuiskin#def_nato_enemy_tank_destroyer_radar.svg:64:64")
  enemySpaa = Picture($"!ui/gameuiskin#def_nato_enemy_spaa_radar.svg:64:64")
  enemySam = Picture($"!ui/gameuiskin#def_nato_enemy_sam_radar.svg:64:64")
  enemyIfv = Picture($"!ui/gameuiskin#def_nato_enemy_ifv_radar.svg:64:64")
  enemyMlrs = Picture($"!ui/gameuiskin#def_nato_enemy_mlrs_radar.svg:64:64")
  enemyArtillery = Picture($"!ui/gameuiskin#def_nato_enemy_artillery_radar.svg:64:64")
  enemyTruck = Picture($"!ui/gameuiskin#def_nato_enemy_truck_radar.svg:64:64")
  allyShip = Picture($"!ui/gameuiskin#def_nato_ally_ship_radar.svg:64:64")
  allyBoat = Picture($"!ui/gameuiskin#def_nato_ally_boat_radar.svg:64:64")
  allyDestroyer = Picture($"!ui/gameuiskin#def_nato_ally_destroyer_radar.svg:64:64")
  allyCruiser = Picture($"!ui/gameuiskin#def_nato_ally_cruiser_radar.svg:64:64")
  allyBattleship = Picture($"!ui/gameuiskin#def_nato_ally_battleship_radar.svg:64:64")
  enemyShip = Picture($"!ui/gameuiskin#def_nato_enemy_ship_radar.svg:64:64")
  enemyBoat = Picture($"!ui/gameuiskin#def_nato_enemy_boat_radar.svg:64:64")
  enemyDestroyer = Picture($"!ui/gameuiskin#def_nato_enemy_destroyer_radar.svg:64:64")
  enemyCruiser = Picture($"!ui/gameuiskin#def_nato_enemy_cruiser_radar.svg:64:64")
  enemyBattleship = Picture($"!ui/gameuiskin#def_nato_enemy_battleship_radar.svg:64:64")
}}
const f35HsdiScript = "%rGui/planeCockpit/instrumentsPage/mfdF35Hsdi.das"
let f35Hsdi = createScriptComponentWithPos(f35HsdiScript, @() {
  ...f35MfdProps
  ...hsdiUnitIcons()
  drawFunc = "draw_radar_hud", setupFunc = "setup_radar_data"
  planeIcon = Picture($"!ui/gameuiskin#aircraft_icon_mfd.svg")
})
inputByPageName.f35Hsdi <- f35PageInput
const f35WpnScript = "%rGui/planeCockpit/weaponPage/mfdF35Wpn.das"
let f35Wpn = createScriptComponentWithPos(f35WpnScript, @() {
  ...f35MfdProps
  planeIcon = Picture("!ui/gameuiskin#aircraft_icon_mfd.svg")
  aamPic = Picture("!ui/gameuiskin#amraam_icon_mfd.svg:66:510")
  aim9Pic = Picture("!ui/gameuiskin#aim9_icon_mfd.svg:70:510")
  bombsPic = Picture("!ui/gameuiskin#bombs.svg")
  kabPic = Picture("!ui/gameuiskin#jdam_icon_mfd.svg:93:510")
  gbuPic = Picture("!ui/gameuiskin#gbu_icon_mfd.svg:76:510")
  rocketsPic = Picture("!ui/gameuiskin#rockets.svg")
  ptbPic = Picture("!ui/gameuiskin#ptb.svg")
  sdbPic = Picture("!ui/gameuiskin#gbu_39_53_icon_mfd.svg:93:510")
})
inputByPageName.f35Wpn <- f35PageInput

inputByPageName.f35Radar <- f35PageInput.__merge({ scriptPath = "%rGui/planeCockpit/radarPage/mfdF35Radar.das" })
inputByPageName.f35Targeting <- f35PageInput.__merge({ scriptPath = "%rGui/planeCockpit/targetingPage/mfdF35Targeting.das" })
inputByPageName.f35Map <- f35PageInput.__merge({
  props = f35PageInput.props.__merge({
    click = "handle_f35_map_click"
    controls = { ...f35PageControls, buttonBound = "get_f35_map_button_bound", buttonCount = 6 }
  })
})
inputByPageName.f35Rwr <- f35PageInput

inputByPageName.j35Radar <- j35PageInput.__merge({ scriptPath = "%rGui/planeCockpit/radarPage/mfdJ35Radar.das" })
inputByPageName.j35Targeting <- j35PageInput.__merge({ scriptPath = "%rGui/planeCockpit/targetingPage/mfdJ35Targeting.das" })
inputByPageName.j35Rwr <- j35PageInput

const j35MechScript = "%rGui/planeCockpit/instrumentsPage/mfdJ35Mech.das"
let j35Mech = createScriptComponentWithPos(j35MechScript, @() {
  ...f35MfdProps
  planeIcon = Picture("!ui/gameuiskin#aircraft_v2_icon_mfd.svg")
})
inputByPageName.j35Mech <- j35PageInput

const j35WpnScript = "%rGui/planeCockpit/weaponPage/mfdJ35Wpn.das"
let j35Wpn = createScriptComponentWithPos(j35WpnScript, @() {
  ...f35MfdProps
  planeIcon = Picture("!ui/gameuiskin#aircraft_v2_icon_mfd.svg")
  aamPic = Picture("!ui/gameuiskin#amraam_icon_mfd.svg:66:510")
  aim9Pic = Picture("!ui/gameuiskin#aim9_icon_mfd.svg:70:510")
  bombsPic = Picture("!ui/gameuiskin#bombs.svg")
  kabPic = Picture("!ui/gameuiskin#jdam_icon_mfd.svg:93:510")
  gbuPic = Picture("!ui/gameuiskin#gbu_icon_mfd.svg:76:510")
  rocketsPic = Picture("!ui/gameuiskin#rockets.svg")
  ptbPic = Picture("!ui/gameuiskin#ptb.svg")
  sdbPic = Picture("!ui/gameuiskin#gbu_39_53_icon_mfd.svg:93:510")
})
inputByPageName.j35Wpn <- j35PageInput

const j35CompassScript = "%rGui/planeCockpit/instrumentsPage/mfdJ35Compass.das"
let j35Compass = createScriptComponentWithPos(j35CompassScript, f35HorizontProps)
inputByPageName.j35Compass <- {
  ...j35PageInput
  props = {
    ...j35PageInput.props
    click = "handle_j35_compass_click"
    controls = { ...j35PageInput.props.controls, buttonBound = "get_j35_compass_button_bound" }
  }
}

const j35FuelScript = "%rGui/planeCockpit/instrumentsPage/mfdJ35Fuel.das"
let j35Fuel = createScriptComponentWithPos(j35FuelScript, f35MfdProps)
inputByPageName.j35Fuel <- j35PageInput

const j35HsdiScript = "%rGui/planeCockpit/instrumentsPage/mfdJ35Hsdi.das"
let j35Hsdi = createScriptComponentWithPos(j35HsdiScript, @() {
  ...f35MfdProps
  ...hsdiUnitIcons()
  drawFunc = "draw_radar_hud", setupFunc = "setup_radar_data"
  planeIcon = Picture($"!ui/gameuiskin#aircraft_v2_icon_mfd.svg")
})
inputByPageName.j35Hsdi <- j35PageInput

const j35TopBarScript = "%rGui/planeCockpit/instrumentsPage/mfdJ35TopBar.das"
let j35TopBar = createScriptComponentWithPos(j35TopBarScript, @() {
  ...f35TopBarProps
  planeIcon = Picture("!ui/gameuiskin#aircraft_v2_icon_mfd.svg")
})
inputByPageName.j35TopBar <- { scriptPath = j35TopBarScript, props = f35TopBarProps, menuPage = "j35Menu" }

const j35MenuScript = "%rGui/planeCockpit/instrumentsPage/mfdJ35Menu_common.das"
let j35MenuProps = freeze({ ...f35MenuProps, drawFunc = "render_j35_menu", setupFunc = "setup_j35_menu" })
let j35Menu = createScriptComponentWithPos(j35MenuScript, j35MenuProps)
inputByPageName.j35Menu <- { scriptPath = f35InputScript, props = j35MenuProps }

let mfdYak130Horizont = createScriptComponentWithPos("%rGui/planeCockpit/instrumentsPage/MfdYak130Horizont.das", @() { fontId = Fonts.ils31, fontSize = 16, horMask = Picture($"!ui/gameuiskin#mfd_horizont_mask_2.avif") })
let mfdYak130Compass = createScriptComponentWithPos("%rGui/planeCockpit/instrumentsPage/mfdYak130Compass.das", { fontId = Fonts.ils31, fontSize = 16 })
let mfdYak130Kab = createScriptComponentWithPos("%rGui/planeCockpit/weaponPage/mfdYak130Kab.das", { fontId = Fonts.ils31, fontSize = 16 })
let mfdMig21Radar = createScriptComponentWithPos("%rGui/planeCockpit/radarPage/mfdMig21Radar.das", {
  fontId = Fonts.ussr_ils
})
let mfdF102Radar = createScriptComponentWithPos("%rGui/planeCockpit/radarPage/mfdF102Radar.das", {
  fontId = Fonts.hud
})
let mfdMig29additionalAH = createScriptComponentWithPos("%rGui/planeCockpit/instrumentsPage/mfdMig29additionalAH.das", @() { fontId = Fonts.hud, fontSize = 14, horMask = Picture($"!ui/gameuiskin#mfd_horizont_mask.avif") })
let m346FaWpn = createScriptComponentWithPos("%rGui/planeCockpit/weaponPage/mfdM346FaWpn.das", { fontId = Fonts.hud })
let yak130Wpn = createScriptComponentWithPos("%rGui/planeCockpit/weaponPage/mfdYak130Wpn.das", @() {
  fontId = Fonts.hud
  stationFontId = Fonts.ils31
  aamPic = Picture($"!ui/gameuiskin#aam.svg")
  aamBgPic = Picture($"!ui/gameuiskin#aam_bg.svg")
  bombsPic = Picture($"!ui/gameuiskin#bombs.svg")
  bombsBgPic = Picture($"!ui/gameuiskin#bombs_bg.svg")
  rocketsPic = Picture($"!ui/gameuiskin#rockets.svg")
  rocketsBgPic = Picture($"!ui/gameuiskin#rockets_bg.svg")
  kabPic = Picture($"!ui/gameuiskin#kab.svg")
  kabBgPic = Picture($"!ui/gameuiskin#kab_bg.svg")
  ptbPic = Picture($"!ui/gameuiskin#ptb.svg")
  yakPic = Picture($"ui/gameuiskin#yak_130.svg:400:483")
})
let mfdOraoInstruments = createScriptComponentWithPos("%rGui/planeCockpit/instrumentsPage/mfdOraoInstruments.das", { fontId = Fonts.hud })
let mfdOraoHorizonCompass = createScriptComponentWithPos("%rGui/planeCockpit/instrumentsPage/mfdOraoHorizonCompass.das", @() { fontId = Fonts.hud, horMask = Picture($"!ui/gameuiskin#mfd_f4_agm65.avif") })
let mfdOraoEngineSmall = createScriptComponentWithPos("%rGui/planeCockpit/instrumentsPage/mfdOraoEngineSmall.das", { fontId = Fonts.hud })
let z19Eng = createScriptComponentWithPos("%rGui/planeCockpit/instrumentsPage/mfdZ19Eng.das", { fontId = Fonts.hud })
let z19Pfd = createScriptComponentWithPos("%rGui/planeCockpit/instrumentsPage/mfdZ19Pfd.das", @() { fontId = Fonts.hud, horMask = Picture($"!ui/gameuiskin#mfd_horizont_mask.avif") })
let mfdMig29Horizont = createScriptComponentWithPos("%rGui/planeCockpit/instrumentsPage/mfdMig29Horizont.das", {
  fontId = Fonts.ils31, fontSize = 16
})
let mfdSu35J16Horizon = createScriptComponentWithPos("%rGui/planeCockpit/instrumentsPage/mfdSu35J16Horizon.das", @() {
  fontId = Fonts.ils31, fontSize = 14,
  altDevImage = Picture($"!ui/gameuiskin#mfd_altitude.avif"),
  spdDevImage = Picture($"!ui/gameuiskin#mfd_speed.avif"),
  varioDevImage = Picture($"!ui/gameuiskin#mfd_vario.avif"),
  horMask = Picture($"!ui/gameuiskin#mfd_horizont_mask.avif")
})
let mfdMigCompass = createScriptComponentWithPos("%rGui/planeCockpit/instrumentsPage/mfdMigCompass.das", {
  fontId = Fonts.ils31, fontSize = 16
})
let mfdKa52Wpn = createScriptComponentWithPos("%rGui/planeCockpit/weaponPage/mfdKa52Wpn.das", {
  fontId = Fonts.ils31
})
let f15exTopBar = createScriptComponentWithPos("%rGui/planeCockpit/instrumentsPage/mfdF15exTopBar.das", { fontId = Fonts.ah64, fontSize = 21 })
function mfdKa52Compass(pos, size) {
  return {
    rendObj = ROBJ_DAS_CANVAS
    pos
    size
    script = getDasScriptByPath("%rGui/planeCockpit/instrumentsPage/mfdKa52Compass.das")
    drawFunc = "render"
    setupFunc = "setup"
    fontId = Fonts.ils31
  }
}

function f5ThAviaHorizont(pos, size) {
  return {
    rendObj = ROBJ_DAS_CANVAS
    pos
    size
    script = getDasScriptByPath("%rGui/planeCockpit/instrumentsPage/mfdF5thHorizont.das")
    drawFunc = "draw"
    setupFunc = "setup"
    horMask = Picture($"!ui/gameuiskin#mfd_horizont_mask.avif")
    font = Fonts.hud
  }
}

function f5ThEngine(pos, size) {
  return {
    pos
    size
    children = [
      {
        rendObj = ROBJ_DAS_CANVAS
        size = const [ph(75), ph(50)]
        script = getDasScriptByPath("%rGui/planeCockpit/instrumentsPage/mfdF5thHorizont.das")
        drawFunc = "draw_small"
        setupFunc = "setup"
        horMask = Picture($"!ui/gameuiskin#mfd_horizont_mask.avif")
        font = Fonts.hud
        fontSize = 16
      }
      {
        rendObj = ROBJ_DAS_CANVAS
        size = const [ph(75), ph(50)]
        pos = const [0, ph(50)]
        script = getDasScriptByPath("%rGui/planeCockpit/instrumentsPage/mfdF5thEngine.das")
        drawFunc = "draw"
        setupFunc = "setup"
        font = Fonts.hud
        fontSize = 16
        rpmTex = Picture($"!ui/gameuiskin#mfd_f_5th_rpm.avif")
        temperatureTex = Picture($"!ui/gameuiskin#mfd_f_5th_temperature.avif")
      }
    ]
  }
}

let mfdKa52Instruments = createScriptComponentWithPos("%rGui/planeCockpit/instrumentsPage/mfdKa52Instruments.das",
 @() {
  fontId = Fonts.hud
  horMask = Picture($"!ui/gameuiskin#mfd_horizont_mask.avif")
})

let mi35flt = createScriptComponentWithPos("%rGui/planeCockpit/instrumentsPage/mfdMi35FLT.das",
 @() {
  fontId = Fonts.hud
  horMask = Picture($"!ui/gameuiskin#mfd_horizont_mask_circular.avif")
})
let mi35fltEn = createScriptComponentWithPos("%rGui/planeCockpit/instrumentsPage/mfdMi35FLT.das",
 @() {
  fontId = Fonts.hud
  horMask = Picture($"!ui/gameuiskin#mfd_horizont_mask_circular.avif")
  english = true
})

function su30Devices(pos, size) {
  return {
    rendObj = ROBJ_DAS_CANVAS
    pos
    size
    script = getDasScriptByPath("%rGui/planeCockpit/instrumentsPage/mfdSu30devices.das")
    drawFunc = "draw"
    setupFunc = "setup"
    altDevImage = Picture($"!ui/gameuiskin#mfd_altitude.avif")
    spdDevImage = Picture($"!ui/gameuiskin#mfd_speed.avif")
    varioDevImage = Picture($"!ui/gameuiskin#mfd_vario.avif")
    horMask = Picture($"!ui/gameuiskin#mfd_horizont_mask.avif")
  }
}

function su30RadarElevation(pos, size) {
  return {
    rendObj = ROBJ_DAS_CANVAS
    pos
    size
    script = getDasScriptByPath("%rGui/planeCockpit/radarPage/mfdSu30Radar.das")
    drawFunc = "draw_radar_hud"
    setupFunc = "setup_radar_data"
    color = Color(10, 202, 10, 250)
    isElevationMode = true
    font = Fonts.hud
  }
}



function yellow(pos, size) {
  return {
    rendObj = ROBJ_SOLID
    pos = pos
    size = size
    color = Color(255, 255, 0)
  }
}

function red(pos, size) {
  return {
    rendObj = ROBJ_SOLID
    pos = pos
    size = size
    color = Color(255, 0, 0)
  }
}

function blue(pos, size) {
  return {
    rendObj = ROBJ_SOLID
    pos = pos
    size = size
    color = Color(0, 0, 255)
  }
}

function hsiPage(pos, size) {
  return {
    pos
    size
    rendObj   = ROBJ_DAS_CANVAS
    script    = getDasScriptByPath("%rGui/planeCockpit/instrumentsPage/hsi.das")
    drawFunc  = "render"
    setupFunc = "setup"
    lineColor = E3DCOLOR(0xFFFFFFFF)
    fontId    = Fonts.hud
    fontSize  = 14
    lineWidth = 1.5
  }
}

let mfdCamPlatan = @(pos, size) {
  pos
  size
  children = platan(size[0], size[1], CustomPagesBlk.get()?.mfdCamPlatan?.chinaLang ?? false)
}

let mfdCamSu35Ols = @(pos, size) {
  pos
  size
  children = su35Ols(size[0], size[1])
}

let mfdCamMig35Ols = @(pos, size) {
  pos
  size
  children = mig35OlsPage(size[0], size[1])
}

let pageByName = {
  yellow,
  red,
  blue,
  ah64Flt,
  ah64Wpn,
  f15cWpn,
  su27Pod,
  f15jWpn,
  f15exWpn,
  ef2000Wpn,
  rafaleWpn,
  fa18cRadarAzEl,
  su30Devices,
  f18Wpn,
  su30smWpn,
  su30RadarElevation,
  planeAttitude,
  f2aWpn,
  mi35acc,
  mi35flt,
  mfdKa52Instruments,
  mi35accEn,
  mi35fltEn,
  f5ThWpn,
  f5ThWpnDclt,
  f5ThAviaHorizont,
  f5ThEngine,
  BaeHawkFlt,
  fa18Engine,
  europeanAviaHorizont,
  f35Horizont = wrapWithClip(f35Horizont),
  f35Compass = wrapWithClip(f35Compass),
  f35TopBar,
  j35TopBar,
  mfdMig29additionalAH,
  m346FaWpn,
  yak130Wpn,
  mfdYak130Horizont,
  mfdYak130Compass,
  mfdYak130Kab,
  mfdMig21Radar,
  mfdF102Radar,
  hsiPage,
  mfdCamPlatan,
  mfdCamSu35Ols,
  mfdCamMig35Ols,
  mfdCamLitening2 = @(pos, size) {
    pos
    size
    children = litening2(size[0], size[1], 1.0, 1.0)
  },
  f35Targeting = mfdCameraPage,
  j35Targeting = mfdCameraPage,
  f16cAttitude,
  mfdOraoInstruments,
  mfdOraoHorizonCompass,
  mfdOraoEngineSmall,
  z19Eng,
  z19Pfd,
  mfdMig29Horizont,
  mfdSu35J16Horizon,
  mfdMigCompass,
  mfdKa52Compass,
  mfdKa52Wpn,
  f15exTopBar,
  f15exHsiTews,
  f35Mech = wrapWithClip(f35Mech),
  f35Fuel = wrapWithClip(f35Fuel),
  f35Menu = wrapWithClip(f35Menu),
  f35Wpn = wrapWithClip(f35Wpn),
  f35Hsdi = wrapWithClip(f35Hsdi),
  j35Horizont = wrapWithClip(j35Horizont),
  j35Mech = wrapWithClip(j35Mech),
  j35Wpn = wrapWithClip(j35Wpn),
  j35Compass = wrapWithClip(j35Compass),
  j35Hsdi = wrapWithClip(j35Hsdi),
  j35Fuel = wrapWithClip(j35Fuel),
  j35Menu = wrapWithClip(j35Menu),
}

function customPageSettingsUpd(page_blk) {
  let pageName = page_blk?.pageName ?? ""
  if (pageName != "") {
    CustomPagesBlk.mutate(@(v) v[pageName] <- copy(page_blk))
  }
}

let getMfdPageInput = @(name) inputByPageName?[name]

function getMfdInputRegions(view) {
  let regions = clone view.displays
  let menuDisplay = view.displays.findvalue(@(display) getMfdPageInput(display?.customPageName)?.menuPage != null)
  let menuPage = getMfdPageInput(menuDisplay?.customPageName)?.menuPage
  if (menuPage == null)
    return regions
  let script = getCachedDasScriptByPath(f35InputScript)
  if (script == null)
    return regions
  let getBound = DasFunction(script, "get_f35_menu_bound")
  let getDisplayIndex = DasFunction(script, "get_f35_menu_display_index")
  for (local group = 0; group < 4; group++) {
    let x = getBound(group, 0)
    if (x < 0)
      continue
    let y = getBound(group, 1)
    let width = getBound(group, 2)
    let height = getBound(group, 3)
    regions.append({
      key = $"{menuPage}_{group}"
      displayIndex = getDisplayIndex(group)
      customPageName = menuPage
      isHidden = false
      textureArea = [x / view.textureWidth, y / view.textureHeight,
        (x + width) / view.textureWidth, (y + height) / view.textureHeight]
    })
  }
  return regions
}

function mfdCustomPages() {
  let pages = []
  let customPages = CustomPages.get()
  let pageBlks = CustomPagesBlk.get()
  let metricUnits = hsdSettings.get().metricUnits

  foreach (name, placements in customPages) {
    if (name in controlsByName)
      continue
    let input = getMfdPageInput(name)
    if (input != null)
      getDasScriptByPath(input.scriptPath)
    let buildPage = pageByName?[name]
    if (buildPage == null) {
      if (input == null)
        logerr($"MFD custom page not found: {name}")
      continue
    }

    let blk = pageBlks?[name]
    foreach (pos in placements) {
      let page = buildPage([pos.x, pos.y], [pos.z, pos.w])
      if (blk != null)
        page.blk <- blk
      pages.append(page)
    }
  }
  foreach (name, buildControls in controlsByName)
    foreach (pos in customPages?[name] ?? [])
      pages.append(buildControls([pos.x, pos.y], [pos.z, pos.w]).__update({ metricUnits }))

  return {
    watch = [CustomPages, CustomPagesBlk, hsdSettings]
    size = FLEX
    children = pages
  }
}

return freeze({ mfdCustomPages, customPageSettingsUpd, getMfdPageInput, getMfdInputRegions })
