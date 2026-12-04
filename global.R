# This is a global setupProject to run a minimal demo of a working SpaDES model with harvesting (using ws3)
# This includes scfm in order to add stochastic fire
# Authors: Allen Larocque, Ian Eddy
# Date Created: October 31 2025
# Modified:

## Currently WIP global pending

# Bootstrap setup (SpaDES.project vignette pattern): the only manual install is SpaDES.project itself,
# from r-universe; it brings Require. setupProject() below installs everything else, with the minimum
# versions given in its `require`/`packages` (Require >= 1.0.1.9003, reticulate >= 1.43.0).
repos <- c("https://predictiveecology.r-universe.dev", getOption("repos"))     # r-universe first in the repo list
minSpaDESproject <- "0.1.1.9037"
# Version of SpaDES.project on the library path, read from DESCRIPTION without loading the namespace
installedSP <- tryCatch(as.character(utils::packageDescription("SpaDES.project", fields = "Version")),
                        warning = function(w) NA_character_, error = function(e) NA_character_)
if (isNamespaceLoaded("SpaDES.project") &&
    package_version(getNamespaceVersion("SpaDES.project")) < minSpaDESproject) {   # version registered in memory, not on disk
  stop("An old SpaDES.project (", getNamespaceVersion("SpaDES.project"), " < ", minSpaDESproject,
       ") is already loaded in this R session. Restart R and run this script again.", call. = FALSE)
}
if (is.na(installedSP) || package_version(installedSP) < minSpaDESproject) {
  install.packages("SpaDES.project", repos = repos)
}

try(Require::setLinuxBinaryRepo())  # try(): it reads cran.r-project.org/CRAN_mirrors.csv; if that host is unreachable, repos stay as they are. Use pre-compiled binary packages for Linux instead of compiling from source. This should be faster, be more stable, and work better without root access.


################################################################################

## TEMP: For single run testing, use this:
## Comment out for batch runs using experiment3 or experiment.R!
# From here:
#######

basenames = list("tsa41","tsa40")
base.year = 2020
horizon= 20
period_length=10
planning_period_freq = 10 # TEMP: Keep the same as period_length for now
scheduler.mode = "optimize"
times = list(start = 0, end = 200)
.rep = "1_optimize"
.cores = c("sbw")
n_ws3_workers=10L
fireMultiplier = 1.5
harvestTiming = "annual"  # spades_ws3: apply each year's planned harvest in that year ("period" = whole decade in the planning year)
targetN = 2000            # scfmDataPrep fire-regime calibration sample size (1000 is a quick test value)
verifyScenario = "default" # ws3Verify_FRESH: scenario label on every ws3VerifyTables row (no "_"; SpaDES.experiment runs set it from their folder name)
verifyRep = 1L            # ws3Verify_FRESH: replicate number on every ws3VerifyTables row
pythonPath = NA  # NA: spades_ws3_dataInit installs Python 3.12 itself
pythonSeed = NA_integer_  # spades_ws3: seed for ws3's Python random number generators (harvest spatial allocation). NA: not seeded; set it (with set.seed()) for exactly repeatable runs

modules = c(
  "AllenLarocque/spades_ws3_dataInit@4f85af7c60152bb02c074b587e58d76af3eca456", # = allen-dev (fork PRs #1-#5: container-run fixes, pythonPath, multi-TSA labels fix, resolveTsaOverlaps; #6 Python parameters; #7 supplied hdt); pinned by SHA, keep equal to the modules/spades_ws3_dataInit gitlink
  "AllenLarocque/spades_ws3@6d9f7e7f2099418e3ea2a4c2397d5e288db96968", # = allen-dev (fork PRs #1-#3: age-reset sync, horizon fix, harvestTiming; #4 workingPath, buildModelAt; #5 period_length; #8 pythonSeed); keep equal to the modules/spades_ws3 gitlink
  "AllenLarocque/spades_ws3_landrAge@f3ed7ad06c10e4886e4592f32e81c17a18dcfc54", # = PE (fork PRs #2, #3: burn-reset priority, applied harvest); keep equal to the modules/spades_ws3_landrAge gitlink
  "AllenLarocque/scfm@d0fb5e84c14d65d4846dc56b6b2d7bf7859e8953", # = fork allen-dev release commit (scfmDataPrep fireMultiplier; modules require the fork's scfmutils@2ba92c4); keep equal to the modules/scfm gitlink
  "ws3Verify_FRESH"                               # Local module for verification plots
  #"AllenLarocque/spades_ws3_diag_FRESH@main",        # This module contains diagnostic plots for the WS3_FRESH module
  #"AllenLarocque/spades_ws3_scfm_diag_FRESH@main"    # This module contains diagnostic plots for the WS3_FRESH_scfm module
  #"PredictiveEcology/Biomass_borealDataPrep@development",
  #"PredictiveEcology/Biomass_core@development",
  #"PredictiveEcology/Biomass_regeneration@development",
  #"ianmseddy/LandR_reforestation@master"
)

