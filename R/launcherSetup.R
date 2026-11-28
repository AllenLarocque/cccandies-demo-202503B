## Setup shared by the launchers (global_minimal.R, experiment.R) that source global.R in a fresh container.

# The site library is read-only and global.R's bootstrap installs reticulate before setupProject() has
# set up the project library. Put setupProject()'s default project library (as in
# SpaDES.project:::.libPathDefault()) first so the bootstrap installs there too. After the first run,
# the .Rprofile that setupProject() writes does this.
launcherProjectLibrary <- function() {
  if (!file.exists(".Rprofile")) {
    projLib <- file.path(tools::R_user_dir(basename(getwd()), which = "data"), "packages",
                         R.version$platform, substr(getRversion(), 1, 3))
    dir.create(projLib, recursive = TRUE, showWarnings = FALSE)
    .libPaths(c(projLib, .libPaths()))
  }
  invisible(.libPaths())
}

# reticulate::install_python() builds Python from source with pyenv, which needs `patch` (not in
# this image), and the system Python lacks venv (python3-venv). Use uv's prebuilt CPython 3.12
# instead (the same one reticulate itself downloads). Returns the path to pass as `pythonPath`.
launcherManagedPython <- function() {
  system2("uv", c("python", "install", "3.12"))
  system2("uv", c("python", "find", "--managed-python", "3.12"), stdout = TRUE)
}
