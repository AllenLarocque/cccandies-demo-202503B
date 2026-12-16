## The 200-year harvest x fire runs on TSA 40: ws3 scheduler mode (optimize, areacontrol) x scfm fire
## multiplier (1.0, 1.5) x 5 replicates = 20 runs. Each replicate seeds ws3's Python random number
## generators with its number (pythonSeed = rep), so ws3's harvest allocation repeats; fire and
## succession use R's random numbers, which are not seeded, so replicates differ there.
## experiment.R runs the rows one after the other, each in its own R session; run i writes
## logs/run<i>_<label>.log and output/<label>/, with labels such as optimize_fm1.5_rep3_200yr.
##   Rscript harvest-fire-200yr.R                             # all 20 runs
##   HARVEST_FIRE_REPS=2,3 Rscript harvest-fire-200yr.R        # only these replicates
##   HARVEST_FIRE_SKIP_DONE=1 Rscript harvest-fire-200yr.R    # resume: skip runs that finished
##   EXPERIMENT_DRYRUN=1 Rscript harvest-fire-200yr.R         # print each run's code, run nothing
## One run takes about 50-65 min (areacontrol) or 85-115 min (optimize) and peaks at about 44 GB of RAM.
## An optimize run writes about 8 GB, almost all ws3 forest-model checkpoints
## (output/<label>/fm_checkpoints); an areacontrol run about 90 MB. All 20: about 26 h, 85 GB.

reps <- as.integer(strsplit(Sys.getenv("HARVEST_FIRE_REPS", "1,2,3,4,5"), ",")[[1]])
stopifnot(length(reps) > 0, !anyNA(reps))
runs <- expand.grid(fireMultiplier = c(1.0, 1.5), scheduler.mode = c("optimize", "areacontrol"),
                    rep = reps, basenames = "tsa40", stringsAsFactors = FALSE)
runs$endYear <- 200
runs$n_ws3_workers <- 1L  # one ws3 worker: ~44 GB per run instead of 52+ GB with global.R's 10
runs$pythonSeed <- runs$rep
labelSuffix <- "_200yr"
## HARVEST_FIRE_SKIP_DONE=1: leave out runs that already finished (their output folder holds the
## last year's ws3VerifyTables file), e.g. to resume a set after an interruption
if (nzchar(Sys.getenv("HARVEST_FIRE_SKIP_DONE"))) {
  done <- file.exists(file.path("output", with(runs, paste0(scheduler.mode, "_fm", fireMultiplier, "_rep", rep, labelSuffix)),
                                paste0("ws3VerifyTables_year", runs$endYear, ".rds")))
  message("Skipping ", sum(done), " finished run(s)"); runs <- runs[!done, , drop = FALSE]; rownames(runs) <- NULL
}

if (nrow(runs) > 0) source("experiment.R") else message("Nothing left to run")
