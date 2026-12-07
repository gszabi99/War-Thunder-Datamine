from "frp" import Watched
from "math" import max



let leaderboardWndView = Watched(null)
let leaderboardRowSelection = Watched(null)


function getLbRowsInPage(cssPx) {
  let tableH = cssPx("@maxWindowHeight") - cssPx("@frameTopPadding") - cssPx("@frameFooterHeight")
  return max((tableH - cssPx("@leaderboardHeaderHeight")) / cssPx("@rows16height") - 2, 19)
}

return freeze({ leaderboardWndView, leaderboardRowSelection, getLbRowsInPage })
