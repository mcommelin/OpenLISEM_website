#!/usr/bin/env ruby

require "cgi"
require "csv"
require "fileutils"
require "json"

ROOT = File.expand_path("..", __dir__)
INPUT_PATH = ENV.fetch("OPENLISEM_PUBLICATIONS_CSV", File.join(ROOT, "_data/publications.csv"))
BASEMAP_PATH = File.join(ROOT, "scripts/data/ne_110m_admin_0_countries.geojson")
OUTPUT_PATH = ENV.fetch(
  "OPENLISEM_PUBLICATIONS_MAP_OUTPUT",
  File.join(ROOT, "assets/img/publications-map.svg")
)
BASEMAP_URL = "https://github.com/nvkelso/natural-earth-vector"

WIDTH = 1200.0
MAP_TOP = 70.0
MAP_HEIGHT = 600.0
MARGIN = 30.0

A1 = 1.340264
A2 = -0.081106
A3 = 0.000893
A4 = 0.003796
M = Math.sqrt(3) / 2

# Spherical Equal Earth, equivalent to PROJ +proj=eqearth +R=6370997.
def equal_earth(longitude, latitude)
  lambda_radians = longitude * Math::PI / 180.0
  phi = latitude * Math::PI / 180.0
  l = Math.asin(M * Math.sin(phi))
  l2 = l * l
  l6 = l2 * l2 * l2
  denominator = A1 + 3 * A2 * l2 + l6 * (7 * A3 + 9 * A4 * l2)
  [
    lambda_radians * Math.cos(l) / (M * denominator),
    l * (A1 + A2 * l2 + l6 * (A3 + A4 * l2))
  ]
end

def coordinate_pair(row, prefix)
  latitude_text = row["#{prefix}_latitude"].to_s.strip
  longitude_text = row["#{prefix}_longitude"].to_s.strip
  return nil if latitude_text.empty? && longitude_text.empty?

  if latitude_text.empty? || longitude_text.empty?
    abort "Incomplete #{prefix} coordinate pair for #{row["publication_id"]}"
  end

  begin
    latitude = Float(latitude_text)
    longitude = Float(longitude_text)
  rescue ArgumentError
    abort "Invalid #{prefix} coordinates for #{row["publication_id"]}"
  end

  unless latitude.finite? && longitude.finite? && latitude.between?(-90, 90) && longitude.between?(-180, 180)
    abort "Out-of-range #{prefix} coordinates for #{row["publication_id"]}"
  end

  [longitude, latitude]
end

def number(value)
  format("%.2f", value)
end

def path_from_points(points)
  return "" if points.empty?

  "M#{points.map { |x, y| "#{number(x)} #{number(y)}" }.join("L")}Z"
end

def line_from_points(points)
  return "" if points.empty?

  "M#{points.map { |x, y| "#{number(x)} #{number(y)}" }.join("L")}"
end

table = CSV.read(INPUT_PATH, headers: true)
required_headers = %w[
  publication_id rough_latitude rough_longitude detailed_latitude detailed_longitude
]
missing_headers = required_headers - table.headers
abort "Missing required CSV headers: #{missing.join(", ")}" unless missing_headers.empty?

points = table.map do |row|
  detailed = coordinate_pair(row, "detailed")
  rough = coordinate_pair(row, "rough")
  pair = detailed || rough
  next nil unless pair

  precision = detailed ? "detailed" : "rough"
  {
    key: [precision, pair[0], pair[1]],
    precision: precision,
    raw: equal_earth(pair[0], pair[1]),
    publication_id: row["publication_id"]
  }
end.compact

basemap = JSON.parse(File.read(BASEMAP_PATH))
polygons = basemap.fetch("features").flat_map do |feature|
  geometry = feature.fetch("geometry")
  case geometry.fetch("type")
  when "Polygon"
    [geometry.fetch("coordinates")]
  when "MultiPolygon"
    geometry.fetch("coordinates")
  else
    abort "Unsupported basemap geometry: #{geometry.fetch("type")}"
  end
end

projected_polygons = polygons.map do |polygon|
  polygon.map do |ring|
    ring.map { |longitude, latitude| equal_earth(longitude, latitude) }
  end
