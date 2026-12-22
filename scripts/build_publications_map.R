#!/usr/bin/env Rscript

# Create the static publications map from _data/publications.csv.
# Run with: Rscript scripts/build_publications_map.R
#
# The physical basemap is Natural Earth II with Shaded Relief and Water
# (1:50m, public domain). Download it manually from:
# https://www.naturalearthdata.com/downloads/50m-raster-data/50m-natural-earth-2/
# Direct file: https://naciscdn.org/naturalearth/50m/raster/NE2_50M_SR_W.zip
# The raster is read locally; this script never downloads data.

# set repo path
repo_path <- "~/Werk/OpenLISEM/OpenLISEM_website/"
setwd(repo_path)

# Initialization --------------------------------------------------------
library(sf)
library(ggplot2)
library(terra)

# User settings -----------------------------------------------------------------
ROW_MODE <- "all" # choose between "all" and "finished"
BASEMAP <- "physical" # choose between "physical" or "countries"
RASTER_PATH <- "~/Werk/OpenLISEM/world_map_data/NE2_50M_SR_W/NE2_50M_SR_W.tif" # give the full path to the stored raster data of the world map

CLUSTER_RADIUS_M <- 300000 # [meters] studies within this range will be clusterd on the map 
OUTPUT_WIDTH_IN <- 12 #figure size in inch
OUTPUT_HEIGHT_IN <- 8 #figure size in inch
OUTPUT_DPI <- 300

# Projection ----------------------------------------------------------
EQUAL_EARTH <- "+proj=eqearth +lon_0=0 +x_0=0 +y_0=0 +datum=WGS84 +units=m +no_defs"

# Read, filter, and validate publications --------------------------------------
publications <- read.csv(
  "./_data/publications.csv",
  stringsAsFactors = FALSE,
  check.names = FALSE,
  na.strings = c("", "NA"),
  strip.white = TRUE
)

if (ROW_MODE == "finished") {
  publications <- publications |> 
    filter(review_status == "finished")
}


selected_rows <- nrow(publications)

latitude_text <- trimws(as.character(publications$latitude))
longitude_text <- trimws(as.character(publications$longitude))
latitude <- suppressWarnings(as.numeric(latitude_text))
longitude <- suppressWarnings(as.numeric(longitude_text))
valid_coordinates <- !is.na(latitude) & !is.na(longitude) &
  is.finite(latitude) & is.finite(longitude) &
  latitude >= -90 & latitude <= 90 &
  longitude >= -180 & longitude <= 180

skipped_rows <- sum(!valid_coordinates)
publications <- publications[valid_coordinates, , drop = FALSE]
publications$latitude <- latitude[valid_coordinates]
publications$longitude <- longitude[valid_coordinates]

if (nrow(publications) == 0) {
  stop("No rows with valid coordinates remain after filtering.", call. = FALSE)
}

# Group identical coordinates, then deterministically cluster nearby groups ----
groups <- aggregate(
  list(count = rep.int(1L, nrow(publications))),
  by = list(
    longitude = publications$longitude,
    latitude = publications$latitude
  ),
  FUN = sum
)
groups <- groups[order(-groups$count, groups$longitude, groups$latitude), ]

group_points <- st_as_sf(
  groups,
  coords = c("longitude", "latitude"),
  crs = 4326,
  remove = FALSE
)
group_points <- st_transform(group_points, EQUAL_EARTH)
group_coordinates <- st_coordinates(group_points)
groups$x <- group_coordinates[, 1]
groups$y <- group_coordinates[, 2]

cluster_groups <- function(groups, radius_m) {
  clusters <- list()

  for (i in seq_len(nrow(groups))) {
    if (length(clusters) == 0) {
      clusters[[1]] <- list(
        seed_x = groups$x[i], seed_y = groups$y[i],
        x = groups$x[i], y = groups$y[i], count = groups$count[i]
      )
      next
    }

    distances <- vapply(clusters, function(cluster) {
      sqrt((cluster$seed_x - groups$x[i])^2 + (cluster$seed_y - groups$y[i])^2)
    }, numeric(1))
    cluster_index <- which(distances <= radius_m)[1]

    if (is.na(cluster_index)) {
      clusters[[length(clusters) + 1]] <- list(
        seed_x = groups$x[i], seed_y = groups$y[i],
        x = groups$x[i], y = groups$y[i], count = groups$count[i]
      )
    } else {
      cluster <- clusters[[cluster_index]]
      total_count <- cluster$count + groups$count[i]
      cluster$x <- (cluster$x * cluster$count + groups$x[i] * groups$count[i]) / total_count
      cluster$y <- (cluster$y * cluster$count + groups$y[i] * groups$count[i]) / total_count
      cluster$count <- total_count
      clusters[[cluster_index]] <- cluster
    }
  }

  result <- do.call(rbind, lapply(clusters, as.data.frame))
  result$marker_size <- 2.5 + 0.9 * sqrt(result$count)
  result$label <- ifelse(result$count > 1, as.character(result$count), "")
  result[order(-result$count, result$x, result$y), ]
}

clusters <- cluster_groups(groups, CLUSTER_RADIUS_M)

# Build projected vector layers ------------------------------------------------
countries <- st_read("./scripts/data/ne_110m_admin_0_countries.geojson", quiet = TRUE)
# Splitting uses planar intersection and duplicates attributes on split features.
countries <- suppressMessages(suppressWarnings(
  st_break_antimeridian(countries, lon_0 = 0)
))
countries <- st_transform(countries, EQUAL_EARTH)

