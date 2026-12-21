#!/usr/bin/env ruby

require "date"
require "fileutils"
require "net/http"
require "uri"
require "yaml"

SOURCE_URL = ENV.fetch(
  "OPENLISEM_README_URL",
  "https://raw.githubusercontent.com/vjetten/openlisem/main_C/README.txt"
)

def fetch_text(uri, redirects_left = 3)
  http = Net::HTTP.new(uri.host, uri.port)
  http.use_ssl = uri.scheme == "https"
  http.open_timeout = 10
  http.read_timeout = 20
  response = http.get(uri.request_uri)

  case response
  when Net::HTTPSuccess
    response.body
  when Net::HTTPRedirection
    abort "Too many redirects while fetching README.txt" if redirects_left.zero?
    location = response["location"]
    abort "README redirect did not include a location" unless location
    fetch_text(URI.join(uri.to_s, location), redirects_left - 1)
  else
    abort "README request failed: #{response.code} #{response.message}"
  end
end

input = ARGV[0]
content = if input.nil?
            fetch_text(URI(SOURCE_URL))
          elsif input == "-"
            STDIN.read
          else
            File.read(input)
          end

lines = content.lines.map(&:chomp)
start_index = lines.index { |line| line.match?(/^\d{6} - v\d/) }
abort "Could not find a dated version heading in README.txt" unless start_index

heading = lines[start_index].match(/^(\d{6}) - v([^\s]+)(?:\s+-\s+(.*))?$/)
abort "Could not parse the latest version heading" unless heading

notes = []
notes << heading[3].strip if heading[3] && !heading[3].strip.empty?
next_release = /^(?:\d{6} - )?v\d/

lines.drop(start_index + 1).each do |line|
  break if line.match?(next_release)
  break if line.start_with?("====")

  if line.match?(/^\s*-\s+/)
    note = line.sub(/^\s*-\s+/, "").strip
    notes << note unless note.empty?
  elsif !line.strip.empty?
    break
  end
end

abort "The latest release block did not contain any notes" if notes.empty?

begin
  release_date = Date.strptime(heading[1], "%y%m%d").iso8601
rescue Date::Error
  release_date = heading[1]
end

data = {
  "version" => heading[2],
  "date" => release_date,
  "notes" => notes,
  "source_url" => SOURCE_URL
}

output_path = ARGV[1] || ENV.fetch(
  "OPENLISEM_RELEASE_NOTES_OUTPUT",
  File.expand_path("../_data/release_notes.yml", __dir__)
)
FileUtils.mkdir_p(File.dirname(output_path))
File.write(output_path, YAML.dump(data))
puts "Wrote #{notes.length} notes for version #{data['version']} to #{output_path}"
