from "frp" import Computed
import "%rGui/style/cssColorTable.nut" as cssColorTable
import "%rGui/style/teamColors.nut" as teamColors

return Computed(@() { ...cssColorTable, ...teamColors.get() })