# A wrapper script (e.g. global_minimal.R) can override any value above with a named list
# `runOverrides`; it should remove that list again after sourcing this file.
if (exists("runOverrides", inherits = FALSE)) list2env(runOverrides, envir = environment())

#######
# To here


# setupProject(useGit = ...) treats every module as a git repo and stops on local folders,
# so local (non-GitHub) modules are added after setupProject() below.
localModules <- modules[!grepl("/", modules)]

simin <- SpaDES.project::setupProject(
  require = c("reticulate (>= 1.43.0)",
              "Require (>= 1.0.1.9003)",
              "scfmutils",  # attach only; which repo it is installed from is set first in `packages` below
              "terra"),

  # Paths:
  #useGit = "eliotmcintire",
  useGit = "allenlarocque",
  paths = list(modulePath = file.path("modules"),
               outputPath = file.path('output',.rep),
               projectPath = file.path(getwd()),
               inputPath = file.path('input',.rep),
               cachePath = file.path('cache')
  ),

  ### Define local variables (spades_ws3 module parameters)
  shp.path = "gis/shp",    # path to GIS shape files, relative to the input directory
  tif.path = "tif",           # path to tifs, relative to the input directory
  target.masks = list(c('? ? ? ?')), # do not modify. AL: I don't know what this is

  # The below can be overridden per run by experiment.R. Defaults are defined in defaultDots below:
  basenames=basenames,                        # A list of 'basenames' to use. Depends on the datalad datastructure prepared by Greg Paradis and the UBC FRESH lab.
  base.year=base.year,                        # first year of harvest planning
  horizon=horizon,                            # The number of planning periods to include in optimization
  planning_period_freq=planning_period_freq,  # The number of years between planning events.
  scheduler.mode=scheduler.mode,              # Change these to set scheduler mode between 'areacontrol' and 'optimize'
  times=times,                                # Used in scfm and LandR. This determines how long the simulation will run
  .rep=.rep,                                  # Number of replicates. Not currently implemented
  .cores=.cores,                              # Which computer core to use. Not currently implemented
  modules=setdiff(modules, localModules),     # Which modules to include?
  fireMultiplier = fireMultiplier,            # SCFM 'fire multiplier'. Scale fire up (>1) or down (<1) relative to empirical burn rate.
  n_ws3_workers=n_ws3_workers,                # The number of workers for WS3. Pass as an integer

  # Defaults
  defaultDots = list(basenames = list("tsa41","tsa40"),
                     base.year = 2020,
                     horizon= 10,
                     planning_period_freq = 10,
                     scheduler.mode = "optimize",
                     times = list(start = 0, end = 100),
                     .rep = "1_optimize",
                     .cores = c("sbw"),
                     fireMultiplier = 1.0,
                     n_ws3_workers=1L
                     # no `modules` default: the module list is set above (`modules = c(...)`), and
                     # setupProject() ignores a defaultDots entry whose name the caller already defines
  ),
  target.scalefactors={                # This is how much to 'scale back' harvest, by proportion. The 'if' logic is here since it must be different formats depending on scheduler.mode selection
    if (scheduler.mode == "optimize") {
      # A named list, not py_dict(): py_dict() starts Python here, before spades_ws3_dataInit can
      # select its r-reticulate virtualenv. reticulate converts it to the same dict when passed to Python.
      setNames(as.list(rep(1.0, length(basenames))), unlist(basenames))
    } else if (scheduler.mode == "areacontrol") {
      NULL
    }
  },

  # Params:
  params = list(
    .globals = list(.plots = "png",           # write figures to disk
                    basenames = basenames,    # for LandR_age + ws3
                    tif.path = tif.path,      # for LandR_age + ws3
                    base.year = base.year,    # for LandR_age + ws3
                    planning_period_freq = planning_period_freq,
                    saveFM = TRUE,                      # Enable saving of ws3 forestmodel (fm) objects
                    saveFM.path = "fm_checkpoints"      # path to save fm objects
    ),
    spades_ws3_dataInit = list(GithubURL="https://github.com/UBC-FRESH/cccandies_demo_input.git",
                               resolveTsaOverlaps = TRUE,  # stands listed in two TSAs (FRESH data) kept in one TSA only
                               .saveInitialTime = 0,
                               .saveInterval = 1,
                               .saveObjects = c("landscape"),
                               .savePath = file.path(paths$outputPath, "landscape"),
                               pythonPath = pythonPath,         # Python to build the r-reticulate virtualenv from; NA = reticulate::install_python()
                               merge.approach = c("mosaic")),   # What terra function to use for merging landscape rasters? Use terra:mosaic if neighbouring cells blend incorrectly; terra:merge may be faster. Mosaic is default.
    spades_ws3 = list(basenames = basenames,
                      horizon = horizon,
                      period_length = period_length,  # years per ws3 planning period
                      enable.debugpy = FALSE,
                      base.year = base.year,
                      scheduler.mode = scheduler.mode,
                      target.scalefactors = target.scalefactors,
                      workers=n_ws3_workers,
                      saveFM = TRUE,                    # Enable saving of fm objects
                      harvestTiming = harvestTiming,
                      pythonSeed = pythonSeed,          # NA (default): ws3's Python RNGs not seeded
                      saveFM.path = "fm_checkpoints"),
    spades_ws3_diag_FRESH = list(.plotInitialTime = 0,
                                 .plotInterval = 1),
    scfmDataPrep = list(.useParallelFireRegimePolys = TRUE, #use Greg's cores
                        targetN = targetN,
                        fireMultiplier = fireMultiplier),  # Multiplier to scale fire at parameter estimation (1.0 = normal, 2.0 = double, values below 1 reduce fire; 0 is the minimum, not a no-fire switch). Scales targetBurnRate relative to observed data.
    fireHarvestPlots = list(resInHA = NULL) # NULL means calculate from rasterToMatch
    # ws3Verify_FRESH params are set after setupProject() (local module, see below)
  ),
  # The fork's scfmutils comes FIRST: setupProject() passes c(packages, module reqdPkgs, require) to
  # Require, which keeps the first GitHub ref when one package is asked for from two repos with the same
  # minimum version. The pinned scfm modules ask for the same commit; keep the two equal.
  # GitHub packages are pinned by commit SHA. When one package is asked for more than once, Require keeps
  # the request with the highest minimum version, so each pin's minimum version is the version at that
  # commit: higher than any module's reqdPkgs, which still name @development (LandR, SpaDES.core,
  # reproducible, pemisc, SpaDES.tools). To move a pin, change the SHA and the version together.
  packages = c("AllenLarocque/scfmutils@2ba92c482e4e4e4742c31d47583505414d33ea8c (>= 2.0.9.9012)", # = fork allen-dev release commit: fireMultiplier + NULL-target fix
               "gert",
               "PredictiveEcology/LandR@dee1f6a1fd196bd103f9e698cc526695cd47a23e (>= 1.2.0.9068)",        # development, 2026-12-01
               "reticulate (>= 1.43.0)", "Require (>= 1.0.1.9003)", "httr", "RCurl", "XML","bcdata",
               "PredictiveEcology/SpaDES.core@8f0571e3e9822d41c9134dfb6601670ffa2cd43b (>= 3.2.1.9083)",  # development, 2026-12-01
               "PredictiveEcology/reproducible@bba148b954537417c27d96d31f0a51dd7cd449f2 (>= 3.2.1.9091)", # development, 2026-12-01; SpaDES.core development needs it
               "PredictiveEcology/pemisc@09394329151d3fcfec88b5a95333406ad52975c6 (>= 0.0.4.9018)",       # development, 2026-11-10 (scfm reqdPkgs)
               "PredictiveEcology/SpaDES.tools@d50c2c7093bfe5e3e0caaa98c42f336ba4dd96b1 (>= 2.2.0)"       # main = 2.2.0 release (scfmEscape reqdPkgs)
               ),
  sppEquiv = {
    spp <- LandR::sppEquivalencies_CA[LandR %in% c("Pinu_con", "Pinu_ban",
                                                   "Pice_gla", "Pice_mar",
                                                   "Pice_eng", "Abie_las",
                                                   "Popu_tre", "Betu_pap"),]
    spp <- spp[LANDIS_test != "",]
    spp #change
  }
)