boundary_coordinates <- rbind(
  cbind(seq(-180, 180, by = 2), -90),
  cbind(180, seq(-90, 90, by = 2)),
  cbind(seq(180, -180, by = -2), 90),
  cbind(-180, seq(90, -90, by = -2))
)
world_outline <- st_sf(
  geometry = st_sfc(
    st_polygon(list(boundary_coordinates)),
    crs = 4326
  )
)
world_outline <- st_transform(world_outline, EQUAL_EARTH)
world_bbox <- st_bbox(world_outline)

graticule_lines <- c(
  lapply(seq(-180, 180, by = 30), function(longitude) {
    st_linestring(cbind(longitude, seq(-90, 90, by = 2)))
  }),
  lapply(seq(-60, 60, by = 30), function(latitude) {
    st_linestring(cbind(seq(-180, 180, by = 2), latitude))
  })
)
graticule <- st_sf(geometry = st_sfc(graticule_lines, crs = 4326))
graticule <- st_transform(graticule, EQUAL_EARTH)

# Create the map ---------------------------------------------------------------
map_plot <- ggplot() +
  geom_sf(data = world_outline, fill = "#DCECF2", color = NA)

if (BASEMAP == "physical") {
  physical_raster <- rast(RASTER_PATH)
  if (nlyr(physical_raster) < 3) {
    stop("The physical basemap must have at least three RGB bands.", call. = FALSE)
  }
  if (!same.crs(physical_raster, "EPSG:4326")) {
    physical_raster <- project(physical_raster, "EPSG:4326", method = "bilinear")
  }

  # A roughly 1,400-pixel-wide projected raster is sufficient for this web image.
  physical_raster <- project(
    physical_raster,
    EQUAL_EARTH,
    res = 12000,
    method = "bilinear"
  )
  physical_raster <- mask(physical_raster, vect(world_outline))
  raster_values <- values(physical_raster)[, seq_len(3), drop = FALSE]
  complete_rgb <- complete.cases(raster_values)
  rgb_values <- rep(NA_character_, nrow(raster_values))
  rgb_values[complete_rgb] <- grDevices::rgb(
    raster_values[complete_rgb, 1],
    raster_values[complete_rgb, 2],
    raster_values[complete_rgb, 3],
    maxColorValue = 255
  )
  physical_image <- grDevices::as.raster(matrix(
    rgb_values,
    nrow = nrow(physical_raster),
    ncol = ncol(physical_raster),
    byrow = TRUE
  ))

  map_plot <- map_plot +
    annotation_raster(
      raster = physical_image,
      xmin = terra::xmin(physical_raster),
      xmax = terra::xmax(physical_raster),
      ymin = terra::ymin(physical_raster),
      ymax = terra::ymax(physical_raster),
      interpolate = TRUE
    ) +
    geom_sf(
      data = graticule,
      color = "#FFFFFF",
      alpha = 0.22,
      linewidth = 0.12
    ) +
    geom_sf(
      data = countries,
      fill = NA,
      color = "#35454D",
      alpha = 0.72,
      linewidth = 0.16
    )
  basemap_credit <- "Natural Earth II shaded relief and water (public domain)"
} else {
  map_plot <- map_plot +
    geom_sf(
      data = graticule,
      color = "#C4D5DC",
      linewidth = 0.18
    ) +
    geom_sf(
      data = countries,
      fill = "#E7ECE9",
      color = "#81949B",
      linewidth = 0.18
    )
  basemap_credit <- "Natural Earth country boundaries (public domain)"
}

map_plot <- map_plot +
  geom_sf(data = world_outline, fill = NA, color = "#607D86", linewidth = 0.45) +
  geom_point(
    data = clusters,
    aes(x = x, y = y, size = marker_size),
    shape = 21,
    fill = "#F28E2B",
    color = "#FFFFFF",
    stroke = 0.75
  ) +
  scale_size_identity() +
  geom_text(
    data = clusters,
    aes(x = x, y = y, label = label),
    color = "#FFFFFF",
    fontface = "bold",
    size = 2.7
  ) +
  coord_sf(
    crs = EQUAL_EARTH,
    default_crs = EQUAL_EARTH,
    datum = NA,
    xlim = c(world_bbox$xmin, world_bbox$xmax),
    ylim = c(world_bbox$ymin, world_bbox$ymax),
    expand = FALSE
  ) +
  labs(
    title = "OpenLISEM publications worldwide",
    subtitle = sprintf(
      "Showing %d publications, numbers show publications in the same country/region",
      nrow(publications)
    ),
    caption = paste0(
     "\nBasemap: ",
      basemap_credit,
      " · naturalearthdata.com"
    )
  ) +
  theme_minimal(base_size = 11) +
  theme(
    plot.title = element_text(size = 20, face = "bold", color = "#17384A"),
    plot.subtitle = element_text(
      size = 11,
      color = "#5B6770",
      margin = margin(b = 12)
    ),
    plot.caption = element_text(
      size = 8,
      color = "#5B6770",
      hjust = 0,
      lineheight = 1.35,
      margin = margin(t = 12)
    ),
    panel.background = element_rect(fill = "#FFFFFF", color = NA),
    panel.grid = element_blank(),
    axis.title = element_blank(),
    axis.text = element_blank(),
    axis.ticks = element_blank(),
    legend.position = "none",
    plot.margin = margin(20, 20, 16, 20)
  )

ggsave(
  filename = "./assets/img/publications-map.png",
  plot = map_plot,
  device = grDevices::png,
  width = OUTPUT_WIDTH_IN,
  height = OUTPUT_HEIGHT_IN,
  units = "in",
  dpi = OUTPUT_DPI,
  bg = "#FFFFFF",
  limitsize = FALSE
)