end

all_basemap_points = projected_polygons.flatten(2)
min_x, max_x = all_basemap_points.map(&:first).minmax
min_y, max_y = all_basemap_points.map(&:last).minmax
scale = [
  (WIDTH - 2 * MARGIN) / (max_x - min_x),
  (MAP_HEIGHT - 2 * MARGIN) / (max_y - min_y)
].min
used_width = (max_x - min_x) * scale
used_height = (max_y - min_y) * scale
offset_x = (WIDTH - used_width) / 2
offset_y = MAP_TOP + (MAP_HEIGHT - used_height) / 2

project = lambda do |point|
  x, y = point
  [offset_x + (x - min_x) * scale, offset_y + (max_y - y) * scale]
end

country_paths = projected_polygons.map do |polygon|
  path = polygon.map do |ring|
    path_from_points(ring.map { |point| project.call(point) })
  end.join(" ")
  "    <path d=\"#{path}\"/>"
end.join("\n")

graticule_lines = []
(-180..180).step(30) do |longitude|
  raw = (-90..90).step(2).map { |latitude| equal_earth(longitude, latitude) }
  graticule_lines << line_from_points(raw.map { |point| project.call(point) })
end
(-60..60).step(30) do |latitude|
  raw = (-180..180).step(2).map { |longitude| equal_earth(longitude, latitude) }
  graticule_lines << line_from_points(raw.map { |point| project.call(point) })
end
graticule_paths = graticule_lines.map { |path| "    <path d=\"#{path}\"/>" }.join("\n")

boundary_lines = []
[-180, 180].each do |longitude|
  raw = (-90..90).step(2).map { |latitude| equal_earth(longitude, latitude) }
  boundary_lines << line_from_points(raw.map { |point| project.call(point) })
end
[-90, 90].each do |latitude|
  raw = (-180..180).step(2).map { |longitude| equal_earth(longitude, latitude) }
  boundary_lines << line_from_points(raw.map { |point| project.call(point) })
end
boundary_paths = boundary_lines.map { |path| "    <path d=\"#{path}\"/>" }.join("\n")

groups = points.group_by { |point| point[:key] }.map do |(precision, longitude, latitude), members|
  {
    precision: precision,
    longitude: longitude,
    latitude: latitude,
    count: members.length,
    screen: project.call(members.first[:raw])
  }
end

def cluster_groups(groups, precision, threshold)
  clusters = []
  groups.select { |group| group[:precision] == precision }
        .sort_by { |group| -group[:count] }
        .each do |group|
          cluster = clusters.find do |candidate|
            dx = candidate[:seed][0] - group[:screen][0]
            dy = candidate[:seed][1] - group[:screen][1]
            dx * dx + dy * dy <= threshold * threshold
          end

          if cluster
            total = cluster[:count] + group[:count]
            cluster[:screen] = [
              (cluster[:screen][0] * cluster[:count] + group[:screen][0] * group[:count]) / total,
              (cluster[:screen][1] * cluster[:count] + group[:screen][1] * group[:count]) / total
            ]
            cluster[:count] = total
          else
            clusters << group.merge(screen: group[:screen].dup, seed: group[:screen].dup)
          end
        end
  clusters
end

rough_clusters = cluster_groups(groups, "rough", 45.0)
detailed_clusters = cluster_groups(groups, "detailed", 25.0)
clustered_groups = rough_clusters + detailed_clusters

marker_groups = [["rough", rough_clusters], ["detailed", detailed_clusters]].map do |precision, clusters|
  markers = clusters.sort_by { |group| -group[:count] }.map do |group|
    x, y = group[:screen]
    radius = 4.5 + Math.sqrt(group[:count]) * 1.4
    color = precision == "rough" ? "#ff851b" : "#02A9F4"
    label = if group[:count] > 1
              "    <text x=\"#{number(x)}\" y=\"#{number(y + 3.5)}\" text-anchor=\"middle\" class=\"marker-count\">#{group[:count]}</text>"
            else
              ""
            end
    "  <g>\n    <circle cx=\"#{number(x)}\" cy=\"#{number(y)}\" r=\"#{number(radius)}\" fill=\"#{color}\"/>\n#{label}\n  </g>"
  end.join("\n")
  "  <g id=\"#{precision}-markers\">\n#{markers}\n  </g>"
