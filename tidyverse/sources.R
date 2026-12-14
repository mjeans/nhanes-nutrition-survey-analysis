# Shared with the Python analysis: verify the same three CDC files before use.
read_inputs <- function(cache = "data/raw") {
  manifest <- jsonlite::read_json("data/source-manifest.json")
  dir.create(cache, recursive = TRUE, showWarnings = FALSE)
  read_cdc <- function(filename) {
    entry <- manifest[[filename]]
    expected <- paste0("https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/2017/DataFiles/", filename)
    stopifnot(identical(entry$url, expected))
    path <- file.path(cache, filename)
    verify <- function(file) {
      if (!identical(digest::digest(file = file, algo = "sha256"), entry$sha256)) {
        stop("SHA-256 mismatch for ", filename, ". Check the CDC source and manifest.")
      }
    }
    if (!file.exists(path)) {
      tmp <- tempfile(tmpdir = cache)
      on.exit(unlink(tmp), add = TRUE)
      download.file(entry$url, tmp, mode = "wb", quiet = TRUE)
      verify(tmp)
      if (!file.rename(tmp, path)) stop("Could not cache ", filename)
    } else {
      verify(path)
    }
    foreign::read.xport(path) |> tibble::as_tibble()
  }
  files <- c(demo = "DEMO_J.XPT", day1 = "DR1TOT_J.XPT", day2 = "DR2TOT_J.XPT")
  purrr::map(files, read_cdc)
}
