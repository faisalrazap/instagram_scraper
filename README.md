## Profile Scraper

This module scrapes public Instagram profile metadata using HTTP requests and embedded JSON parsing.

### Run from CLI

```bash
ruby scraper/bin/run_scraper.rb USERNAME
```

This will generate:

```bash
USERNAME_profile.json

```

### Features

- Fetches profile metadata:
  - `username`, `full_name`, `biography`
  - `follower_count`, `following_count`, `posts_count`
  - `profile_picture_url`, `is_verified`, `category`, `external_url`
- Handles errors and logs meaningful messages
- Rotates user-agents to prevent blocking
- Modular class ready for scaling with workers

### Usage

```ruby
require_relative 'lib/profile_scraper'
require 'json'

username = "lilbieber"
scraper = ProfileScraper.new(username)
profile_data = scraper.scrape_profile

puts JSON.pretty_generate(profile_data)
```

### Resilience Strategy

The profile scraper uses a two-step strategy:

1. Attempts to parse embedded `__NEXT_DATA__` from the public profile HTML
2. Falls back to Instagram’s public `web_profile_info` endpoint if HTML data is unavailable

This ensures reliable scraping without authentication, OAuth, or browser automation.
