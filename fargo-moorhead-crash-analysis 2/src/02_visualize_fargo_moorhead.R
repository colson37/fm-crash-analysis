# ==============================================================================
# 02_visualize_fargo_moorhead.R
# ==============================================================================
# DESCRIPTION
#   Makes the exploratory charts for the combined Fargo-Moorhead crash data
#   (North Dakota: Fargo and West Fargo; Minnesota: Moorhead, Dilworth, Glyndon),
#   organized around the questions from our literature review:
#     WHEN do crashes happen?   fig01 month by month, fig02 season (per day),
#                               fig03 day of week x hour of day
#     WHAT conditions?          fig04 snow/ice road surfaces by month
#     HOW SEVERE?               fig05 by city, fig06 by intersection type,
#                               fig07 which factors go with serious/fatal crashes
#     WHERE?                    fig08 hotspot map on a satellite basemap
#     HOW MANY PER DAY?         fig11 traffic deaths per day, fig12 crashes per day
#                               (histograms of daily counts)
#     Minnesota only            fig09 severity by road type, fig10 posted speed limit
#                               (road type and speed limit were not recorded for the
#                               North Dakota crashes)
#
#   These are descriptive charts. They show patterns in the data and do not show
#   that one factor CAUSED another. Counts are not adjusted for traffic volume or
#   population (the file has neither). The two states' data cover different years
#   (ND 2023-2025, MN Jan 2025 - Oct 2026) and come from different sources, so the
#   charts compare patterns more than exact levels.
#
# INPUT
#   data/processed/fargo_moorhead_crashes_clean.rds  (from src/01_clean_fargo_moorhead.R)
#
# OUTPUT  (PNG files in outputs/figures/)
#   fm_fig01_crashes_by_month.png
#   fm_fig02_crashes_per_day_by_season.png
#   fm_fig03_day_hour_heatmap.png
#   fm_fig04_snow_ice_surface_by_month.png
#   fm_fig05_severity_by_city.png
#   fm_fig06_severity_by_intersection.png
#   fm_fig07_serious_or_fatal_by_factor.png
#   fm_fig08_crash_hotspot_map.png
#   fm_fig09_mn_severity_by_road_type.png
#   fm_fig10_mn_speed_limit_injury_share.png
#   fm_fig11_deaths_per_day_histogram.png
#   fm_fig12_crashes_per_day_histogram.png
#
# HOW TO RUN
#   Run src/01_clean_fargo_moorhead.R first. Then, with
#   fargo-moorhead-crash-analysis.Rproj open:
#       source("src/02_visualize_fargo_moorhead.R")
#   Needs: tidyverse, here, scales, viridis, and (for the satellite map only)
#          sf, terra, maptiles
#          install.packages(c("tidyverse", "here", "scales", "viridis",
#                             "sf", "terra", "maptiles"))
#   fig08 downloads satellite imagery the first time it runs (needs internet).
# ==============================================================================

library(tidyverse)
library(here)
library(scales)
library(viridis)

crashes <- readRDS(here("data", "processed", "fargo_moorhead_crashes_clean.rds"))

fig_dir <- here("outputs", "figures")
dir.create(fig_dir, showWarnings = FALSE, recursive = TRUE)

n_total <- nrow(crashes)
windows <- crashes %>%
  group_by(state) %>%
  summarise(first_day = min(crash_date), last_day = max(crash_date), n = n(), .groups = "drop")
nd_win <- filter(windows, state == "North Dakota")
mn_win <- filter(windows, state == "Minnesota")

# ---- Shared look -------------------------------------------------------------
navy <- "#1F3A5F"
state_cols <- c("North Dakota" = "#1F3A5F", "Minnesota" = "#2A9D8F")
state_labs <- c("North Dakota" = "North Dakota (Fargo, West Fargo)",
                "Minnesota"    = "Minnesota (Moorhead, Dilworth, Glyndon)")
sev_cols <- c("No apparent injury"       = "#B8C2CC",
              "Possible / minor injury"  = "#F0A44B",
              "Serious injury or death"  = "#C0392B")

