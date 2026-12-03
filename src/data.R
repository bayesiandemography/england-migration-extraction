command::use_renv()

suppressPackageStartupMessages({
  library(dplyr)
  library(agetime)
  library(command)
})

cmd_assign(.migration = "out/england-region-migration-2026-12-03.work/migration.rds",
           .exposure = "out/england-region-migration-2026-12-03.work/exposure.rds",
           .out = "out/england-region-migration-2026-12-03.work/data.csv")

## standard order of regions
region_levels <- c("North East",
                   "North West",
                   "Yorkshire and The Humber",
                   "East Midlands",
                   "West Midlands",
                   "East of England",
                   "London",
                   "South East",
                   "South West")


## Read -----------------------------------------------------------------------

migration <- readRDS(.migration)
exposure <- readRDS(.exposure)

## Assert inputs --------------------------------------------------------------

stopifnot(identical(names(migration), c("reg_orig", "reg_dest", "age", "sex", "time", "mig")),
          identical(names(exposure), c("region", "age", "sex", "time", "exposure")),
          !anyNA(migration), !anyNA(exposure),
          all(is.finite(exposure$exposure)), all(exposure$exposure >= 0))
regions <- sort(unique(migration$reg_orig))
years <- sort(unique(migration$time))
stopifnot(length(regions) == 9L, length(years) > 0L,
          identical(years, seq.int(min(years), max(years))),
          setequal(exposure$time, years), setequal(exposure$region, regions))
target_ages <- age_labels_one(lower_last = 90)
age_assert(target_ages, no_overlap = TRUE, no_gap = TRUE,
           no_total = TRUE, no_na = TRUE, has_open_right = TRUE)
stopifnot(is.factor(migration$age), identical(levels(migration$age), target_ages),
          is.factor(exposure$age), identical(levels(exposure$age), target_ages),
          setequal(migration$age, target_ages), setequal(exposure$age, target_ages))
stopifnot(setequal(migration$reg_orig, region_levels))
stopifnot(setequal(migration$reg_dest, region_levels))


## Join -----------------------------------------------------------------------

# Exposure is one row per origin-age-sex-year; it repeats across destinations.
out <- migration |>
  left_join(exposure, by = c("reg_orig" = "region", "age", "sex", "time"),
            relationship = "many-to-one") |>
  mutate(reg_orig = factor(reg_orig, levels = region_levels),
         reg_dest = factor(reg_dest, levels = region_levels)) |>
  arrange(time, reg_orig, reg_dest, sex, age)


## Round 'mig' ---------------------------------------------------------------

# Some regional sums are exactly .5, but DuckDB adds in parallel, in no fixed
# order, so they arrive a few ulps either side of .5. Rounding to 6 places
# first removes that noise, so the result does not change between runs.
out <- out |>
  mutate(mig = round(round(mig, 6)))


## Assert ---------------------------------------------------------------------

keys <- c("reg_orig", "reg_dest", "age", "sex", "time")
expected_rows <- length(regions) * (length(regions) - 1L) * length(target_ages) * 2L * length(years)
stopifnot(nrow(out) == expected_rows, !anyNA(out), !anyDuplicated(out[keys]),
          all(out$reg_orig != out$reg_dest),
          setequal(out$reg_orig, regions), setequal(out$reg_dest, regions),
          setequal(out$time, years), setequal(out$age, target_ages),
          setequal(out$sex, c("Female", "Male")),
          all(is.finite(out$mig)), all(out$mig >= 0),
          all(is.finite(out$exposure)), all(out$exposure >= 0),
          isTRUE(all.equal(sum(out$mig), sum(round(round(migration$mig, 6))), tolerance = 1e-10)),
          isTRUE(all(out$mig == round(out$mig))))

## Write ----------------------------------------------------------------------

dir.create(dirname(.out), recursive = TRUE, showWarnings = FALSE)
readr::write_csv(out, .out, na = "NA")
