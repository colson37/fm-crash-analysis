# Fargo-Moorhead Crash Analysis: Fargo + Moorhead combined (InForum project)

Analysis of police-reported crashes on both sides of the river: Fargo and West Fargo (North Dakota,
2023 to 2025) and Moorhead, Dilworth and Glyndon (Minnesota, Jan 2025 to Oct 2026), 8,406 crashes in
all, for our client, InForum. This is descriptive analysis: it shows where, when and under what
conditions crashes happen, and does not show that one factor caused another.

## How to open and run
1. Open `fargo-moorhead-crash-analysis.Rproj` in RStudio (this sets the working folder correctly).
2. Install packages once:
   `install.packages(c("tidyverse", "here", "scales", "viridis", "sf", "terra", "maptiles"))`
   (tidyverse must include dplyr 1.1.0 or newer; `sf`, `terra` and `maptiles` are only for the satellite map.)
3. Run the scripts in order (internet needed for the satellite map in step 2):
   ```r
   source("src/01_clean_fargo_moorhead.R")      # raw data -> data/processed/
   source("src/02_visualize_fargo_moorhead.R")  # processed data -> outputs/figures/
   ```

## Folder layout
```
fargo-moorhead-crash-analysis.Rproj
README.md
data/
  raw/         fargo_moorhead_crashes_moorhead_layout.csv   original file, never edited
  processed/   fargo_moorhead_crashes_clean.rds, .csv       made by src/01_clean_fargo_moorhead.R
docs/
  data_sources.md      raw data description + citation, processed data provenance, script table
  data_dictionary.md   every column in the cleaned data
src/
  01_clean_fargo_moorhead.R       clean the raw data
  02_visualize_fargo_moorhead.R   make the figures
notebooks/                        (for future write-ups)
outputs/
  figures/                        PNG charts made by src/02_visualize_fargo_moorhead.R
```
File names include `fargo_moorhead` / `fm_`, so this project can sit in the same repo as the
Moorhead-only project without overwriting its files.

## How everything connects
| Step | Input | Script | Output |
|---|---|---|---|
| 1. Clean | `data/raw/fargo_moorhead_crashes_moorhead_layout.csv` | `src/01_clean_fargo_moorhead.R` | `data/processed/fargo_moorhead_crashes_clean.rds` and `.csv` |
| 2. Visualize | `data/processed/fargo_moorhead_crashes_clean.rds` (+ satellite imagery for fig08) | `src/02_visualize_fargo_moorhead.R` | `outputs/figures/fm_fig01` to `fm_fig10` |

Each script starts with a header listing its description, input and output.
Citation and description for the raw data: `docs/data_sources.md`.

## Scope notes
- The two states' data cover different years (ND 2023-2025, MN Jan 2025 to Oct 28, 2026), and only 2025 overlaps.
  Charts use per-day rates and percentages so the different spans do not mislead.
- Road name, road type, posted speed limit, distraction and contributing factors were recorded only for the
  Minnesota crashes, so fig09 and fig10 use Minnesota crashes only.
- Counts are not adjusted for traffic volume or population.
- 305 crashes with a time of exactly midnight (likely "time not recorded") are left out of the hour-of-day chart.