theme_set(
  theme_minimal(base_size = 12) +
    theme(
      plot.title       = element_text(face = "bold", size = 15),
      plot.subtitle    = element_text(color = "grey30", margin = margin(b = 10)),
      plot.caption     = element_text(color = "grey40", size = 9, hjust = 0),
      plot.title.position   = "plot",
      plot.caption.position = "plot",
      panel.grid.minor = element_blank(),
      panel.grid.major.x = element_blank(),
      axis.title       = element_text(color = "grey30"),
      legend.position  = "top"
    )
)

data_caption <- function(extra = NULL) {
  base <- paste0("Data: Fargo and West Fargo, ND (", format(nd_win$first_day, "%b %Y"), " to ",
                 format(nd_win$last_day, "%b %Y"), ") and Moorhead, Dilworth and Glyndon, MN (",
                 format(mn_win$first_day, "%b %Y"), " to ", format(mn_win$last_day, "%b %d, %Y"),
                 "); n = ", comma(n_total), " crashes.")
  if (is.null(extra)) base else paste(base, extra, sep = "\n")
}

mn_caption <- function(extra = NULL) {
  base <- paste0("Data: Moorhead, Dilworth and Glyndon, MN crashes only (",
                 format(mn_win$first_day, "%b %d, %Y"), " to ", format(mn_win$last_day, "%b %d, %Y"),
                 "); n = ", mn_win$n, ". Road type and speed limit were not recorded for North Dakota crashes.")
  if (is.null(extra)) base else paste(base, extra, sep = "\n")
}

save_fig <- function(plot, name, width = 9, height = 5.5) {
  ggsave(file.path(fig_dir, name), plot, width = width, height = height,
         dpi = 200, bg = "white")
  message("saved ", name)
}

# Three-level severity used in several charts
crashes <- crashes %>%
  mutate(
    severity_group = case_when(
      ksi                                    ~ "Serious injury or death",
      crash_severity == "No Apparent Injury" ~ "No apparent injury",
      .default                               = "Possible / minor injury"
    ),
    severity_group = factor(severity_group, levels = names(sev_cols))
  )

overall_ksi <- mean(crashes$ksi)

# ==============================================================================
# fig01: crashes per month, by state
# ==============================================================================
monthly <- crashes %>%
  count(month_start = lubridate::floor_date(crash_date, "month"), state)

fig01 <- ggplot(monthly, aes(month_start, n, fill = state)) +
  geom_col(width = 25) +
  scale_fill_manual(values = state_cols, labels = state_labs, name = NULL) +
  scale_x_date(breaks = seq(as.Date("2023-01-01"), as.Date("2026-10-01"), by = "6 months"),
               date_labels = "%b\n%Y", expand = expansion(mult = 0.01)) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.08))) +
  labs(title = "Crashes by month",
       subtitle = "North Dakota data cover 2023 to 2025; Minnesota data cover Jan 2025 to Oct 2026 (the two overlap in 2025)",
       x = NULL, y = "Crashes",
       caption = data_caption("Bars are stacked where both sources cover the same month. The two sources cover different cities."))
save_fig(fig01, "fm_fig01_crashes_by_month.png", width = 10)

# ==============================================================================
# fig02: crashes PER DAY by season, by state
#   Each source covers a different span of days, so dividing by the days observed in
#   each season makes seasons comparable within a state.
#   (Season definition matches 01_clean_fargo_moorhead.R: Dec-Feb winter,
#   Mar-May spring, Jun-Aug summer, Sep-Nov fall.)
# ==============================================================================
season_of_month <- function(m) {
  case_when(m %in% c(12, 1, 2) ~ "Winter", m %in% 3:5 ~ "Spring",
            m %in% 6:8 ~ "Summer", .default = "Fall")
}

days_by_season <- windows %>%
  rowwise() %>%
  reframe(state = state, date = seq(first_day, last_day, by = "day")) %>%
  mutate(season = season_of_month(lubridate::month(date))) %>%
  count(state, season, name = "days_observed")

season_rate <- crashes %>%
  count(state, season = as.character(season), name = "crashes") %>%
  left_join(days_by_season, by = c("state", "season")) %>%
  mutate(per_day = crashes / days_observed,
         season = factor(season, levels = c("Winter", "Spring", "Summer", "Fall")))

