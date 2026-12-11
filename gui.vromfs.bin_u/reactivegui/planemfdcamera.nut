import "%rGui/planeCockpit/targetingPage/mfdTads.nut" as tads
import "%rGui/hudUnitType.nut" as hudUnitType
import "%rGui/opticAtgmSight.nut" as opticAtgmSight
import "%rGui/planeCockpit/targetingPage/mfdHeliCamera.nut" as heliStockCamera
import "%rGui/planeCockpit/targetingPage/mfdShkval.nut" as shkval
import "%rGui/planeCockpit/targetingPage/mfdPlatan.nut" as platan
import "%rGui/planeCockpit/targetingPage/mfdMig35Ols.nut" as mig35Ols
from "%rGui/airState.nut" import IsMfdSightHudVisible, MfdSightPosSize
from "%rGui/utils/builders.nut" import createScriptComponent
from "%rGui/planeCockpit/targetingPage/mfdLitening2.nut" import litening2, mfdCamLitening2SettingsUpd
from "%rGui/globals/ui_library.nut" import *

let { interop } = require("%rGui/globals/interop.nut")
let shkvalKa52 = require("%rGui/planeCockpit/targetingPage/mfdShkvalKa52.nut")
let cameraGuiCopies = Watched([])
interop.updateMfdCameraGuiCopies <- cameraGuiCopies

let f35Targeting = createScriptComponent("%rGui/planeCockpit/targetingPage/mfdF35Targeting.das", {
  font = Fonts.hud
  fontSize = 20
  lineWidth = 1.5
})

let j35Targeting = createScriptComponent("%rGui/planeCockpit/targetingPage/mfdJ35Targeting.das", {
  font = Fonts.hud
  fontSize = 20
  lineWidth = 1.5
})

let eurocopter = createScriptComponent("%rGui/planeCockpit/targetingPage/mfdCamEurocopter.das", {
  fontId = Fonts.hud
  fontScale = 1.0
  lineWidthScale = 1.0
})

let damocles = createScriptComponent("%rGui/planeCockpit/targetingPage/mfdDamocles.das", {
  fontId = Fonts.hud
  isMetricUnits = true
})

let mi35ACC = createScriptComponent("%rGui/planeCockpit/targetingPage/mfdMi35ACC.das", {
  fontId = Fonts.hud
  english = false
})
let mi35ACCEn = createScriptComponent("%rGui/planeCockpit/targetingPage/mfdMi35ACC.das", {
  fontId = Fonts.hud
  english = true
})

let atlis2 = createScriptComponent("%rGui/planeCockpit/targetingPage/mfdAtlis2.das", {
  fontId = Fonts.hud
  isMetricUnits = true
})

let atflir = createScriptComponent("%rGui/planeCockpit/targetingPage/mfdCamAtflir.das", {
  fontId = Fonts.hud
})

let lantirn = createScriptComponent("%rGui/planeCockpit/targetingPage/mfdCamLantirn.das", {
  fontId = Fonts.hud
})

let f4Agm65 = createScriptComponent("%rGui/planeCockpit/targetingPage/mfdF4Agm65Cam.das", @() {
  fontId = Fonts.hud
  vignette = Picture("!ui/gameuiskin#mfd_f4_agm65_vignetting_high.avif")
})

let oraoCam = createScriptComponent("%rGui/planeCockpit/targetingPage/mfdOraoTvCam.das", {
  fontId = Fonts.hud
})

let yak130Kab = createScriptComponent("%rGui/planeCockpit/weaponPage/mfdYak130Kab.das", {
  fontId = Fonts.ils31
})

let b52hEvs = createScriptComponent("%rGui/planeCockpit/targetingPage/mfdCamB52hEvs.das", {
  fontId = Fonts.hud
  fontScale = 1.0
  lineWidthScale = 1.0
})

let mfdCameraSetting = Watched({
  isShkval = false
  isShkvalKa52 = false
  isTads = false
  isTadsApache = false
  isPlatan = false
  isMig35Ols = false
  isDamocles = false
  isLitening2 = false
  isMi35 = false
  isMi35en = false
  isAtlis2 = false
  isAtflir = false
  isEurocopter = false
  isLantirn = false
  isF4Agm65 = false
  isOraoCam = false
  isB52hEvs = false
  isYak130Kab = false
  isF35Targeting = false
  isJ35Targeting = false
  isChina = false
  lineWidthScale = 1.0
  fontScale = 1.0
})