end.join("\n")

rough_publications = points.count { |point| point[:precision] == "rough" }
detailed_publications = points.count { |point| point[:precision] == "detailed" }
rough_locations = groups.count { |group| group[:precision] == "rough" }
detailed_locations = groups.count { |group| group[:precision] == "detailed" }
unmapped = table.length - points.length
legend_y = MAP_TOP + MAP_HEIGHT + 30

description = "Equal Earth world map with #{rough_publications} rough and #{detailed_publications} detailed publication locations. Rough points are approximate location-tag representatives, not exact study sites."
svg = <<~SVG
  <svg xmlns="http://www.w3.org/2000/svg" width="1200" height="810" viewBox="0 0 1200 810" role="img" aria-labelledby="map-title map-description">
    <title id="map-title">OpenLISEM study locations</title>
    <desc id="map-description">#{CGI.escapeHTML(description)}</desc>
    <!-- Basemap: Natural Earth, public domain, #{BASEMAP_URL} -->
    <rect width="1200" height="810" fill="#ffffff"/>
    <text x="30" y="38" font-family="Arial, sans-serif" font-size="28" font-weight="bold" fill="#17384a">OpenLISEM study locations</text>
    <text x="30" y="60" font-family="Arial, sans-serif" font-size="14" fill="#5b6770">Equal Earth projection · approximate location-tag coordinates</text>
    <rect x="0" y="70" width="1200" height="600" fill="#f7fbfd"/>
    <g fill="none" stroke="#dce6ec" stroke-width="0.55">
  #{graticule_paths}
    </g>
    <g fill="#e7ecef" stroke="#a9b7c0" stroke-width="0.55" fill-rule="evenodd">
  #{country_paths}
    </g>
    <g fill="none" stroke="#9fb3bf" stroke-width="0.8">
  #{boundary_paths}
    </g>
    <g stroke="#ffffff" stroke-width="1.2">
  #{marker_groups}
    </g>
    <g font-family="Arial, sans-serif" fill="#17384a">
      <line x1="30" y1="#{number(legend_y - 15)}" x2="1170" y2="#{number(legend_y - 15)}" stroke="#d4dde2"/>
      <circle cx="42" cy="#{number(legend_y + 5)}" r="7" fill="#ff851b" stroke="#ffffff"/>
      <text x="60" y="#{number(legend_y + 10)}" font-size="14">Rough location-tag coordinates: #{rough_publications} publications at #{rough_locations} approximate locations (#{rough_clusters.length} clusters)</text>
      <circle cx="42" cy="#{number(legend_y + 35)}" r="7" fill="#02A9F4" stroke="#ffffff"/>
      <text x="60" y="#{number(legend_y + 40)}" font-size="14">Detailed article coordinates: #{detailed_publications} publications at #{detailed_locations} locations (#{detailed_clusters.length} clusters)</text>
      <text x="30" y="#{number(legend_y + 70)}" font-size="12" fill="#5b6770">Numbers show publications at the same or nearby approximate points. Rough markers are not exact study sites; #{unmapped} rows have no mappable coordinates.</text>
      <text x="30" y="#{number(legend_y + 92)}" font-size="12" fill="#5b6770">Basemap: Natural Earth (public domain). Projection: spherical Equal Earth.</text>
    </g>
    <style>
      .marker-count { font-family: Arial, sans-serif; font-size: 10px; font-weight: bold; fill: #ffffff; stroke: none; }
    </style>
  </svg>
SVG

FileUtils.mkdir_p(File.dirname(OUTPUT_PATH))
File.write(OUTPUT_PATH, svg)
puts "Wrote #{OUTPUT_PATH}"
puts "Mapped publications: #{points.length} (rough: #{rough_publications}, detailed: #{detailed_publications})"
puts "Approximate locations: #{groups.length} (rough: #{rough_locations}, detailed: #{detailed_locations})"
puts "Marker clusters: #{clustered_groups.length} (rough: #{rough_clusters.length}, detailed: #{detailed_clusters.length})"
puts "Rows without mappable coordinates: #{unmapped}"