fig02 <- ggplot(season_rate, aes(season, per_day, fill = state)) +
  geom_col(position = position_dodge(width = 0.8), width = 0.75) +
  geom_text(aes(label = sprintf("%.2f", per_day)), position = position_dodge(width = 0.8),
            vjust = -0.5, size = 3.6, color = "grey25") +
  scale_fill_manual(values = state_cols, labels = state_labs, name = NULL) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.12))) +
  labs(title = "Crash rate by season",
       subtitle = "Average crashes per day; winter is the highest season on both sides of the river",
       x = NULL, y = "Crashes per day",
       caption = data_caption("The two sources cover different cities, so compare each one's seasonal pattern, not the levels.\nSeasons: winter = Dec-Feb, spring = Mar-May, summer = Jun-Aug, fall = Sep-Nov."))
save_fig(fig02, "fm_fig02_crashes_per_day_by_season.png")

# ==============================================================================
# fig03: day of week x hour of day
#   Crashes with a time of exactly 00:00:00 are left out: that value looks like a
#   "time not recorded" default (see 01_clean_fargo_moorhead.R).
# ==============================================================================
timed <- filter(crashes, !time_likely_default)

dow_hour <- timed %>%
  count(day_of_week, hour) %>%
  complete(day_of_week, hour = 0:23, fill = list(n = 0))

fig03 <- ggplot(dow_hour, aes(hour, fct_rev(day_of_week), fill = n)) +
  geom_tile(color = "white", linewidth = 0.5) +
  scale_fill_viridis_c(option = "mako", direction = -1, name = "Crashes",
                       labels = comma) +
  scale_x_continuous(breaks = seq(0, 23, 3),
                     labels = c("12 am", "3 am", "6 am", "9 am", "12 pm",
                                "3 pm", "6 pm", "9 pm"),
                     expand = c(0, 0)) +
  labs(title = "When crashes happen: day of week and hour",
       subtitle = "Weekday afternoons, especially 3 to 6 pm, are the busiest; weekends are lighter",
       x = "Hour of day (local time)", y = NULL,
       caption = data_caption(paste0(comma(sum(crashes$time_likely_default)),
                                     " crashes with a recorded time of exactly midnight are left out (likely \"time not recorded\")."))) +
  theme(panel.grid = element_blank(), legend.position = "right")
save_fig(fig03, "fm_fig03_day_hour_heatmap.png", height = 4.8)

# ==============================================================================
# fig04: share of crashes on snow / ice / slush surfaces, by calendar month
#   Uses a PERCENT (not a count) because the two sources cover different numbers
#   of years.
# ==============================================================================
surface_month <- crashes %>%
  filter(!is.na(surface_group)) %>%
  group_by(state, month_name) %>%
  summarise(n = n(), share = mean(surface_group == "Snow / ice / slush"), .groups = "drop")

fig04 <- ggplot(surface_month, aes(month_name, share, fill = state)) +
  geom_col(position = position_dodge(width = 0.8), width = 0.75) +
  scale_fill_manual(values = state_cols, labels = state_labs, name = NULL) +
  scale_y_continuous(labels = percent, expand = expansion(mult = c(0, 0.08))) +
  labs(title = "Share of crashes on snow, ice or slush",
       subtitle = "By calendar month; it is a share of that month's crashes, not a count",
       x = NULL, y = "% of crashes",
       caption = data_caption("The two states' data come from different sources, so compare the pattern more than the exact percentages.\nCrashes with an unknown road surface are excluded."))
save_fig(fig04, "fm_fig04_snow_ice_surface_by_month.png")

# ==============================================================================
# fig05: severity by city (100% stacked)
# ==============================================================================
city_sev <- crashes %>% mutate(city = fct_rev(city))
city_n <- city_sev %>% count(city)

fig05 <- ggplot(city_sev, aes(city, fill = fct_rev(severity_group))) +
  geom_bar(position = "fill", width = 0.7) +
  geom_text(data = city_n, aes(city, 1.01, label = paste0("n = ", comma(n))),
            inherit.aes = FALSE, hjust = 0, size = 3.2, color = "grey25") +
  coord_flip(clip = "off") +
  scale_y_continuous(labels = percent, expand = expansion(mult = c(0, 0.01))) +
  scale_fill_manual(values = sev_cols, breaks = names(sev_cols), name = NULL) +
  labs(title = "Crash severity by city",
       subtitle = "Share of each city's crashes by worst injury; most crashes involve no apparent injury",
       x = NULL, y = "% of crashes",
       caption = data_caption("Glyndon and Dilworth have few crashes, so their percentages are not reliable on their own.")) +
  theme(panel.grid.major.x = element_line(color = "grey90"),
        panel.grid.major.y = element_blank(), plot.margin = margin(5.5, 45, 5.5, 5.5))