simin$modules <- c(simin$modules, localModules)
# setupProject() drops params of modules it was not given, so set the local module's here.
simin$params$ws3Verify_FRESH <- list(
  .plots  = "png",
  resInHA = NA,        # NA = auto-calculate from rasterToMatch
  burnedBiomass = FALSE,  # no LandR biomass here: cohortData is spades_ws3_landrAge's placeholder
  scenario = verifyScenario,
  rep = verifyRep
)


### Modifications required by scfm:
# (Only run if a module with 'scfm' in the name is in the module list)
if (any(grepl("scfm", simin$modules, ignore.case = TRUE))) {
  # Manually add scfm modules to modulePath and module list:
  simin$paths$modulePath <- c("modules", "modules/scfm/modules")
  simin$modules <- setdiff(c(simin$modules,
                             c("scfmDataPrep","scfmDiagnostics", "scfmIgnition", "scfmEscape", "scfmSpread")),
                           "scfm")

  # Add scfm params manually since setupProject strips them out
  simin$params$scfmDataPrep$targetN <- targetN
  simin$params$scfmDataPrep$.useParallelFireRegimePolys = TRUE
  simin$params$scfmDataPrep$fireMultiplier <- fireMultiplier
}

###

# Run init:
#outInit<-do.call(SpaDES.core::simInit,simin)

