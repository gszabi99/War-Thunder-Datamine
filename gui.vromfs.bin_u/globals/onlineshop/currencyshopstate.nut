from "%appGlobals/dargScreenModel.nut" import mkScreenModel


let { screen, setField, reset } = mkScreenModel("currencyShop", @() {
  currency = "lions"
  caption = ""
  rows = []
})

return freeze({
  currencyShopScreen = screen
  setCurrencyShopField = setField
  resetCurrencyShopScreen = reset
})