save_fig(fig05, "fm_fig05_severity_by_city.png", height = 4.8)

# ==============================================================================
# fig06: severity by intersection group (100% stacked)
# ==============================================================================
int_sev <- crashes %>%
  mutate(intersection_group = fct_infreq(as.character(intersection_group)) %>% fct_rev())
int_n <- int_sev %>% count(intersection_group)

inj_by_int <- crashes %>%
  group_by(intersection_group) %>% summarise(inj = mean(injury_crash), .groups = "drop")
inj_int <- inj_by_int$inj[inj_by_int$intersection_group == "Intersection"]
inj_not <- inj_by_int$inj[inj_by_int$intersection_group == "Not at intersection"]

fig06 <- ggplot(int_sev, aes(intersection_group, fill = fct_rev(severity_group))) +
  geom_bar(position = "fill", width = 0.7) +
  geom_text(data = int_n, aes(intersection_group, 1.01, label = paste0("n = ", comma(n))),
            inherit.aes = FALSE, hjust = 0, size = 3.2, color = "grey25") +
  coord_flip(clip = "off") +
  scale_y_continuous(labels = percent, expand = expansion(mult = c(0, 0.01))) +
  scale_fill_manual(values = sev_cols, breaks = names(sev_cols), name = NULL) +
  labs(title = "Crash severity by where on the road it happened",
       subtitle = sprintf("%s of intersection crashes involved an injury, versus %s of crashes not at an intersection",
                          percent(inj_int, accuracy = 1), percent(inj_not, accuracy = 1)),
       x = NULL, y = "% of crashes",
       caption = data_caption("Intersection = four-way, T, intersection-related or roundabout. Interchange / ramp includes entrance and exit ramps.")) +
  theme(panel.grid.major.x = element_line(color = "grey90"),
        panel.grid.major.y = element_blank(), plot.margin = margin(5.5, 45, 5.5, 5.5))
save_fig(fig06, "fm_fig06_severity_by_intersection.png", height = 4.6)

# ==============================================================================
# fig07: which factors go with serious injury or death?
#   For each factor: of the crashes WITH that factor, what share were serious or
#   fatal? Compared with all crashes (dashed line). Factors overlap (a crash can have
#   several), and this shows association, not cause.
# ==============================================================================
factor_flags <- crashes %>%
  transmute(
    state, ksi,
    `Pedestrian or bicyclist involved` = nonmotorist_involved != "None",
    `Alcohol or drugs involved`        = alcohol_or_drug_related,
    `Speed-related`                    = speed_related,
    `Commercial vehicle involved`      = commercial_vehicle_involved,
    `Senior driver involved`           = senior_driver_involved,
    `Teen driver involved`             = teen_driver_involved,
    `In a work zone`                   = in_workzone
  ) %>%
  pivot_longer(-c(state, ksi), names_to = "factor", values_to = "present") %>%
  filter(present) %>%
  group_by(factor) %>%
  summarise(n = n(), n_ksi = sum(ksi), share = n_ksi / n, .groups = "drop") %>%
  arrange(desc(share))

fig07 <- ggplot(factor_flags, aes(fct_reorder(factor, share), share)) +
  geom_col(fill = navy, width = 0.65) +
  geom_hline(yintercept = overall_ksi, linetype = "dashed", color = "#C0392B") +
  annotate("text", x = 0.55, y = overall_ksi, hjust = -0.1, vjust = 0, size = 3.3, color = "#C0392B",
           label = paste0("All crashes: ", percent(overall_ksi, accuracy = 0.1))) +
  # white label boxes keep the text readable where it crosses the dashed line
  geom_label(aes(label = sprintf("%s  (%d of %s)", percent(share, accuracy = 0.1), n_ksi, comma(n))),
             hjust = 0, nudge_y = 0.002, fill = "white", label.size = 0, size = 3.4, color = "grey25") +
  coord_flip() +
  scale_y_continuous(labels = percent, expand = expansion(mult = c(0, 0.38))) +
  labs(title = "Which crashes are most likely to be serious or fatal?",
       subtitle = "Share of crashes with each factor that involved a serious injury or death; the factors overlap",
       x = NULL, y = "% of crashes with the factor that were serious or fatal",
       caption = data_caption("A pattern in the data, not proof that a factor caused the injury. Factors can overlap in the same crash.")) +
  theme(panel.grid.major.x = element_line(color = "grey90"),
        panel.grid.major.y = element_blank())
