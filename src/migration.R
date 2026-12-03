command::use_renv()

suppressPackageStartupMessages({
  library(agetime)
  library(command)
  library(dplyr)
  library(DBI)
})

cmd_assign(.database = "../ukmig/out/ukmig.duckdb",
           .out = "out/england-region-migration-2026-12-03.work/migration.rds")

## Extract --------------------------------------------------------------------

# Inter-region moves only; local authorities are aggregated in the database.
con <- dbConnect(duckdb::duckdb(), dbdir = .database, read_only = TRUE,
                      config = list(memory_limit = "2GB", threads = "2"))
tryCatch({
  regions <- dbGetQuery(con, "SELECT DISTINCT region FROM region_lookup ORDER BY region")$region
  years <- dbGetQuery(con, "SELECT DISTINCT time FROM mig ORDER BY time")$time
  stopifnot(length(regions) == 9L, !anyNA(regions), length(years) > 0L,
            identical(years, seq.int(min(years), max(years))))
  migration <- dbGetQuery(con, "SELECT ro.region AS reg_orig,
    rd.region AS reg_dest, m.age, m.sex, m.time, SUM(m.value) AS mig
    FROM mig AS m
    INNER JOIN region_lookup AS ro ON m.outla = ro.lad23cd
    INNER JOIN region_lookup AS rd ON m.inla = rd.lad23cd
    WHERE ro.region <> rd.region
    GROUP BY ro.region, rd.region, m.age, m.sex, m.time")

}, finally = dbDisconnect(con, shutdown = TRUE))

target_ages <- age_labels_one(lower_last = 90)
age_assert(target_ages, no_overlap = TRUE, no_gap = TRUE,
           no_total = TRUE, no_na = TRUE, has_open_right = TRUE)

migration_totals <- migration |>
  group_by(time, sex) |> summarise(value = sum(mig), .groups = "drop") |>
  arrange(time, sex)
migration <- migration |>
  mutate(age = age_coarsen_to(age, to = target_ages)) |>
  group_by(reg_orig, reg_dest, age, sex, time) |>
  summarise(mig = sum(mig), .groups = "drop")

## Assert ---------------------------------------------------------------------

coarsened_totals <- migration |>
  group_by(time, sex) |> summarise(value = sum(mig), .groups = "drop") |>
  arrange(time, sex)
keys <- c("reg_orig", "reg_dest", "age", "sex", "time")
stopifnot(isTRUE(all.equal(migration_totals, coarsened_totals, tolerance = 1e-10)),
          !anyNA(migration), !anyDuplicated(migration[keys]),
          setequal(migration$reg_orig, regions), setequal(migration$reg_dest, regions),
          all(migration$reg_orig != migration$reg_dest),
          is.factor(migration$age), identical(levels(migration$age), target_ages),
          setequal(migration$age, target_ages), setequal(migration$time, years),
          setequal(migration$sex, c("Female", "Male")),
          nrow(migration) == length(regions) * (length(regions) - 1L) *
            length(target_ages) * 2L * length(years),
          all(is.finite(migration$mig)), all(migration$mig >= 0))

## Write ----------------------------------------------------------------------

migration <- migration |> arrange(time, reg_orig, reg_dest, sex, age)
dir.create(dirname(.out), recursive = TRUE, showWarnings = FALSE)
saveRDS(migration, .out)
