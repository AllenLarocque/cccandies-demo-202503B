## Smallest end-to-end run of the WS3_FRESH stack: one TSA (tsa41), one 10-year ws3
## planning period plus the re-plan at year 10, scfm fire, ws3Verify_FRESH plots.
##
## Run from the repo root:
##   Rscript global_minimal.R
##
## It sets the run values in `runOverrides`, which global.R applies over its own, then sources global.R.

# Fresh container: project library first, and a managed Python (see R/launcherSetup.R).
source("R/launcherSetup.R")
launcherProjectLibrary()

runOverrides <- list(
  basenames            = list("tsa41"),
  base.year            = 2020,
  horizon              = 10,
  period_length        = 10,
  planning_period_freq = 10,
  scheduler.mode       = "optimize",
  times                = list(start = 0, end = 10),  # plans at years 0 and 10
  .rep                 = "minimal_tsa41",
  n_ws3_workers        = 1L,
  fireMultiplier       = 1.5,
  targetN              = 1000     # quick fire calibration
)

runOverrides$pythonPath <- launcherManagedPython()

tryCatch(source("global.R"), finally = rm(runOverrides, envir = globalenv()))
