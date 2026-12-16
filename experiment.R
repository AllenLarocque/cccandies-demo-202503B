## Runs global.R once per row of `runs`, each in its own R session (as `Rscript global.R` would be),
## and writes one log per run in logs/. Each row becomes a `runOverrides` list, which global.R
## applies over its own values (see the `runOverrides` line in global.R); nothing in global.R changes.
##   Rscript experiment.R
## Print the code of every run without running anything:
##   EXPERIMENT_DRYRUN=1 Rscript experiment.R

## A script that defines `runs` (and optionally `labelSuffix`) before source("experiment.R") runs
## its own table instead; harvest-fire-200yr.R does this.
if (!exists("runs")) runs <- expand.grid(fireMultiplier = c(1.0, 1.5),
                                         scheduler.mode = c("optimize", "areacontrol"),
                                         rep = 1:2,
                                         basenames = "tsa40",
                                         stringsAsFactors = FALSE)
if (!exists("labelSuffix")) labelSuffix <- ""  # appended to each run label, e.g. "_200yr"
## Optional column `endYear`: simulation end year (times = list(start = 0, end = endYear)).
## Left out, a run keeps global.R's `times`. For example: runs$endYear <- 10
## Any other column is passed to global.R as the setting of the same name, for example
## runs$n_ws3_workers <- 1L (ws3 worker processes; fewer use less memory), or
## runs$pythonSeed <- runs$rep (seed ws3's Python random number generators per replicate, so a
## replicate repeats exactly when its R seed is also fixed; left out, they are not seeded).
## Rows run one after the other. Raising nAtOnce above 1 lets rows enter spades_ws3_dataInit's shared
## setup together (same r-reticulate environment, same dataset checkout); that is only safe with
## reinstallPython = FALSE (spades_ws3_dataInit PR #6) and a dataset fetched beforehand.
nAtOnce <- 1
dryRun <- nzchar(Sys.getenv("EXPERIMENT_DRYRUN"))
## Test mode: EXPERIMENT_FAKECHILD = "ok" or "fail1" (row 1 fails) replaces each child's code
fake <- Sys.getenv("EXPERIMENT_FAKECHILD")
pythonPath <- if (dryRun || nzchar(fake)) NA_character_ else {
  source("R/launcherSetup.R")
  launcherManagedPython()  # once, here, not in every child
}

runLabel <- function(i) with(runs[i, ], paste0(scheduler.mode, "_fm", fireMultiplier, "_rep", rep, labelSuffix))

## The code one run executes in a fresh Rscript session
runCode <- function(i) {
  r <- runs[i, , drop = FALSE]
  ov <- list(basenames = as.list(strsplit(r$basenames, ",")[[1]]),
             fireMultiplier = r$fireMultiplier,
             scheduler.mode = r$scheduler.mode,
             .rep = runLabel(i),
             verifyScenario = paste0(r$scheduler.mode, "fm", gsub("\\.", "", r$fireMultiplier)),  # no "_"
             verifyRep = as.integer(r$rep),
             pythonPath = pythonPath)
  if ("endYear" %in% names(r)) ov$times <- list(start = 0, end = r$endYear)
  for (nm in setdiff(names(r), c("fireMultiplier", "scheduler.mode", "rep", "basenames", "endYear")))
    ov[[nm]] <- r[[nm]]
  if (nzchar(fake)) return(if (fake == "fail1" && i == 1) "quit(status = 1)" else "quit(status = 0)")
  paste0('source("R/launcherSetup.R"); launcherProjectLibrary(); runOverrides <- ',
         paste(deparse(ov, width.cutoff = 500L), collapse = " "), '; source("global.R")')
}

## Runs row i; returns the exit status of the last attempt (0 = success)
runOne <- function(i) {
  code <- runCode(i)
  log <- file.path("logs", paste0("run", i, "_", runLabel(i), ".log"))
  status <- system2("Rscript", c("-e", shQuote(code)), stdout = log, stderr = log)
  ## the first run in a new project installs packages, then asks for a fresh R session
  if (any(grepl("Please restart R", readLines(log))))
    status <- system2("Rscript", c("-e", shQuote(code)), stdout = log, stderr = log)
  status
}

if (dryRun) {
  for (i in seq_len(nrow(runs))) cat("Rscript -e ", shQuote(runCode(i)), "\n\n", sep = "")
} else {
  dir.create("logs", showWarnings = FALSE)
  status <- rep(NA_integer_, nrow(runs))
  ## the first run alone, so the others do not install packages at the same time
  status[1] <- runOne(1)
  if (status[1] != 0) {
    message("Run 1 (", runLabel(1), ") failed; not starting the other runs. See logs/.")
  } else if (nrow(runs) > 1) {
    status[-1] <- unlist(parallel::mclapply(seq_len(nrow(runs))[-1], runOne, mc.cores = nAtOnce))
  }
  print(data.frame(run = seq_len(nrow(runs)), label = vapply(seq_len(nrow(runs)), runLabel, ""),
                   status = status))  # NA: not started
  if (any(is.na(status) | status != 0)) quit(status = 1)
}
