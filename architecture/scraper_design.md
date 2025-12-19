# Architectural Design

## 1. Data Access Strategy

### HTML Parsing
- Use **Nokogiri** to parse public Instagram profile pages.
- Extract profile metadata from:
  - OpenGraph meta tags (`og:description`, `og:image`)
  - `<title>` tag
  - Embedded JSON if present (e.g., `window._sharedData` or `<script type="application/ld+json">`)
- Note: **verified badges and posts are no longer available in raw HTML**, they are rendered dynamically via JavaScript. Pure HTML parsers will see empty results.

### GraphQL Queries for Post Pagination
- Instagram GraphQL endpoints provide paginated post data.
- Each query requires:
  - `query_hash` (endpoint-specific)
  - `variables` (numeric user ID, pagination cursor, number of posts)
- Limitations:
  - Numeric `user_id` is not reliably exposed in public HTML
  - Anonymous access may be restricted or blocked
  - Scraper **gracefully skips** post scraping when `user_id` is unavailable

### Public-Only Access
- No OAuth, login, cookies, or browser automation required.
- Rotate **user-agents** to reduce request fingerprinting.
- Optional: support public proxies for higher-scale scraping.

---

## 2. Scraper Structure

### Worker Flow
- Queue stores usernames to scrape (from discovery service or static list).
- Worker threads process usernames:
  - Fetch profile HTML
  - Parse metadata (full name, followers, biography, etc.)
  - Attempt post scraping via GraphQL (if `user_id` available)
  - Output JSON files:
    - `{username}_profile.json`
    - `{username}_posts.json`
- Each worker handles:
  - HTTP requests
  - Error handling and retries
  - Exponential backoff on failures

### Error Handling & Resilience
- HTTP errors → retry with exponential backoff
- 429 / rate limits → pause worker or queue retry
- Empty responses / missing data → log structured errors
- Always produce **deterministic JSON output**, even on partial or skipped scraping

### Output Guarantees
- Status codes: `success`, `partial`, `failed`, `skipped`
- Error payloads are structured:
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

## 3. Proxy & User-Agent Strategy
- Pool of desktop & mobile user-agents for each request.
- Optional proxy rotation for large-scale scraping.
- Each HTTP request randomly selects a user-agent (and proxy if configured).

## 4. Raw Data Fields

### Profile
- `username`, `full_name`, `biography`, `follower_count`, `following_count`, `posts_count`
- `profile_picture_url`, `category`, `is_verified`, `external_url`

### Post (when `user_id` available)
- `id`, `shortcode`, `caption`, `like_count`, `comment_count`, `timestamp`
- `media_type`, `media_url`, `permalink`

## 5. Frequency & Scheduling
- **Profiles:** scrape once daily
- **Posts:** scrape hourly or per run if `user_id` is available
- Supports multiple accounts via queue and worker threads

## 6. Scalability & Extensibility
- Modular classes: `ProfileScraper`, `PostScraper`, `Worker`
- Stateless scrapers → horizontal scaling is trivial
- Ready for:
  - Sidekiq / background workers
  - Cron jobs
  - Queue-based orchestration
  - Future API wrappers or adapters

## 7. Limitations & Notes
- Verified badges and posts are rendered via JavaScript; Ruby HTML parsers cannot see them.
- Post scraping is limited by Instagram’s public endpoints; authentication is required for full access.
- System designed for resilience, observability, and production-safe outputs without relying on brittle scraping methods.