function mfdCameraSettingUpd(blk) {
  mfdCameraSetting.set({
    isShkval = blk.getBool("mfdCamShkval", false)
    isShkvalKa52 = blk.getBool("mfdCamShkvalKa52", false)
    isTads = blk.getBool("mfdCamTads", false)
    isTadsApache = blk.getBool("mfdCamTadsApache", false)
    isPlatan = blk.getBool("mfdCamPlatan", false)
    isMig35Ols = blk.getBool("mfdCamMig35Ols", false)
    isDamocles = blk.getBool("mfdCamDamocles", false)
    isLitening2 = blk.getBool("mfdCamLitening2", false)
    isMi35 = blk.getBool("mfdMi35", false)
    isMi35en = blk.getBool("mfdMi35en", false)
    isAtlis2 = blk.getBool("mfdCamAtlis2", false)
    isAtflir = blk.getBool("mfdCamAtflir", false)
    isEurocopter = blk.getBool("mfdCamEurocopter", false)
    isLantirn = blk.getBool("mfdCamLantirn", false)
    isF4Agm65 = blk.getBool("mfdCamF4Agm65", false)
    isOraoCam = blk.getBool("mfdCamOrao", false)
    isB52hEvs = blk.getBool("mfdCamB52hEvs", false)
    isYak130Kab = blk.getBool("mfdCamYak130Kab", false)
    isF35Targeting = blk.getBool("mfdCamF35Targeting", false)
    isJ35Targeting = blk.getBool("mfdJ35Targeting", false)
    isChina = blk.getBool("chinaLang", false)

    lineWidthScale = blk.getReal("mfdCamLineScale", 1.0)
    fontScale = blk.getReal("mfdCamFontScale", 1.0)
  })

  if (mfdCameraSetting.get().isLitening2)
    mfdCamLitening2SettingsUpd(blk)
}

let planeMfdCamera = @(width, height) function() {
  let {isShkval, isShkvalKa52, isTads, isTadsApache, lineWidthScale, fontScale, isPlatan, isMig35Ols, isDamocles, isLitening2,
    isMi35, isMi35en, isAtlis2, isAtflir, isEurocopter, isLantirn, isF4Agm65, isOraoCam, isB52hEvs, isYak130Kab, isF35Targeting, isJ35Targeting, isChina} = mfdCameraSetting.get()
  return {
    watch = mfdCameraSetting
    children = isShkval ? shkval(width, height, lineWidthScale, fontScale) :
    isShkvalKa52 ? shkvalKa52.root(width, height) :
    isTads ? tads.root(width, height, false) :
    isTadsApache ? tads.root(width, height, true) :
    isPlatan ? platan(width, height, isChina) :
    isMig35Ols ? mig35Ols(width, height) :
    isDamocles ? damocles(width, height) :
    isLitening2 ? litening2(width, height, fontScale, lineWidthScale) :
    isMi35 ? mi35ACC(width, height) :
    isMi35en ? mi35ACCEn(width, height) :
    isAtlis2 ? atlis2(width, height) :
    isAtflir ? atflir(width, height) :
    isEurocopter ? eurocopter(width, height) :
    isLantirn ? lantirn(width, height) :
    isF4Agm65 ? f4Agm65(width, height) :
    isOraoCam ? oraoCam(width, height) :
    isB52hEvs ? b52hEvs(width, height) :
    isYak130Kab ? yak130Kab(width, height) :
    isF35Targeting ? f35Targeting(width, height) :
    isJ35Targeting ? j35Targeting(width, height) :
    hudUnitType.isHelicopter() ? heliStockCamera : opticAtgmSight(width, height, 0, 0)
  }
}

let mfdCameraAt = @(x, y, width, height) {
  pos = [x, y]
  halign = ALIGN_LEFT
  valign = ALIGN_TOP
  size = SIZE_TO_CONTENT
  children = planeMfdCamera(width, height)
}

function planeMfdCameraSwitcher() {
  let watch = [IsMfdSightHudVisible, MfdSightPosSize, cameraGuiCopies]
  if (!IsMfdSightHudVisible.get())
    return { watch }

  let [x, y, width, height] = MfdSightPosSize.get()
  let primary = mfdCameraAt(x, y, width, height)
  let copies = []
  foreach (copy in cameraGuiCopies.get()) {
    let { source, destination } = copy
    if (source.x == x && source.y == y && source.z == width && source.w == height)
      copies.append(mfdCameraAt(destination.x, destination.y, destination.z, destination.w))
  }
  return copies.len() == 0 ? primary.__update({ watch }) : { watch, children = [primary, ...copies] }
}

return freeze({
  mfdCameraPage = @(pos, size) mfdCameraAt(pos[0], pos[1], size[0], size[1])
  planeMfdCameraSwitcher
  mfdCameraSettingUpd
  mfdCameraSetting
})
