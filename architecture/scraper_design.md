# Architectural Design

## 1. Data Access Strategy

### HTML + Embedded JSON
- Instagram profile pages include a `<script type="application/ld+json">` and `window._sharedData` containing profile info and initial posts.
- Use **Nokogiri** to parse HTML and extract embedded JSON.

### GraphQL Queries for Pagination
- Instagram GraphQL endpoints provide paginated post data.
- Each query requires:
  - `query_hash` (specific to IG endpoint)
  - `variables` (user ID, pagination cursor, number of posts to fetch)
- Parse JSON response to fetch posts and metadata.

### No O-Auth / Session Required
- System uses **public endpoints only**; no login or Puppeteer/browser automation.
- Rotate **user-agents** to prevent bot detection.
- Optional: support **public proxies** for scaling.

---

## 2. Scraper Structure

### Worker Flow
- A queue stores usernames to scrape (e.g., from a discovery service or static list).
- Worker threads pull usernames, scrape profile + posts, and output JSON.
- Each worker handles:
  - HTTP request
  - Parsing profile JSON
  - Parsing posts via HTML and GraphQL
  - Handling errors/retries/backoff

### Error Handling & Resilience
- HTTP errors → retry with exponential backoff.
- 429 Too Many Requests → pause worker for a cool-down period.
- Detect temporary blocks using empty responses or HTML redirects.
- Log errors for monitoring.

### Scalability
- Use `Concurrent::ThreadPoolExecutor` (from **concurrent-ruby**) for worker threads.
- Modular classes (`ProfileScraper`, `PostScraper`, `Worker`) allow easy extension.

---

## 3. Proxy & User-Agent Strategy
- Maintain a pool of **user-agents** (desktop/mobile).
- Optional **proxy rotation** for higher scale.
- Each request randomly selects a user-agent (and optionally a proxy).

---

## 4. Raw Data Fields

### Profile
- `username`, `full_name`, `bio`, `follower_count`, `following_count`, `posts_count`, `profile_image_url`, `category`, `is_verified`, `external_url`

### Post
- `id`, `shortcode`, `caption`, `like_count`, `view_count`, `timestamp`, `media_type`, `media_urls`, `location`, `permalink`

---

## 5. Frequency & Scheduling
- **Profiles:** scrape once daily.
- **Posts:** scrape hourly if needed (or every run).
- System can scale to handle multiple accounts via queue and worker threads.

---