save_fig(fig07, "fm_fig07_serious_or_fatal_by_factor.png", height = 5)

# ==============================================================================
# fig08: hotspot map on a satellite basemap
#   2-D kernel density of crash locations drawn over satellite imagery (Esri World
#   Imagery). Layers, bottom to top:
#     1. satellite imagery
#     2. a semi-transparent dark overlay (veil_alpha) so the colors stand out
#     3. semi-transparent density shading (heat_alpha): brighter = more crashes nearby
#     4. crash locations (white dots) and serious / fatal crashes (red dots)
#   The imagery is downloaded the first time this runs, so it needs an internet
#   connection. If the download fails (or the packages are not installed), the map is
#   saved on a plain background instead of stopping the script.
# ==============================================================================
map_zoom   <- 12     # imagery detail: 12 = good for this area; 13 = sharper but slower
veil_alpha <- 0.35   # dark overlay strength (0 = none, 1 = black)
heat_alpha <- 0.60   # density shading strength

# Window for the map: the range of the crash locations plus a small margin
pad <- 0.01
map_xlim <- range(crashes$longitude) + c(-pad, pad)
map_ylim <- range(crashes$latitude)  + c(-pad, pad)

# Real city-center coordinates (GeoNames / public place coordinates). A diamond marks
# each center; the label sits off to the side with a short line to its diamond.
city_labels <- tribble(
  ~city,        ~longitude, ~latitude, ~label_lon, ~label_lat,
  "West Fargo", -96.9004,   46.8750,   -96.9000,   46.9350,
  "Fargo",      -96.7898,   46.8772,   -96.8350,   46.9500,
  "Moorhead",   -96.7695,   46.8739,   -96.7400,   46.9350,
  "Dilworth",   -96.7030,   46.8765,   -96.6800,   46.9200,
  "Glyndon",    -96.5800,   46.8733,   -96.5900,   46.9200
)

# Download satellite imagery for the map window and return it as a matrix of colors
# plus its extent, ready for annotation_raster().
fetch_satellite <- function(xlim, ylim, zoom) {
  box <- sf::st_as_sfc(sf::st_bbox(c(xmin = xlim[1], xmax = xlim[2], ymin = ylim[1], ymax = ylim[2]),
                                   crs = sf::st_crs(4326)))
  r <- maptiles::get_tiles(box, provider = "Esri.WorldImagery", zoom = zoom,
                           crop = TRUE, project = TRUE)
  v <- terra::values(r)                                   # one row per pixel: red, green, blue
  colors <- grDevices::rgb(v[, 1], v[, 2], v[, 3], maxColorValue = 255)
  e <- as.vector(terra::ext(r))                           # xmin, xmax, ymin, ymax
  list(image = matrix(colors, nrow = terra::nrow(r), ncol = terra::ncol(r), byrow = TRUE),
       xmin = e[[1]], xmax = e[[2]], ymin = e[[3]], ymax = e[[4]])
}

