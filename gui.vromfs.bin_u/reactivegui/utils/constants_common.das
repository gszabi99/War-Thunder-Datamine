require math
require DagorMath

let PI2 = 2.0 * PI
let PI_2 = 0.5 * PI
let PI_4 = 0.25 * PI
let PI3_4 = 0.75 * PI
let PI3_2 = 1.5 * PI

let degToRad = PI / 180.0
let radToDeg = 180.0 / PI

let SINCOS45 = 0.70710678118654752440084436210485

let mpsToKnots = 1.94384
let metrToFeet = 3.28084
let mpsToKmh = 3.6
let mpsToMh = 2.23694
let metrToMile = 0.000621371
let metrToNavMile = 0.000539957
let kmetrToNavMile = 0.539957
let NmToFt = 6076.11549
let mpsToFpm = 196.8504
let radPerSecToRpm = 60.f / (2. * PI)
let zeroKelvinInCelsium = -273.15;
let kgToPound = 2.205

let TRANSPARENT = E3DCOLOR(0x00000000)
let BLACK = E3DCOLOR(0xFF000000)
let WHITE = E3DCOLOR(0xFFFFFFFF)
let YELLOW = E3DCOLOR(0xFFFFFF00)

let shared
  FT_TO_M = 0.3048
  M_TO_FT = 1.0 / FT_TO_M
  LBS_TO_KG = 0.45359237
  KG_TO_LBS = 1.0 / LBS_TO_KG
  KTS_TO_KPH = 1.852
  KPH_TO_KTS = 1.0 / KTS_TO_KPH
  MPS_TO_KPH = 3.6
  KPH_TO_MPS = 1.0 / MPS_TO_KPH
  MPS_TO_KTS = MPS_TO_KPH * KPH_TO_KTS
  KTS_TO_MPS = KTS_TO_KPH * KPH_TO_MPS
  FPM_TO_MPS = FT_TO_M / 60.0
  MPS_TO_FPM = 1.0 / FPM_TO_MPS
  INHG_TO_PA = 3386.389
  PA_TO_INHG = 1.0 / 3386.389

