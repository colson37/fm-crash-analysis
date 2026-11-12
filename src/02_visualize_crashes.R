# ==============================================================================
# 02_visualize_crashes.R
# ==============================================================================
# DESCRIPTION
#   Makes the exploratory charts for the Moorhead / Dilworth / Glyndon crash
#   data, organized around the questions from our literature review:
#     WHEN do crashes happen?   fig01 month by month, fig02 season (per day),
#                               fig03 day of week x hour of day
#     WHAT conditions?          fig04 snow/ice road surfaces by month
#     HOW SEVERE and WHERE?     fig05 severity by road type, fig06 busiest roads,
#                               fig07 posted speed limit, fig08 hotspot map
#
#   These are descriptive charts. They show patterns in the data and do not show
#   that one factor CAUSED another. Counts are not adjusted for traffic volume
#   (the file has no traffic counts), so busier roads will naturally have more
#   crashes.
#
# INPUT
#   data/processed/crashes_clean.rds     (created by src/01_clean_crashes.R)
#
# OUTPUT  (PNG files in outputs/figures/)
#   fig01_crashes_by_month.png
#   fig02_crashes_per_day_by_season.png
#   fig03_day_hour_heatmap.png
#   fig04_snow_ice_surface_by_month.png
#   fig05_severity_by_road_type.png
#   fig06_busiest_roads.png
#   fig07_speed_limit_injury_share.png
#   fig08_crash_hotspot_map.png
#
# HOW TO RUN
#   Run src/01_clean_crashes.R first. Then, with fm-crash-analysis.Rproj open:
#       source("src/02_visualize_crashes.R")
#   Needs: tidyverse, here, scales, viridis
#          install.packages(c("tidyverse", "here", "scales", "viridis"))
# ==============================================================================

library(tidyverse)
library(here)
library(scales)
library(viridis)

crashes <- readRDS(here("data", "processed", "crashes_clean.rds"))

fig_dir <- here("outputs", "figures")
dir.create(fig_dir, showWarnings = FALSE, recursive = TRUE)

first_day <- min(crashes$crash_date)
last_day  <- max(crashes$crash_date)
n_total   <- nrow(crashes)

# ---- Shared look -------------------------------------------------------------
navy <- "#1F3A5F"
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
      axis.title       = element_text(color = "grey30")
    )
)

data_caption <- function(extra = NULL) {
  base <- paste0("Data: Moorhead, Dilworth and Glyndon crash file (Clay County, MN), ",
                 format(first_day, "%b %d, %Y"), " to ", format(last_day, "%b %d, %Y"),
                 "; n = ", n_total, " crashes.")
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
      ksi                                  ~ "Serious injury or death",
      crash_severity == "No Apparent Injury" ~ "No apparent injury",
      .default                             = "Possible / minor injury"
    ),
    severity_group = factor(severity_group, levels = names(sev_cols))
  )

# ==============================================================================
# fig01: crashes per month
# ==============================================================================
monthly <- crashes %>%
  count(year, month_name)

fig01 <- ggplot(monthly, aes(month_name, n)) +
  geom_col(fill = navy, width = 0.75) +
  geom_text(aes(label = n), vjust = -0.5, size = 3.2, color = "grey25") +
  facet_grid(. ~ year, scales = "free_x", space = "free_x") +
  scale_y_continuous(expand = expansion(mult = c(0, 0.12))) +
  labs(title = "Crashes by month",
       subtitle = "December 2025 and January 2026 were the busiest months",
       x = NULL, y = "Crashes",
       caption = data_caption("October 2026 includes crashes through Oct 28 only.")) +
  theme(strip.text = element_text(face = "bold", size = 12))
save_fig(fig01, "fig01_crashes_by_month.png")

# ==============================================================================
# fig02: crashes PER DAY by season
#   The data cover 22 months, so some seasons appear more often than others.
#   Dividing by the number of days observed in each season makes them comparable.
#   (Season definition matches 01_clean_crashes.R: Dec-Feb winter, Mar-May spring,
#   Jun-Aug summer, Sep-Nov fall.)
# ==============================================================================
season_of_month <- function(m) {
  case_when(m %in% c(12, 1, 2) ~ "Winter", m %in% 3:5 ~ "Spring",
            m %in% 6:8 ~ "Summer", .default = "Fall")
}

days_by_season <- tibble(date = seq(first_day, last_day, by = "day")) %>%
  mutate(season = season_of_month(month(date))) %>%
  count(season, name = "days_observed")

season_rate <- crashes %>%
  count(season = as.character(season), name = "crashes") %>%
  left_join(days_by_season, by = "season") %>%
  mutate(per_day = crashes / days_observed,
         season = factor(season, levels = c("Winter", "Spring", "Summer", "Fall")))