build_map <- function(sat) {
  has_sat <- !is.null(sat)
  p <- ggplot(crashes, aes(longitude, latitude))
  if (has_sat) {
    p <- p +
      annotation_raster(sat$image, xmin = sat$xmin, xmax = sat$xmax,
                        ymin = sat$ymin, ymax = sat$ymax, interpolate = TRUE) +
      annotate("rect", xmin = -Inf, xmax = Inf, ymin = -Inf, ymax = Inf,
               fill = "black", alpha = veil_alpha)
  }
  p +
    # Density is scaled 0-1 (1 = the densest spot); areas below 5% are left unshaded
    stat_density_2d_filled(contour_var = "ndensity",
                           breaks = c(0.05, 0.1, 0.2, 0.35, 0.5, 0.7, 1),
                           alpha = heat_alpha, show.legend = FALSE) +
    geom_point(size = 0.25, color = if (has_sat) "white" else "grey20", alpha = 0.35) +
    geom_point(data = filter(crashes, ksi), shape = 21, size = 1.9, stroke = 0.4,
               fill = "#E63946", color = "white", alpha = 0.95) +
    # City centers and labels
    geom_segment(data = city_labels, aes(x = longitude, y = latitude, xend = label_lon, yend = label_lat),
                 color = if (has_sat) "white" else "grey40", linewidth = 0.4) +
    geom_point(data = city_labels, shape = 23, size = 3, stroke = 1, fill = "white", color = "black") +
    geom_label(data = city_labels, aes(label_lon, label_lat, label = city), size = 3.8,
               fontface = "bold", alpha = 0.92) +
    scale_fill_viridis_d(option = "plasma", begin = 0.15, direction = 1) +
    coord_quickmap(xlim = map_xlim, ylim = map_ylim, expand = FALSE) +
    labs(title = "Where crashes cluster",
         subtitle = sprintf("Brighter shading = more crashes nearby. Red dots = serious injury or fatal crashes (n = %d)", sum(crashes$ksi)),
         x = NULL, y = NULL,
         caption = str_wrap(data_caption(), 120) %>%
           paste0("\nShading is relative to the densest spot in the data and depends on the smoothing choice. Diamonds mark city centers.",
                  if (has_sat) "\nImagery: Esri, Maxar, Earthstar Geographics, and the GIS User Community" else "")) +
    theme(legend.position = "none", panel.grid.major = element_line(color = "grey92"))
}

sat <- tryCatch(
  fetch_satellite(map_xlim, map_ylim, map_zoom),
  error = function(e) {
    message("Could not get the satellite imagery (", conditionMessage(e), ").\n",
            "Saving the map on a plain background. Check your internet connection and that ",
            "sf, terra and maptiles are installed, then rerun to add it.")
    NULL
  }
)
save_fig(build_map(sat), "fm_fig08_crash_hotspot_map.png", width = 9.5, height = 6.8)

# ==============================================================================
# fig09 (Minnesota only): severity by road type (100% stacked)
# ==============================================================================
mn <- filter(crashes, state == "Minnesota")

road_sev <- mn %>%
  filter(roadway_class != "Not on roadway") %>%
  mutate(roadway_class = fct_infreq(as.character(roadway_class)) %>% fct_rev())
road_n <- road_sev %>% count(roadway_class)

fig09 <- ggplot(road_sev, aes(roadway_class, fill = fct_rev(severity_group))) +
  geom_bar(position = "fill", width = 0.7) +
  geom_text(data = road_n, aes(roadway_class, 1.01, label = paste0("n = ", n)),
            inherit.aes = FALSE, hjust = 0, size = 3.2, color = "grey25") +
  coord_flip(clip = "off") +
  scale_y_continuous(labels = percent, expand = expansion(mult = c(0, 0.01))) +
  scale_fill_manual(values = sev_cols, breaks = names(sev_cols), name = NULL) +
  labs(title = "Minnesota crash severity by road type",
       subtitle = "Share of each road type's crashes by worst injury; most crashes involve no apparent injury",
       x = NULL, y = "% of crashes",
       caption = mn_caption("Road types with few crashes (state highway, township/private) are not reliable on their own.")) +
  theme(panel.grid.major.x = element_line(color = "grey90"),
        panel.grid.major.y = element_blank(), plot.margin = margin(5.5, 40, 5.5, 5.5))
save_fig(fig09, "fm_fig09_mn_severity_by_road_type.png", height = 5)

# ==============================================================================
# fig10 (Minnesota only): share of injury crashes by posted speed limit
#   Speed-limit groups are tied to road type (high limits are mostly interstate and
#   highway), so this does not show that speed alone causes injury.
# ==============================================================================
speed_inj <- mn %>%
  filter(!is.na(speed_limit_group)) %>%
  group_by(speed_limit_group) %>%
  summarise(n = n(), injury = sum(injury_crash), share = injury / n, .groups = "drop")

fig10 <- ggplot(speed_inj, aes(speed_limit_group, share)) +
  geom_col(fill = navy, width = 0.65) +
  geom_text(aes(label = paste0(percent(share, accuracy = 1), "\n(", injury, " of ", n, ")")),
            vjust = -0.3, size = 3.4, color = "grey25", lineheight = 0.95) +
  scale_y_continuous(labels = percent, expand = expansion(mult = c(0, 0.2))) +
  labs(title = "Minnesota: share of crashes with an injury, by posted speed limit",
       subtitle = "Injury = possible, minor, serious injury or death. A pattern in the data, not proof that speed limits cause injury",
       x = "Posted speed limit", y = "% of crashes with an injury",
       caption = mn_caption("33 crashes with no posted speed limit recorded are excluded."))
