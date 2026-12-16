# cccandies-demo-202503B (WS3-FRESH)

A SpaDES model of forest harvest and fire in British Columbia timber supply areas (TSAs):
[ws3](https://github.com/UBC-FRESH/ws3) plans the harvest (`spades_ws3`, `spades_ws3_dataInit`),
[scfm](https://github.com/PredictiveEcology/scfm) burns the landscape, and `spades_ws3_landrAge`
keeps stand ages in step with both. `global.R` defines the run; `experiment.R` runs it over several
settings; `harvest-fire-200yr.R` runs the full 200-year set (harvest scheduling × fire, 5 replicates).

## Status

- Tested end to end on Ubuntu 24.04 in December 2026: the steps below from a fresh clone, and the
  20-run 200-year set. The modules and the R packages installed from GitHub are pinned to exact
  commits in `global.R`. SpaDES.project, Require, reticulate, the CRAN packages and the Python
  packages are not pinned; the `v0.1.0-allen` release notes list the main versions tested.
  Releases (tags such as `v0.1.0-allen`) mark tested states.
- This repository is kept in working order at those pins. Work on combining these modules with
  others (other harvest planners, fireSense, LandR growth) continues in
  [AllenLarocque/harvestIntegration](https://github.com/AllenLarocque/harvestIntegration).
- Changes are welcome as pull requests against `allen-dev`.

## Run on a new machine

### What you need

| | |
|---|---|
| OS | Linux (tested on Ubuntu 24.04, x86-64) |
| R | 4.4 or newer (scfmutils needs it), able to install packages into a user library |
| System libraries | GDAL, GEOS, PROJ, udunits2, libgit2, libcurl, OpenSSL (the usual `sf`/`terra`/`gert` build dependencies) |
| Tools | `git` and [`uv`](https://docs.astral.sh/uv/) on the `PATH` (uv provides Python 3.12; no system Python needed) |
| Network | GitHub, r-universe, CRAN (or a CRAN mirror), PyPI, `opendata.nfis.org` and the other public sources the scfm modules download from |
| Disk | about 30 GB with a shared input folder (see below): R packages, Python, the ws3 dataset (~4 GB), fire inputs (~22 GB), outputs and cache |
| RAM | 48 GB or more for one TSA 40 run with `n_ws3_workers = 1` (measured peaks 34–42 GB, at the end of the first simulated years); at least 52 GB with `global.R`'s default `n_ws3_workers = 10` (the year-0 ws3 step alone). The smallest run (`global_minimal.R`, TSA 41) peaks at about 15 GB. |

### Steps

1. Get the code and the four modules the model uses:

   ```sh
   git clone https://github.com/AllenLarocque/cccandies-demo-202503B.git
   cd cccandies-demo-202503B
   git submodule update --init modules/spades_ws3_dataInit modules/spades_ws3 \
       modules/spades_ws3_landrAge modules/scfm
   ```

2. Run the smallest model once (TSA 41, 10 years, one replicate). This first run installs
   everything:

   ```sh
   Rscript global_minimal.R
   ```

   It installs SpaDES.project, then lets `setupProject()` install all other R packages into a
   project library (under `~/.local/share/R/<folder name>/`) and write a `.Rprofile` that uses it.
   It downloads Python 3.12 with uv, creates the `r-reticulate` virtualenv with ws3 and DataLad,
   fetches the ws3 dataset with DataLad, downloads the fire inputs and calibrates scfm. If it stops
   after "Please restart R", run the same command again. It is done when it prints
   "simList saved in SpaDES.core:::savedSimEnv()$.sim" and exits with status 0. Outputs are in
   `output/minimal_tsa41/` (figures in `figures/`).

3. Run the experiment: fire multiplier 1.0 and 1.5 × ws3 scheduler mode `optimize` and
   `areacontrol` × 2 replicates, on TSA 40, each run in its own R session:

   ```sh
   Rscript experiment.R
   ```

   The settings are the `runs` table at the top of `experiment.R`. By default each run lasts as
   long as `times` in `global.R` (200 years) and uses `global.R`'s 10 ws3 worker processes. For a
   10-year test that fits in about 48 GB of RAM, add these two lines right after the
   `runs <- expand.grid(...)` call:

   ```r
   runs$endYear <- 10
   runs$n_ws3_workers <- 1L
   ```

   Any other column of `runs` is passed to `global.R` as the setting of the same name.

   Each run writes `logs/run<i>_<label>.log` and `output/<label>/`, where `<label>` is, for
   example, `optimize_fm1.5_rep1`. At the end `experiment.R` prints a table with each run's exit
   status (0 = success). `EXPERIMENT_DRYRUN=1 Rscript experiment.R` prints each run's code
   without running anything.

4. Optional: the full 200-year set on TSA 40, ws3 scheduler mode `optimize` and `areacontrol` ×
   fire multiplier 1.0 and 1.5 × 5 replicates (20 runs, one after the other, one ws3 worker):

   ```sh
   Rscript harvest-fire-200yr.R                       # all 20 runs, about 26 h
   HARVEST_FIRE_REPS=1 Rscript harvest-fire-200yr.R    # one replicate (4 runs), about 5 h
   HARVEST_FIRE_SKIP_DONE=1 Rscript harvest-fire-200yr.R  # resume an interrupted set: skip finished runs
   ```

   Replicate `r` sets `pythonSeed = r`, so ws3's harvest allocation repeats for the same
   replicate; fire and succession draw from R's random numbers, which are not seeded, so they
   differ between replicates (and between repeats of one). Labels end in `_200yr`, for example
   `areacontrol_fm1.5_rep3_200yr`. Each run needs about 44 GB of RAM. An `optimize` run writes
   about 8 GB to `output/<label>/`, almost all ws3 forest-model checkpoints (`fm_checkpoints/`);
   an `areacontrol` run about 90 MB. The set needs about 85 GB of free disk.

### How long it takes

| Step | First time | Again |
|---|---|---|
| `global_minimal.R` (installs, downloads, scfm calibration) | about 2–2.5 h at ~3 MB/s | about 20 min |
| `experiment.R`, 8 runs × 10 years on TSA 40, `n_ws3_workers = 1` | about 2 h (includes one scfm calibration per fire multiplier, 20–40 min each) | 5–10 min per run, about 1 h for all 8 |
| `harvest-fire-200yr.R`, 20 runs × 200 years on TSA 40 | (after `experiment.R`) | 86–115 min per `optimize` run, 49–66 min per `areacontrol` run; 25.8 h for all 20 (measured December 2026) |

Most of the first run is downloading: the ws3 dataset (~4 GB) and the land-cover rasters scfm
uses.

### Share downloads between runs (recommended)

Each output label (`.rep`) has its own `input/<label>/` folder, and a TSA 40 run puts about 22 GB of
fire inputs there. Without a shared folder, each of the 8 experiment runs downloads them again
(about 180 GB in all). Point `reproducible` at one folder before step 2; files are then downloaded
once and hard-linked into each run's folder (copied instead if the shared folder is on another
file system):

```sh
mkdir -p ~/spades-inputs
echo 'options(reproducible.inputPaths = path.expand("~/spades-inputs"))' >> "$(R RHOME)/etc/Rprofile.site"
```

If you cannot write to R's `etc/` folder, add the same `options(...)` line at the end of the
project's `.Rprofile` after step 2 has created it.

### Limits of the data

- The ws3 dataset ([cccandies_demo_input](https://github.com/UBC-FRESH/cccandies_demo_input),
  fetched with DataLad) covers five TSAs in north-east British Columbia: `tsa08`, `tsa16`,
  `tsa24`, `tsa40` and `tsa41`. Set them with `basenames` in `global.R` or the `basenames` column
  of `runs`.
- Its yield curves, analysis units and harvest targets are for those TSAs only; other areas need
  their own ws3 inputs.

### Troubleshooting

- `reticulate::install_python()` needs `patch` and a C toolchain. The launchers avoid it by passing
  uv's prebuilt Python (`R/launcherSetup.R`). If you source `global.R` directly, set `pythonPath`
  to a Python 3.12 that can create virtualenvs.
- If `Require::setLinuxBinaryRepo()` updates a package that others were built against (for
  example RcppParallel), reinstall the broken ones with
  `Require::Install(c("qs2", "stringfish"), install = "force")` and start a new R session.

- `setupProject()` adds `input/<label>` and `output/<label>` lines to `.gitignore` for each new
  label, so `git status` shows `.gitignore` as modified after a run.
- The scfm calibration ("Running calibrateFireRegimePolys()...") prints progress every few
  hundred fires. If it prints nothing for half an hour and its worker processes use no CPU, stop
  the run and start it again; this happened once in testing.

More detail on a container run: [`docs/run-in-container.md`](docs/run-in-container.md).
