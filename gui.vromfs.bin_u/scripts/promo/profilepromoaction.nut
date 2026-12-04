from "%scripts/promo/promoActions.nut" import addPromoAction
from "%scripts/user/profileHandler.nut" import guiStartProfile

let openProfileSheetParamsFromPromo = {
  UnlockAchievement = @(p1, p2, ...) {
    curAchievementGroupName = p2 == "" ? p1 : $"{p1}/{p2}"
  }
  Medal = @(p1, _p2, ...) { filterCountryName = p1 }
  UnlockSkin = @(p1, p2, p3) {
    filterCountryName = p1
    filterUnitTag = p2
    initSkinId = p3
  }
  UnlockDecal = @(p1, _p2, ...) { filterGroupName = p1 }
}

function openProfileFromPromo(params) {
  let sheet = params?[0]
  let launchParams = openProfileSheetParamsFromPromo?[sheet](
    params?[1], params?[2] ?? "", params?[3] ?? "") ?? {}
  launchParams.__update({ initialSheet = sheet })
  guiStartProfile(launchParams)
}

addPromoAction("profile", @(_handler, params, _obj) openProfileFromPromo(params))