save_fig(fig10, "fm_fig10_mn_speed_limit_injury_share.png")

# ==============================================================================
# fig11 and fig12: how many deaths and crashes happen on a typical DAY?
#   Both charts count every calendar day each source covers, including days with
#   zero crashes (otherwise the histograms would leave out the quiet days). Each state
#   is its own panel because the two sources cover different cities and years.
#   (fatality_count is blank for 7 Minnesota crashes with no apparent injury; they
#   are counted as 0 deaths.)
# ==============================================================================
daily <- windows %>%
  rowwise() %>%
  reframe(state = state, crash_date = seq(first_day, last_day, by = "day")) %>%
  left_join(
    crashes %>% group_by(state, crash_date) %>%
      summarise(crashes = n(), deaths = sum(fatality_count, na.rm = TRUE), .groups = "drop"),
    by = c("state", "crash_date")
  ) %>%
  mutate(across(c(crashes, deaths), ~ replace_na(.x, 0)))

# fig11: traffic deaths per day
death_days <- daily %>% count(state, deaths) %>% mutate(deaths = factor(deaths))
days_total <- nrow(daily)
days_with_death <- sum(daily$deaths > 0)

fig11 <- ggplot(death_days, aes(deaths, n, fill = state)) +
  geom_col(width = 0.6, show.legend = FALSE) +
  geom_text(aes(label = comma(n)), vjust = -0.4, size = 3.8, color = "grey25") +
  facet_wrap(~state, scales = "free", labeller = as_labeller(state_labs)) +
  scale_fill_manual(values = state_cols) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.12)), labels = comma) +
  labs(title = "Traffic deaths per day",
       subtitle = sprintf("On %s of %s days (%s) no one died in a crash; %d days had a death",
                          comma(days_total - days_with_death), comma(days_total),
                          percent(1 - days_with_death / days_total, accuracy = 0.1), days_with_death),
       x = "Deaths in crashes that day", y = "Number of days",
       caption = data_caption(sprintf("%d deaths in all (North Dakota %d, Minnesota %d). With so few deaths the chart is mostly zeros, so it cannot show a daily pattern.",
                                      sum(daily$deaths), sum(daily$deaths[daily$state == "North Dakota"]),
                                      sum(daily$deaths[daily$state == "Minnesota"])))) +
  theme(strip.text = element_text(face = "bold", size = 11))
save_fig(fig11, "fm_fig11_deaths_per_day_histogram.png", width = 10)

# fig12: crashes per day (histogram; the right-hand tail is the busiest days)
daily_stats <- daily %>%
  group_by(state) %>%
  summarise(mean = mean(crashes), median = median(crashes), max = max(crashes), .groups = "drop")

fig12 <- ggplot(daily, aes(crashes, fill = state)) +
  geom_histogram(binwidth = 1, center = 0, color = "white", show.legend = FALSE) +
  geom_vline(data = daily_stats, aes(xintercept = mean), linetype = "dashed", color = "#C0392B") +
  geom_text(data = daily_stats, aes(x = mean, y = Inf, label = sprintf("mean %.1f", mean)),
            inherit.aes = FALSE, hjust = -0.15, vjust = 1.6, size = 3.6, color = "#C0392B") +
  facet_wrap(~state, scales = "free", labeller = as_labeller(state_labs)) +
  scale_fill_manual(values = state_cols) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.08)), labels = comma) +
  labs(title = "Crashes per day",
       subtitle = "Most days have a few crashes, but a handful of days are much busier (right-skewed)",
       x = "Crashes that day", y = "Number of days",
       caption = data_caption(sprintf("Busiest day: %d crashes in North Dakota, %d in Minnesota. Every calendar day in each source's range is counted, including days with none.\nThe two sources cover different cities, so compare the shapes, not the levels.",
                                      daily_stats$max[daily_stats$state == "North Dakota"],
                                      daily_stats$max[daily_stats$state == "Minnesota"]))) +
  theme(strip.text = element_text(face = "bold", size = 11))
save_fig(fig12, "fm_fig12_crashes_per_day_histogram.png", width = 10)

message("\nAll figures saved to ", fig_dir)
