# England migration extraction

This project produced the input data for
[`england-migration`](https://github.com/bayesiandemography/england-migration),
the analysis of migration between English regions. It reads the
[`ukmig`](https://github.com/bayesiandemography/ukmig) database of official
statistics on internal migration and population, and writes a single ZIP
containing `data.csv` and a `README.md` that documents it.

```text
ukmig                         database of cleaned ONS statistics
  └─> england-migration-extraction   (this project) selects, aggregates, packages
        └─> england-migration       analysis, which uses only the ZIP
```

The analysis needs only the ZIP, which is stored in `england-migration`. This
project is here to show how the ZIP was made, and to let others reproduce it.

## The data

`data.csv` has one row for each origin region, destination region, age, sex
and year. It holds:

- estimated moves between the nine English regions, for years ending 30 June
  2012–2024, by single year of age 0–89 and `90+`, and sex
- the person-years of exposure in the origin region for each cohort.

The data dictionary, [data-notes.md](data-notes.md), gives the columns, age and
time definitions, how exposure is calculated, sources and licence. The same
text, headed by the release's provenance, is the `README.md` inside the ZIP.

## Release used in the analysis

| | |
| --- | --- |
| ZIP | `england-region-migration-2026-12-03.zip` |
| `ukmig` database built at commit | `d6f8ad649770859853a3efcb8ce8e4f227b73a30` |
| Extraction code | tag `release-2026-12-03` |
| SHA-256 of `data.csv` | `c9e8204efd34ea992d4573218d4d3ebc7b2c981a4637b684b5633eb16414ab56` |

## Reproducing the data

Requirements: R 4.6.1, Git LFS, GNU Make, and the `zip` command.

1. Build the database. Clone `ukmig` beside this project, check out the commit
   above, and follow its README (`git lfs pull`, `renv::restore()`, `make`).
2. Clone this project, check out the tag, and restore its R packages:

   ```sh
   git checkout release-2026-12-03
   ```

   ```r
   renv::restore()
   ```

3. Build the ZIP:

   ```sh
   make OUT=out/england-region-migration-2026-12-03.zip
   ```

4. Check that the checksum of `out/england-region-migration-2026-12-03.work/data.csv`
   matches the one above, for example with `shasum -a 256`. The ZIP itself will
   not match byte for byte, because its README records when it was created.

The `Makefile` expects the database at `../ukmig/out/ukmig.duckdb`; supply
`DATABASE=/path/to/ukmig.duckdb` to use another location. The database is opened
read-only.

## How it works

Each script in `src/` writes one file, and the `Makefile` connects them.
Intermediate files are in `out/<release name>.work/`.

| Script | What it does | Output |
| --- | --- | --- |
| `src/migration.R` | Extracts moves between regions, and combines ages into 0–89 and `90+` | `migration.rds` |
| `src/population.R` | Extracts regional population at each 30 June needed | `population.rds` |
| `src/births.R` | Extracts regional births by sex and year | `births.rds` |
| `src/exposure.R` | Calculates origin exposure from population and births | `exposure.rds` |
| `src/data.R` | Joins exposure to the flows and rounds migration | `data.csv` |
| `src/notes.R` | Adds provenance to `data-notes.md` | `README.md` |
| `src/zip.R` | Packages `data.csv` and `README.md`, and checks the archive | the ZIP |

Each script checks its output before writing it: the full grid of regions, ages,
sexes and years, unique keys, no missing or negative values, and unchanged
totals when ages are combined.

## Licence

The code is released under the MIT licence; see [LICENSE](LICENSE). The data are
adapted from Office for National Statistics data, licensed under the
[Open Government Licence v3.0](https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/).
