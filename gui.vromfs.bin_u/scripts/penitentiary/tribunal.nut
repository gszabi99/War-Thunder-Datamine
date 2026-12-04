from "string" import format
from "blkGetters" import get_game_settings_blk
from "%scripts/dagui_natives.nut" import get_player_complaint_counts
from "%scripts/dagui_library.nut" import *

const BAN_REASON_LOC_PREFIX = "charServer/ban/reason"

const REPORT_CTX_BATTLE = "battle"
const REPORT_CTX_CHAT = "chat"
const REPORT_CTX_PROFILE = "profile"
const REPORT_CTX_SQUADRON = "squadron"
const REPORT_CTX_BAN = "ban"

let defaultReportCategoryCfg = {
  id = ""
  categoryLnk = ""
  locId = ""
  contexts = [REPORT_CTX_BATTLE, REPORT_CTX_BAN]
  isCommentRequired = true
  reportedContent = ""
}

let reportCategoriesCfg = [
  {
    id = "FOUL"
    categoryLnk = "FOUL"
    locId = $"{BAN_REASON_LOC_PREFIX}/FOUL"
    contexts = []
  }
  {
    id = "ABUSE"
    categoryLnk = "ABUSE"
    locId = $"{BAN_REASON_LOC_PREFIX}/ABUSE"
    contexts = [REPORT_CTX_BATTLE, REPORT_CTX_CHAT, REPORT_CTX_BAN]
    isCommentRequired = false
    reportedContent = "chat"
  }
  {
    id = "HATE"
    categoryLnk = "HATE"
    locId = $"{BAN_REASON_LOC_PREFIX}/HATE"
    contexts = [REPORT_CTX_BATTLE, REPORT_CTX_CHAT, REPORT_CTX_BAN]
    isCommentRequired = false
    reportedContent = "chat"
  }
  {
    id = "TEAMKILL"
    categoryLnk = "TEAMKILL"
    locId = $"{BAN_REASON_LOC_PREFIX}/TEAMKILL"
  }
  {
    id = "PASSIVE"
    categoryLnk = "PASSIVE"
    locId = $"{BAN_REASON_LOC_PREFIX}/PASSIVE"
  }
  {
    id = "BOT"
    categoryLnk = "BOT"
    locId = $"{BAN_REASON_LOC_PREFIX}/BOT"
  }
  {
    id = "NICK_HATESPEECH"
    categoryLnk = "NICK_HATESPEECH"
    locId = $"{BAN_REASON_LOC_PREFIX}/NICK_HATESPEECH"
    contexts = [REPORT_CTX_BATTLE, REPORT_CTX_CHAT, REPORT_CTX_PROFILE, REPORT_CTX_BAN]
    isCommentRequired = false
  }
  {
    id = "SPAM"
    categoryLnk = "SPAM"
    locId = $"{BAN_REASON_LOC_PREFIX}/SPAM"
    contexts = [REPORT_CTX_BATTLE, REPORT_CTX_CHAT, REPORT_CTX_BAN]
    isCommentRequired = false
    reportedContent = "chat"
  }
  {
    id = "SQUADRON_NAME"
    categoryLnk = "SQUADRON"
    locId = $"{BAN_REASON_LOC_PREFIX}/SQUADRON_NAME"
    contexts = [REPORT_CTX_SQUADRON]
    isCommentRequired = false
    reportedContent = "clanName"
  }
  {
    id = "SQUADRON_DESC"
    categoryLnk = "SQUADRON"
    locId = $"{BAN_REASON_LOC_PREFIX}/SQUADRON_DESC"
    contexts = [REPORT_CTX_SQUADRON]
    isCommentRequired = false
    reportedContent = "clanDesc"
  }
  {
    id = "OTHER"
    categoryLnk = "OTHER"
    locId = $"{BAN_REASON_LOC_PREFIX}/OTHER"
  }
].map(@(cfg) defaultReportCategoryCfg.__merge(cfg))

function getCharSideCategoryIds() {
  let res = []
  foreach (c in reportCategoriesCfg)
    if (!res.contains(c.categoryLnk))
      res.append(c.categoryLnk)
  return res
}

let charSideCategoryIds = getCharSideCategoryIds()

let getReportCategory = @(id) reportCategoriesCfg.findvalue(@(c) c.id == id)
let getCategoryLnk = @(id) getReportCategory(id)?.categoryLnk ?? "OTHER"

function mkCategoryList(context) {
  let categories = reportCategoriesCfg.filter(@(c) c.contexts.contains(context))
  return {
    items = categories.map(@(c) $"#{c.locId}")
    values = categories.map(@(c) c.id)
  }
}

let getBanWndCategories = @() mkCategoryList(REPORT_CTX_BAN)
let getComplaintWndCategories = @(context) mkCategoryList(context)

let tribunal = {
  maxComplaintCount = 10
  minComplaintCount = 5
  maxDaysToCheckComplains = 10

  maxComplaintsFromMe = 5

  complaintsData = null
  lastDaySaveParam = "tribunalLastCheckDay"

  function init() {
    let blk = get_game_settings_blk()?.tribunal
    if (!blk)
      return

    foreach (p in ["maxComplaintCount", "minComplaintCount", "maxDaysToCheckComplains", "maxComplaintsFromMe"])
      if (blk?[p] != null)
        this[p] = blk[p]
  }

  function checkComplaintCounts() {
    if (!hasFeature("Tribunal"))
      return

    this.complaintsData = get_player_complaint_counts()
    if (this.complaintsData?.is_need_complaint_notify)
     this.showComplaintMessageBox(this.complaintsData)
  }

  function canComplaint() {
    if (!hasFeature("Tribunal"))
      return true

    this.complaintsData = get_player_complaint_counts()
    if (this.complaintsData && this.complaintsData.complaint_count_own >= this.maxComplaintsFromMe) {
      let text = format(loc("charServer/complaintsLimitExpired"), this.maxComplaintsFromMe)
      showInfoMsgBox(text, "tribunal_msg_box")
      return false
    }
    return true
  }

  function showComplaintMessageBox(data) {
    if (!data)
      return

    let complaintsToMe = data?.complaint_count_other
    if (!complaintsToMe || !complaintsToMe.len())
      return

    let reasonsList = []
    local complaintsCount = 0
    foreach (reason, count in complaintsToMe) {
      if (!count || !charSideCategoryIds.contains(reason))
        continue

      complaintsCount += count
      let reasonText = loc($"{BAN_REASON_LOC_PREFIX}/{reason}")
      if (reason == "OTHER")
        reasonsList.append(reasonText)
      else
        reasonsList.insert(0, reasonText)
    }

    if (!complaintsCount)
      return

    let textReasons = "\n".join(reasonsList, true)
    local text = loc("".concat("charServer/complaintToYou",
      (complaintsCount >= this.maxComplaintCount ? "MoreThen" : "")))

    text = "".concat(format(text, min(complaintsCount, this.maxComplaintCount)),"\n", textReasons)

    showInfoMsgBox(text, "tribunal_msg_box")
  }
}

return {
  REPORT_CTX_BATTLE
  REPORT_CTX_CHAT
  REPORT_CTX_PROFILE
  REPORT_CTX_SQUADRON
  getReportCategory
  getCategoryLnk
  getBanWndCategories
  getComplaintWndCategories
  tribunal
}
