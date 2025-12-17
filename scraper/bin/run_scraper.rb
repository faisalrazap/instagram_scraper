require_relative '../lib/profile_scraper'
require 'json'

username = ARGV[0] || "lilbieber" # Allow username as CLI argument
scraper = ProfileScraper.new(username)

profile_data = scraper.scrape_profile

if profile_data
  output_file = "#{username}_profile.json"
  File.open(output_file, 'w') { |f| f.write(JSON.pretty_generate(profile_data)) }
  puts "Profile data saved to #{output_file}"
else
  puts "Failed to scrape profile #{username}"
end