# debug(SpaDES.core:::.runModuleInputObjects)
#readySim <- do.call(SpaDES.core::simInit, simin)
#sim<-spades(readySim)

simout <- do.call(SpaDES.core::simInitAndSpades, simin)





# Caution, this takes abotu a half hour:
#SpaDES.core::saveSimList(outSim, file = "outSim.rds",files=F)

# To see what's in the ython environment namespace, use:
#reticulate::py$`__dict__`

# Q: save outputs from every forestmodel instance?
# This way I can query how the plan at time x diverges from what happens


# py$fm is the forestmodel instance
#py$fm
## Can access it with functions like this:
##py$fm$inventory(period=5)
#py$fm$operable_area(period=5,acode=10)

#py$fm$nthemes()
#py$fm$tree

##landscape_data<-values(outSim$landscape)
#print(landscape_data)



# Prepare plotting data
#outSim$harvestStats
#outSim$burnSummary





# WS3_plots
# Harvested area
# Harvested volume
# Growing stock
# Age class

# WS3_scfm plots
# Burned area
# Burned volume
# Growing stock
# Age classes




# Diagnostics:

# What kind of plots will I want?

# Time series of fire and harvest
# Maps of fire, maps of harvest
# Cumulative fire; cumulative harvest
# Harvest: number of first-time harvest, second growth harvest, n-growth harvest
# Maps of these
# Time series of 'planned harvest that has been missed due to fire'


#source("R/simplePlot.R")
#plotFireWithHarvest(simOut) # Only works with a single basename right now

#names(simOut)
#simOut$harvestStats
#simOut$scfmSummaryDT
#plot(simOut$burnMap)  # What is this a map of exactly?

#TODO: make harvestStats a data.table not a data.frame






