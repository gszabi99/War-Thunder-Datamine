import "DataBlock" as DataBlock
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler, get_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/clientState/clientStates.nut" import isInMenu
from "%appGlobals/dmViewer/hitsAnalysisScreenState.nut" import setHitsAnalysisField
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, whenNoModals
from "%scripts/dargTooltipBridge.nut" import showDargTooltip, hideDargTooltip
from "%scripts/unit/unitInfo.nut" import getUnitIcon, getUnitName, getUnitCountry, getUnitCountryIcon
from "%scripts/time.nut" import secondsToTimeSimpleString
from "%scripts/slotbar/playerCurUnit.nut" import setShowUnit, getShowedUnit
from "%scripts/utils/genericTooltipTypes.nut" import getTooltipType
from "%scripts/weaponry/bulletsInfo.nut" import getBulletSetNameByBulletName, getBulletsSetData, getBulletsSearchName, getModificationBulletsEffect
from "%scripts/weaponry/weaponryPresets.nut" import getWeaponParamsByWeaponBlkPath
from "%scripts/weaponry/weaponryInfo.nut" import getWeaponNameByBlkPath
from "%scripts/matchingRooms/sessionLobbyState.nut" import hasSessionInLobby
from "%scripts/hangar/backgroundModelHint.nut" import initBackgroundModelHint, updateBackgroundModelHint
from "string" import format
from "math" import floor
from "hangar" import hangar_set_dm_viewer_mode, DM_VIEWER_NONE
from "replays" import on_parse_replay, get_parsed_replay, get_replay_info, repeat_shot_from_blk, on_parse_temp_replay, get_temp_replay_info, get_replay_hits_dir
  , set_replay_hits_mode, on_update_loaded_model, restore_loaded_model
from "dagor.localize" import doesLocTextExist
from "unitCalculcation" import calculate_tank_bullet_parameters
from "%scripts/dagui_library.nut" import *
from "%scripts/weaponry/weaponryPresetsWndState.nut" import isPresetsWndReserved

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

let bulletInfoCache = {}

function getBulletInfo(unit, hit) {
  let key = $"{hit.offenderObject}{hit.weapon}{hit.ammo}{hit.ammoNo}"
  if (key in bulletInfoCache)
    return bulletInfoCache[key]

  if (hit?.supportGun == true) {
    bulletInfoCache[key] <- {
      bulletDesc = loc("multiplayer/artillery")
      isSupport = true
    }
    return bulletInfoCache[key]
  }

  let weaponBlk = DataBlock()
  weaponBlk.tryLoad(hit.weapon) 

  if (weaponBlk?.rocketGun == true || weaponBlk?.bombGun == true || weaponBlk?.torpedoGun == true) {
    let bulletName = getWeaponNameByBlkPath(hit.weapon)
    bulletInfoCache[key] <- {
      bulletDesc = doesLocTextExist(bulletName) ? loc(bulletName) : loc($"weapons/{bulletName}/short", "")
      isRocketOrBomb = true
    }
    return bulletInfoCache[key]
  }

  if (weaponBlk?.drawRocketInBullet == true) {
    let bullets = weaponBlk.getAllByName("bullet")
    for (local i = 0; i < weaponBlk.blockCount(); i++)
      bullets.extend(weaponBlk.getBlock(i).getAllByName("bullet"))

    let rocketName = bullets.findvalue(@(bullet) bullet.bulletType == hit.ammoType)?.bulletName
    if (!rocketName) {
      bulletInfoCache[key] <- {
        bulletDesc = ""
      }
      return bulletInfoCache[key]
    }
    local bulletDesc = doesLocTextExist(rocketName) ? loc(rocketName) : loc($"weapons/{rocketName}/short", "")
    if (hit.isSecond) {
      let rocketPartName = weaponBlk.bullet.rocket?.bulletName
      if (rocketPartName != null) {
        let rocketPartDesc = doesLocTextExist(rocketPartName) ? loc(rocketPartName) : loc($"weapons/{rocketPartName}/short", "")
        bulletDesc = $"{bulletDesc} ({rocketPartDesc})"
      }
    }

    bulletInfoCache[key] <- {
      bulletDesc
      isRocketInBullet = true
      bulletSetName = getBulletSetNameByBulletName(unit, rocketName)
    }
    return bulletInfoCache[key]
  }

  let ammoType = hit.ammo != "" ? hit.ammo : hit.ammoType
  let bulletSetName = getBulletSetNameByBulletName(unit, ammoType)
  let bulletsSet = getBulletsSetData(unit, bulletSetName ?? ammoType)

  let isBulletBelt = bulletsSet?.isBulletBelt ?? ((weaponBlk?.bullets ?? -1) > 1)

  if (!isBulletBelt) {
    bulletInfoCache[key] <- {
      bulletDesc = doesLocTextExist(hit.ammo) ? loc(hit.ammo) : loc($"weapons/{hit.ammo}/short", "")
      isBulletBelt
      bulletSetName = bulletSetName ?? ""
    }
    return bulletInfoCache[key]
  }

  let bullets = weaponBlk.getAllByName("bullet")
  for (local i = 0; i < weaponBlk.blockCount(); i++)
    bullets.extend(weaponBlk.getBlock(i).getAllByName("bullet"))

  if (bullets.len() == 0) {
    bulletInfoCache[key] <- {
      bulletDesc = ""
    }
    return bulletInfoCache[key]
  }

  let bullet = bullets.findvalue(@(v) v.bulletType == hit.ammoType)
  if (bullet == null) {
    bulletInfoCache[key] <- {
      bulletDesc = ""
    }
    return bulletInfoCache[key]
  }

  let bulletSet = DataBlock()
  bulletSet.setFrom(bullet)

  bulletInfoCache[key] <- {
    bulletName = hit.ammoType
    bulletDesc = $"{format(loc("caliber/mm"), bullet.caliber * 1000)} {loc($"{hit.ammoType}/name/short")}"
    isBulletBelt
    bulletSet
    bulletsSet
  }
  return bulletInfoCache[key]
}