fig02 <- ggplot(season_rate, aes(season, per_day)) +
  geom_col(fill = navy, width = 0.65) +
  geom_text(aes(label = sprintf("%.2f / day\n(%d crashes in %d days)",
                                per_day, crashes, days_observed)),
            vjust = -0.3, size = 3.4, color = "grey25", lineheight = 0.95) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.2))) +
  labs(title = "Crash rate by season",
       subtitle = "Average crashes per day (the data cover some seasons more often than others)",
       x = NULL, y = "Crashes per day",
       caption = data_caption("Seasons: winter = Dec-Feb, spring = Mar-May, summer = Jun-Aug, fall = Sep-Nov."))
save_fig(fig02, "fig02_crashes_per_day_by_season.png")

# ==============================================================================
# fig03: day of week x hour of day
# ==============================================================================
dow_hour <- crashes %>%
  count(day_of_week, hour) %>%
  complete(day_of_week, hour = 0:23, fill = list(n = 0))

fig03 <- ggplot(dow_hour, aes(hour, fct_rev(day_of_week), fill = n)) +
  geom_tile(color = "white", linewidth = 0.5) +
  scale_fill_viridis_c(option = "mako", direction = -1, name = "Crashes") +
  scale_x_continuous(breaks = seq(0, 23, 3),
                     labels = c("12 am", "3 am", "6 am", "9 am", "12 pm",
                                "3 pm", "6 pm", "9 pm"),
                     expand = c(0, 0)) +
  labs(title = "When crashes happen: day of week and hour",
       subtitle = "Weekday mornings (about 7-8 am) and late afternoons (about 3-5 pm) stand out; weekends are lighter",
       x = "Hour of day (local time)", y = NULL,
       caption = data_caption()) +
  theme(panel.grid = element_blank())
save_fig(fig03, "fig03_day_hour_heatmap.png", height = 4.8)

# ==============================================================================
# fig04: share of crashes on snow / ice / slush surfaces, by calendar month
#   Uses a PERCENT (not a count) because Jan-Oct appear in both years of the
#   data and Nov-Dec in only one.
# ==============================================================================
surface_month <- crashes %>%
  filter(!is.na(surface_group)) %>%
  group_by(month_name) %>%
  summarise(n = n(), snow_ice = sum(surface_group == "Snow / ice / slush"),
            share = snow_ice / n, .groups = "drop")

fig04 <- ggplot(surface_month, aes(month_name, share)) +
  geom_col(fill = navy, width = 0.7) +
  geom_text(aes(label = paste0(snow_ice, " of ", n)), vjust = -0.5, size = 3.1,
            color = "grey25") +
  scale_y_continuous(labels = percent, expand = expansion(mult = c(0, 0.12))) +
  labs(title = "Share of crashes on snow, ice or slush",
       subtitle = "Labels show crashes on snow/ice/slush out of all crashes that month (both years combined)",
       x = NULL, y = "% of crashes",
       caption = data_caption("3 crashes with an unknown road surface are excluded."))
save_fig(fig04, "fig04_snow_ice_surface_by_month.png")

# ==============================================================================
# fig05: severity by road type (100% stacked)
# ==============================================================================
road_sev <- crashes %>%
  filter(roadway_class != "Not on roadway") %>%
  mutate(roadway_class = fct_infreq(as.character(roadway_class)) %>% fct_rev())

road_n <- road_sev %>% count(roadway_class)

fig05 <- ggplot(road_sev, aes(roadway_class, fill = fct_rev(severity_group))) +
  geom_bar(position = "fill", width = 0.7) +
  geom_text(data = road_n, aes(roadway_class, 1.01, label = paste0("n = ", n)),
            inherit.aes = FALSE, hjust = 0, size = 3.2, color = "grey25") +
  coord_flip(clip = "off") +
  scale_y_continuous(labels = percent, expand = expansion(mult = c(0, 0.01))) +
  scale_fill_manual(values = sev_cols, breaks = names(sev_cols), name = NULL) +
  labs(title = "Crash severity by road type",
       subtitle = "Share of each road type's crashes by worst injury; most crashes involve no apparent injury",
       x = NULL, y = "% of crashes",
       caption = data_caption("Road types with few crashes (state highway, township/private) are shown but are not reliable on their own.")) +
  theme(legend.position = "top", panel.grid.major.x = element_line(color = "grey90"),
        panel.grid.major.y = element_blank(), plot.margin = margin(5.5, 40, 5.5, 5.5))
save_fig(fig05, "fig05_severity_by_road_type.png", height = 5)

# ==============================================================================
# fig06: busiest roads (roads with 10 or more crashes)
# ==============================================================================
tidy_road <- function(x) {
  out <- case_when(
    str_detect(x, "^ISTH \\d+$") ~ str_replace(x, "^ISTH (\\d+)$", "I-\\1"),
    str_detect(x, "^USTH \\d+$") ~ str_replace(x, "^USTH (\\d+)$", "U.S. \\1"),
    str_detect(x, "^MNTH \\d+$") ~ str_replace(x, "^MNTH (\\d+)$", "MN \\1"),
    str_detect(x, "^RAMP\\d+$")  ~ str_replace(x, "^RAMP(\\d+)$", "Ramp \\1"),
    .default = str_to_title(x)             # street names: "8TH ST S" -> "8Th St S"
  )
  gsub("(\\d)(St|Nd|Rd|Th)\\b", "\\1\\L\\2", out, perl = TRUE)  # "8Th" -> "8th"
}

