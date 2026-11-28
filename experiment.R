## Runs global.R once per row of `runs`, each in its own R session (as `Rscript global.R` would be),
## and writes one log per run in logs/. Each row becomes a `runOverrides` list, which global.R
## applies over its own values (see the `runOverrides` line in global.R); nothing in global.R changes.
##   Rscript experiment.R
## Print the code of every run without running anything:
##   EXPERIMENT_DRYRUN=1 Rscript experiment.R

runs <- expand.grid(fireMultiplier = c(1.0, 1.5),
                    scheduler.mode = c("optimize", "areacontrol"),
                    rep = 1:2,
                    basenames = "tsa40",
                    stringsAsFactors = FALSE)
## Optional column `endYear`: simulation end year (times = list(start = 0, end = endYear)).
## Left out, a run keeps global.R's `times`. For example: runs$endYear <- 10
nAtOnce <- 2  # runs at the same time; each needs a lot of memory
dryRun <- nzchar(Sys.getenv("EXPERIMENT_DRYRUN"))

runLabel <- function(i) with(runs[i, ], paste0(scheduler.mode, "_fm", fireMultiplier, "_rep", rep))

## The code one run executes in a fresh Rscript session
runCode <- function(i) {
  r <- runs[i, , drop = FALSE]
  ov <- list(basenames = as.list(strsplit(r$basenames, ",")[[1]]),
             fireMultiplier = r$fireMultiplier,
             scheduler.mode = r$scheduler.mode,
             .rep = runLabel(i),
             verifyScenario = paste0(r$scheduler.mode, "fm", gsub("\\.", "", r$fireMultiplier)),  # no "_"
             verifyRep = as.integer(r$rep))
  if ("endYear" %in% names(r)) ov$times <- list(start = 0, end = r$endYear)
  paste0("runOverrides <- ", paste(deparse(ov, width.cutoff = 500L), collapse = " "),
         '; source("global.R")')
}

runOne <- function(i) {
  code <- runCode(i)
  log <- file.path("logs", paste0("run", i, "_", runLabel(i), ".log"))
  system2("Rscript", c("-e", shQuote(code)), stdout = log, stderr = log)
  ## the first run in a new project installs packages, then asks for a fresh R session
  if (any(grepl("Please restart R", readLines(log))))
    system2("Rscript", c("-e", shQuote(code)), stdout = log, stderr = log)
  log
}

if (dryRun) {
  for (i in seq_len(nrow(runs))) cat("Rscript -e ", shQuote(runCode(i)), "\n\n", sep = "")
} else {
  dir.create("logs", showWarnings = FALSE)
  ## the first run alone, so the others do not install packages at the same time
  runOne(1)
  if (nrow(runs) > 1)
    parallel::mclapply(seq_len(nrow(runs))[-1], runOne, mc.cores = nAtOnce)
}