function restoreState() {
  hangar_set_dm_viewer_mode(DM_VIEWER_NONE)
  set_replay_hits_mode(false)
  restore_loaded_model()
}

let HitsAnalysis = class (BaseGuiHandlerWT) {
  wndType = handlerType.BASE
  sceneBlkName = "%gui/dmViewer/hitsAnalysisDargShell.blk"

  hitsData = null
  owners = null
  shots = null
  ediff = null
  selectedHit = null

  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "hitsAnalysis" }]

  function initScreen() {
    this.setSceneTitle(loc("hitsAnalisys"))
    initBackgroundModelHint(this)
    let { hitsData } = this
    this.owners = ["offender", "victim"].filter(@(role) hitsData.findindex(@(v) v.damageRole == role) != null)
    setHitsAnalysisField("owners",
      this.owners.map(@(role) loc(role == "offender" ? "hitsAnalisys/myHits" : "hitsAnalisys/enemyHits")))
    set_replay_hits_mode(true)
    this.selectOwner(0)
    isPresetsWndReserved.set(true)
  }

  function selectOwner(ownerIdx) {
    let damageRole = this.owners?[ownerIdx]
    let diff = this.ediff
    this.shots = this.hitsData.filter(@(v) v.damageRole == damageRole)
      .map(function(hit) {
        let offenderUnit = getAircraftByName(hit.offenderObject)
        if (!offenderUnit)
          return null
        let unit = getAircraftByName(hit.object)
        let { bulletDesc } = getBulletInfo(offenderUnit, hit)
        return bulletDesc == "" ? null : { hit, time = secondsToTimeSimpleString(hit.time),
          unitAndWeapon = $"[{unit?.getBattleRating(diff) ?? 0}] {getUnitName(unit?.name)} - {bulletDesc}" }
      })
      .filter(@(h) h != null)
    setHitsAnalysisField("ownerIdx", ownerIdx)
    setHitsAnalysisField("shots", this.shots)
    this.selectShot(0)
  }

  function selectShot(shotIdx) {
    setHitsAnalysisField("shotIdx", shotIdx)
    this.selectedHit = this.shots?[shotIdx]?.hit
    restore_loaded_model()
    if (this.selectedHit == null) {
      foreach (field in ["shooter", "shell", "distance"])
        setHitsAnalysisField(field, null)
      return
    }
    let unit = getAircraftByName(this.selectedHit.offenderObject)
    let hasFullUnitInfo = unit.isInShop
    let unitId = this.selectedHit.offenderObject
    setHitsAnalysisField("shooter", {
      unitType = $"{unit.unitType.fontIcon} {unit.unitType.getArmyLocName()}"
      flag = getUnitCountryIcon(unit, true)
      country = loc(getUnitCountry(unit))
      rank = hasFullUnitInfo ? $"{get_roman_numeral(unit.rank)} {loc("shop/age")}" : ""
      icon = hasFullUnitInfo ? getUnitIcon(unit, []) : ""
      name = hasFullUnitInfo ? $"[{unit.getBattleRating(this.ediff)}] {getUnitName(unitId, true)}" : loc($"{unitId}_1")
      tooltipId = hasFullUnitInfo ? getTooltipType("UNIT").getTooltipId(unit.name, { showLocalState = false }) : ""
    })
    setHitsAnalysisField("shell", { name = getBulletInfo(unit, this.selectedHit).bulletDesc,
      tooltipId = this.getBulletTooltipId(unit) })
    let distance = this.selectedHit?.shotDistance ?? this.selectedHit.distance
    setHitsAnalysisField("distance",
      { value = distance, text = $"{(distance > 1) ? floor(distance) : "<1"} {loc("measureUnits/meters_dist")}" })

    if (getShowedUnit()?.name == this.selectedHit.object)
      on_update_loaded_model(this.selectedHit)
    else
      setShowUnit(getAircraftByName(this.selectedHit.object))
  }

  function onEventHangarModelLoaded(_) {
    if (this.selectedHit == null)
      return
    on_update_loaded_model(this.selectedHit)
  }

  function getBulletTooltipId(unit) {
    let { bulletName = "", bulletSet = null, bulletsSet = null, bulletSetName = "",
      isBulletBelt = false, isRocketOrBomb = false, isSupport = false,
      isRocketInBullet = false } = getBulletInfo(unit, this.selectedHit)

    if (isSupport)
      return ""

    if (isRocketOrBomb) {
      let unitName = unit.name
      let blkPath = this.selectedHit.weapon
      let weapon = getWeaponParamsByWeaponBlkPath(unitName, blkPath)
      let presetName = weapon?.presetId ?? ""
      let tType = weapon?.trigger ?? ""
      return tType == "" || presetName == "" ? ""
        : getTooltipType("SINGLE_WEAPON").getTooltipId(unitName, { blkPath, tType, presetName })
    }

    let hasBulletSet = (bulletSetName ?? "") != ""
    if (isRocketInBullet && hasBulletSet)
      return getTooltipType("MODIFICATION").getTooltipId(unit.name, bulletSetName, { hasPlayerInfo = false })

    if (!isBulletBelt && hasBulletSet)
      return getTooltipType("MODIFICATION").getTooltipId(unit.name, bulletSetName)

    if (bulletsSet == null)
      return ""

    let bSet = bulletsSet.__merge({
      bullets = [bulletName]
      bulletAnimations = [bulletSet?.shellAnimation]
    })

    let searchName = getBulletsSearchName(unit, this.selectedHit.ammo)
    let useDefaultBullet = searchName != this.selectedHit.ammo
    let bulletParameters = calculate_tank_bullet_parameters(unit.name,
      (useDefaultBullet && this.selectedHit.weapon) || getModificationBulletsEffect(searchName),
      useDefaultBullet, false)

    let bulletParams = bulletParameters.findvalue(@(p) p.bulletType == bulletSet?.bulletType)

    return getTooltipType("SINGLE_BULLET").getTooltipId(unit.name, bulletName, {
      modName = this.selectedHit.ammo
      bSet
      bulletParams
    })
  }

  function onSimulateShot() {
    if (this.selectedHit == null)
      return

    repeat_shot_from_blk(this.selectedHit)
  }

  function onSaveShot() {
    if (this.selectedHit == null)
      return

    let fileName = $"{this.selectedHit.object}_{this.selectedHit.ammo}_{this.selectedHit.time}"
    let onSelectCallback = function(path) {
      let filePath = $"{get_replay_hits_dir()}\\{path}.blk"
      this.selectedHit.saveToTextFile(filePath)
    }

    handlersManager.loadHandler(get_gui_handler("RenameReplayHandler"), {
      baseName = fileName
      basePath = "/".concat(get_replay_hits_dir(), fileName)
      funcOwner = this
      afterRenameFunc = null
      afterFunc = onSelectCallback
      title = "filesystem/fileName"
    })
  }

  function goBack() {
    restoreState()
    BaseGuiHandlerWT.goBack.call(this)
  }

  function onDestroy() {
    restoreState()
    hideDargTooltip(this)
    BaseGuiHandlerWT.onDestroy.call(this)
    isPresetsWndReserved.set(false)
  }

  onBackgroundModelHintTimer = @(obj, _dt) updateBackgroundModelHint(obj)

  onShellClick = @(_obj) null
}
register_gui_handler("HitsAnalysis", HitsAnalysis)