top_roads <- crashes %>%
  filter(!is.na(road_name)) %>%
  count(road_name, severity_group) %>%
  group_by(road_name) %>% mutate(total = sum(n)) %>% ungroup() %>%
  filter(total >= 10) %>%          # roads with 10 or more crashes
  mutate(road = tidy_road(road_name))

fig06 <- ggplot(top_roads, aes(fct_reorder(road, total), n, fill = fct_rev(severity_group))) +
  geom_col(width = 0.7) +
  geom_text(data = distinct(top_roads, road, total),
            aes(fct_reorder(road, total), total, label = total),
            inherit.aes = FALSE, hjust = -0.25, size = 3.4, color = "grey25") +
  coord_flip() +
  scale_y_continuous(expand = expansion(mult = c(0, 0.1))) +
  scale_fill_manual(values = sev_cols, breaks = names(sev_cols), name = NULL) +
  labs(title = "Roads with the most crashes",
       subtitle = paste0(n_distinct(top_roads$road), " roads had 10 or more crashes; bars colored by worst injury"),
       x = NULL, y = "Crashes",
       caption = data_caption("Counts are not adjusted for traffic volume; I-94 and U.S. 10 carry far more traffic than city streets.")) +
  theme(legend.position = "top", panel.grid.major.x = element_line(color = "grey90"),
        panel.grid.major.y = element_blank())
save_fig(fig06, "fig06_busiest_roads.png", height = 5.5)

# ==============================================================================
# fig07: share of injury crashes by posted speed limit
#   Speed-limit groups are tied to road type (high limits are mostly interstate
#   and highway), so this does not show that speed alone causes injury.
# ==============================================================================
speed_inj <- crashes %>%
  filter(!is.na(speed_limit_group)) %>%
  group_by(speed_limit_group) %>%
  summarise(n = n(), injury = sum(injury_crash), share = injury / n, .groups = "drop")

fig07 <- ggplot(speed_inj, aes(speed_limit_group, share)) +
  geom_col(fill = navy, width = 0.65) +
  geom_text(aes(label = paste0(percent(share, accuracy = 1), "\n(", injury, " of ", n, ")")),
            vjust = -0.3, size = 3.4, color = "grey25", lineheight = 0.95) +
  scale_y_continuous(labels = percent, expand = expansion(mult = c(0, 0.2))) +
  labs(title = "Share of crashes with an injury, by posted speed limit",
       subtitle = "Injury = possible, minor, serious injury or death. A pattern in the data, not proof that speed limits cause injury",
       x = "Posted speed limit", y = "% of crashes with an injury",
       caption = data_caption("33 crashes with no posted speed limit recorded are excluded.")) +
  theme(plot.subtitle = element_text(color = "grey30", margin = margin(b = 10)))
save_fig(fig07, "fig07_speed_limit_injury_share.png")

# ==============================================================================
# fig08: hotspot map (kernel density) with serious injury / fatal crashes marked
#   2-D kernel density of crash locations. Darker areas = more crashes nearby.
#   There is no base map (to keep the project simple and offline); the highway
#   and city patterns are visible from the crash points themselves.
# ==============================================================================
# City labels are placed by hand near each city's crash cluster (Moorhead's crashes
# span both western clusters; Glyndon's extend east along I-94)
city_labels <- tribble(
  ~city,      ~longitude, ~latitude,
  "Moorhead", -96.752,    46.862,
  "Dilworth", -96.695,    46.896,
  "Glyndon",  -96.610,    46.858
)

fig08 <- ggplot(crashes, aes(longitude, latitude)) +
  # Density is scaled 0-1 (1 = the densest spot); areas below 5% are left unshaded
  stat_density_2d_filled(contour_var = "ndensity",
                         breaks = c(0.05, 0.1, 0.2, 0.35, 0.5, 0.7, 1),
                         alpha = 0.85, show.legend = FALSE) +
  geom_point(size = 0.4, color = "grey25", alpha = 0.5) +
  geom_point(data = filter(crashes, ksi), shape = 21, size = 3, stroke = 1,
             fill = "#C0392B", color = "white") +
  geom_label(data = city_labels, aes(label = city), size = 3.8, fontface = "bold",
             alpha = 0.9) +
  scale_fill_viridis_d(option = "magma", direction = -1) +
  coord_quickmap() +
  labs(title = "Where crashes cluster",
       subtitle = "Darker shading = more crashes nearby. Red dots = serious injury or fatal crashes (n = 21)",
       x = "Longitude", y = "Latitude",
       caption = data_caption("Kernel density with default smoothing; results change with the smoothing choice. No base map.")) +
  theme(panel.grid.major.x = element_line(color = "grey92"))
save_fig(fig08, "fig08_crash_hotspot_map.png", width = 10, height = 6)

message("\nAll figures saved to ", fig_dir)