let radarModeNames = fixed_array<tuple<key : string; english : string>>(
  (key = "hud/standby", english = ""),
  (key = "hud/search", english = "SRC"),
  (key = "hud/acquisition", english = "ACQ"),
  (key = "hud/ACM", english = "ACM"),
  (key = "hud/HMD", english = "HMS"),
  (key = "hud/BST", english = "BST"),
  (key = "hud/VSL", english = "VSL"),
  (key = "hud/track", english = "TRK"),

  (key = "hud/PD VS standby", english = "PDV"),
  (key = "hud/PD VS search", english = "SRC PDV"),
  (key = "hud/PD VS acquisition", english = "ACQ PDV"),
  (key = "hud/PD VS ACM", english = "ACM PD"),
  (key = "hud/PD VS BST", english = "BST PD"),
  (key = "hud/PD VS VSL", english = "VSL PD"),

  (key = "hud/PD HDN VS standby", english = "PDV HDN"),
  (key = "hud/PD HDN VS search", english = "SRC PDV HDN"),
  (key = "hud/PD HDN VS acquisition", english = "ACQ PDV HDN"),
  (key = "hud/PD HDN VS ACM", english = "ACM PD HDN"),
  (key = "hud/PD HDN VS BST", english = "BST PD HDN"),
  (key = "hud/PD HDN VS VSL", english = "VSL PD HDN"),

  (key = "hud/PD standby", english = "PD"),
  (key = "hud/PD search", english = "SRC PD"),
  (key = "hud/PD acquisition", english = "ACQ PD"),
  (key = "hud/PD ACM", english = "ACM PD"),
  (key = "hud/PD HMD", english = "HMS PD"),
  (key = "hud/PD BST", english = "BST PD"),
  (key = "hud/PD VSL", english = "VSL PD"),
  (key = "hud/PD track", english = "TRK PD"),
  (key = "hud/PD RAM", english = "PD RAM"),

  (key = "hud/PD HDN standby", english = "PD"),
  (key = "hud/PD HDN search", english = "SRC PD HDN"),
  (key = "hud/PD HDN acquisition", english = "ACQ PD HDN"),
  (key = "hud/PD HDN ACM", english = "ACM PD HDN"),
  (key = "hud/PD HDN HMD", english = "HMS PD HDN"),
  (key = "hud/PD HDN BST", english = "BST PD HDN"),
  (key = "hud/PD HDN VSL", english = "VSL PD HDN"),
  (key = "hud/PD HDN track", english = "TRK PD HDN"),

  (key = "hud/GTM standby", english = "GMTI"),
  (key = "hud/GTM search", english = "SRC GMTI"),
  (key = "hud/GTM acquisition", english = "ACQ GMTI"),
  (key = "hud/GTM ACM", english = "ACM GMTI"),
  (key = "hud/GTM BST", english = "BST GMTI"),
  (key = "hud/GTM VSL", english = "VSL GMTI"),
  (key = "hud/GTM track", english = "TRK GMTI"),

  (key = "hud/SEA standby", english = "SEA"),
  (key = "hud/SEA search", english = "SRC SEA"),
  (key = "hud/SEA acquisition", english = "ACQ SEA"),
  (key = "hud/SEA ACM", english = "ACM SEA"),
  (key = "hud/SEA BST", english = "BST SEA"),
  (key = "hud/SEA VSL", english = "VSL SEA"),
  (key = "hud/SEA track", english = "TRK SEA"),


  (key = "hud/LD standby", english = "LD"),
  (key = "hud/LD search", english = "SRC LD"),
  (key = "hud/LD acquisition", english = "ACQ"),
  (key = "hud/LD ACM", english = "ACM"),
  (key = "hud/LD track", english = "TRK"),

  (key = "hud/MTI standby", english = "MTI"),
  (key = "hud/MTI search", english = "SRC MTI"),
  (key = "hud/MTI acquisition", english = "ACQ MTI"),
  (key = "hud/MTI ACM", english = "ACM MTI"),
  (key = "hud/MTI track", english = "TRK MTI"),

  (key = "hud/TWS standby", english = "TWS"),
  (key = "hud/TWS search", english = "TWS"),
  (key = "hud/TWS acquisition", english = "ACQ PD"),
  (key = "hud/TWS ACM", english = "ACM PD"),
  (key = "hud/TWS BST", english = "BST PD"),
  (key = "hud/TWS VSL", english = "VSL PD"),
  (key = "hud/TWS track", english = "TRK PD"),

  (key = "hud/TWS HDN standby", english = "TWS HDN"),
  (key = "hud/TWS HDN search", english = "TWS HDN"),
  (key = "hud/TWS HDN acquisition", english = "ACQ PD HDN"),
  (key = "hud/TWS HDN ACM", english = "ACM PD HDN"),
  (key = "hud/TWS HDN BST", english = "BST PD HDN"),
  (key = "hud/TWS HDN VSL", english = "VSL PD HDN"),
  (key = "hud/TWS HDN track", english = "TRK PD"),

  (key = "hud/TWS GTM standby", english = "TWS GMTI"),
  (key = "hud/TWS GTM search", english = "TWS GMTI"),
  (key = "hud/TWS GTM acquisition", english = "ACQ GMTI"),
  (key = "hud/TWS GTM ACM", english = "ACM GMTI"),
  (key = "hud/TWS GTM BST", english = "BST GMTI"),
  (key = "hud/TWS GTM VSL", english = "VSL GMTI"),
  (key = "hud/TWS GTM track", english = "TRK GMTI"),

  (key = "hud/TWS SEA standby", english = "TWS SEA"),
  (key = "hud/TWS SEA search", english = "TWS SEA"),
  (key = "hud/TWS SEA acquisition", english = "ACQ SEA"),
  (key = "hud/TWS SEA ACM", english = "ACM SEA"),
  (key = "hud/TWS SEA BST", english = "BST SEA"),
  (key = "hud/TWS SEA VSL", english = "VSL SEA"),
  (key = "hud/TWS SEA track", english = "TRK SEA"),

  (key = "hud/IRST standby", english = "IRST"),
  (key = "hud/IRST search", english = "SRC IR"),
  (key = "hud/IRST acquisition", english = "ACQ IR"),
  (key = "hud/IRST ACM", english = "ACM IR"),
  (key = "hud/IRST HMD", english = "HMS IR"),
  (key = "hud/IRST track", english = "TRK IR"),

  (key = "hud/ESM standby", english = "ESM"),
  (key = "hud/ESM search", english = "SRC ESM"),
  (key = "hud/ESM acquisition", english = "ACQ ESM"),
  (key = "hud/ESM ACM", english = "ACM ESM"),
  (key = "hud/ESM HMD", english = "HMS ESM"),
  (key = "hud/ESM track", english = "TRK ESM"),

  (key = "hud/air_search", english = "A-A"),
  (key = "hud/ground_search", english = "A-G"),

  (key = "hud/auto acquisition", english = "ACQ"),
  (key = "hud/auto ACM", english = "ACM"),
  (key = "hud/auto HMD", english = "HMS"),
  (key = "hud/track memory", english = "TRK MEM"))
