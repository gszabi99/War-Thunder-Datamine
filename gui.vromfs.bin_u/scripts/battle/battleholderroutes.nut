
let routes = {}

function registerBattleHolderRoute(name, desc) {
  routes[name] <- desc
}

let getBattleHolderRoute = @(name) routes?[name]

return freeze({ registerBattleHolderRoute, getBattleHolderRoute })
