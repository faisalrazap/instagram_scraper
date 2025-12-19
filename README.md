# Instagram Profile & Post Scraper (Ruby)

This project provides a **fully automated, anonymous Instagram scraper** written in Ruby.
It extracts **public profile metadata** and **recent posts (when available)** without requiring:

- OAuth
- Login sessions
- Cookies
- Browser automation

The system is designed to be **resilient, deterministic, and production-safe**, even when Instagram restricts access.

---

## Features

### Profile Scraping
- Fetches public profile metadata:
  - `username`
  - `full_name`
  - `biography`
  - `follower_count`
  - `following_count`
  - `posts_count`
  - `profile_picture_url`
  - `is_verified`
  - `category`
  - `external_url`
- Rotates user agents to reduce request fingerprinting
- Handles retries with exponential backoff
- Gracefully degrades when data is unavailable

### Post Scraping

Instagram no longer renders posts or verified badges in the raw HTML, they are loaded dynamically via JavaScript. Therefore, any pure HTML parser in Ruby (Nokogiri, Oga, Loofah, etc.) will see empty results.

- Attempts public GraphQL pagination when a numeric `user_id` is available
- Limits scraping via `max_posts`
- Always produces deterministic JSON output
- Skips gracefully when Instagram restrictions apply

**Note:**
Anonymous access to post pagination is currently restricted by Instagram.
The scraper attempts the official public endpoint and fails gracefully when access is blocked.

---

## Installation / Prerequisites

- Ruby 3.x+
- Bundler (`gem install bundler`)
- Required gems: `httparty`, `nokogiri`, `json`

---

## Project Structure
```bash
scraper/
├── bin/
│ └── run_scraper.rb # CLI runner / orchestrator
├── lib/
│ ├── profile_scraper.rb # Profile metadata scraper
│ └── post_scraper.rb # Post pagination scraper
└── README.md
```

---

## Running from CLI

```bash
ruby scraper/bin/run_scraper.rb USERNAME
```

Example:

```bash
ruby scraper/bin/run_scraper.rb lilbieber
```

## Generated Files

The runner always generates **two JSON files**:

- `USERNAME_profile.json`
- `USERNAME_posts.json`

These files are created **even when scraping is partially or fully restricted**.

---

## Output Guarantees

This system is designed for **automation and pipelines**.

### Guaranteed Behavior

- Output files are **always generated**
- Failures are **captured as structured errors**
- The process **never crashes the pipeline**
- Status is always explicit: `success`, `partial`, `failed`, or `skipped`

This ensures compatibility with:

- Background jobs
- Data pipelines
- Dashboards
- Retry systems

---

## Profile Scraper Usage (Library Mode)

```ruby
require_relative 'lib/profile_scraper'
require 'json'

username = "lilbieber"
scraper = ProfileScraper.new(username)

profile = scraper.scrape_profile
puts JSON.pretty_generate(profile)
```

### Resilience Strategy

The profile scraper is intentionally **multi-layered**:

- Fetches public profile HTML
- Parses OpenGraph and metadata tags
- Extracts structured data without relying on fragile internal APIs
- Retries failed requests with exponential backoff
- Rotates user agents per request

### Avoids Fragile Techniques

This approach avoids:

- OAuth coupling
- Cookie copying
- Session replay
- Browser automation (Playwright / Puppeteer)

---

## Post Scraping Strategy

Post scraping uses Instagram’s **public GraphQL pagination** when possible.

### Important Constraints

- Instagram does **not reliably expose numeric `user_id`** in public HTML
- GraphQL pagination **requires `user_id`**
- When `user_id` is unavailable:
  - Post scraping is **skipped**
  - A structured error is written
  - The pipeline continues safely

#### Example Error Payload

```json
{
  "status": "skipped",
  "error": {
    "reason": "missing_user_id",
    "message": "Instagram does not expose numeric user IDs in public HTML. Post pagination via GraphQL requires user_id.",
    "retryable": false
  }
}
```

This behavior is **intentional** and mirrors real-world production constraints.

---

### Design Principles
- Anonymous by default (no auth, no cookies)
- Deterministic outputs
- Clear error semantics
- Modular and testable
- Ready for background workers or cron jobs

### Scalability Notes

This project is structured to support:

- Sidekiq / background workers
- Scheduled scraping
- Queue-based orchestration
- Future API wrappers or adapters

Scrapers are isolated and stateless, making horizontal scaling trivial.

### Disclaimer

This project scrapes **publicly accessible Instagram data.**
Instagram may change its public interfaces at any time.

This implementation favors **stability and observability** over brittle scraping techniques.
