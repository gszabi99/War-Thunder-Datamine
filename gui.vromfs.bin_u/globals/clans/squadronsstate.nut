from "frp" import Watched

let squadronsView = Watched(null)
let squadronsModalView = Watched(null)
let clanDetailView = Watched(null)

const SQUADRONS_SCREEN = "squadrons"
const SQUADRONS_MODAL_SCREEN = "squadronsModal"
const CLAN_DETAIL_SCREEN = "clanDetail"

const SEARCH = "clans_search"
const STANDINGS = "clans_leaderboards"
const MY_CLAN = "my_clan"
const sheets = [SEARCH, STANDINGS, MY_CLAN]
const searchFilters = [
  { id = "filterOpen", locId = "clan/leaderboard/filter/open" }
  { id = "filterNotFull", locId = "clan/leaderboard/filter/notFull" }
  { id = "filterAutoAccept", locId = "clan/leaderboard/filter/autoAccept" }
]

return freeze({ squadronsView, squadronsModalView, clanDetailView, SQUADRONS_SCREEN, SQUADRONS_MODAL_SCREEN,
  CLAN_DETAIL_SCREEN, SEARCH, STANDINGS, MY_CLAN, sheets, searchFilters })