subscribeScreenActions("hitsAnalysis.action", HitsAnalysis, {
  owner = @(h, p) h.selectOwner(p.idx)
  shot = @(h, p) h.selectShot(p.idx)
  save = @(h, _) h.onSaveShot()
  simulate = @(h, _) h.onSimulateShot()
  back = @(h, _) h.goBack()
}.map(whenNoModals).__update({
  tooltip = @(h, p) p?.tooltipId == null ? hideDargTooltip(h, p?.closeImmediately ?? false)
    : showDargTooltip(h, p.tooltipId, p?.rect)
}))

function canOpenHitsAnalysisWindow() {
  return hasFeature("HitsAnalysis")
    && isInMenu.get()
    && !hasSessionInLobby()
}

function openHitsAnalysisWindow(path = null) {
  if (!canOpenHitsAnalysisWindow())
    return null

  if (path == null)
    on_parse_temp_replay()
  else
    on_parse_replay(path)

  let parsedReplay = get_parsed_replay()
  let hitsDataDb = parsedReplay.getAllByName("context")
  if (hitsDataDb.len() == 0) {
    scene_msg_box("shot_analysis", null, loc("hitsAnalisys/noHitsInReplay"), [["ok", @() null]], null)
    return null
  }

  let hitsData = hitsDataDb.map(function(h) {
    let res = DataBlock()
    res.setFrom(h)
    return res
  })

  let ediff = (path == null) ? get_temp_replay_info().difficulty : get_replay_info(path).difficulty
  return handlersManager.loadHandler(HitsAnalysis, { hitsData, ediff })
}

return freeze({
  canOpenHitsAnalysisWindow
  openHitsAnalysisWindow
})
