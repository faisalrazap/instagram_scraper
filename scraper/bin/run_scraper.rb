# frozen_string_literal: true

ROOT = File.expand_path('..', __dir__)

require File.join(ROOT, 'lib', 'profile_scraper')
require File.join(ROOT, 'lib', 'post_scraper')
require 'json'
require 'time'

username = ARGV[0] || 'lilbieber'
timestamp = Time.now.utc.iso8601

# ---------- profile scraping ----------

profile_result = {
  username: username,
  fetched_at: timestamp,
  status: 'failed',
  profile: nil,
  error: nil
}

begin
  profile = ProfileScraper.new(username).scrape_profile

  profile_result[:status] = 'success'
  profile_result[:profile] = profile
rescue StandardError => e
  profile_result[:error] = e.message
end

File.write(
  "#{username}_profile.json",
  JSON.pretty_generate(profile_result)
)

puts "Profile result written to #{username}_profile.json"

# ---------- post scraping ----------

posts_result = {
  username: username,
  fetched_at: timestamp,
  strategy: 'graphql_public',
  status: 'skipped',
  posts_count: 0,
  posts: [],
  error: nil
}

user_id = profile_result.dig(:profile, :id)

if user_id
  begin
    posts = PostScraper.new(user_id, max_posts: 50).scrape_posts

    posts_result[:status] = posts.any? ? 'success' : 'partial'
    posts_result[:posts] = posts
    posts_result[:posts_count] = posts.size
  rescue StandardError => e
    posts_result[:status] = 'failed'
    posts_result[:error] = e.message
  end
else
  posts_result[:status] = 'skipped'
  posts_result[:error] = {
    reason: 'missing_user_id',
    message: 'Instagram does not expose numeric user IDs in public HTML. Post pagination via GraphQL requires user_id.',
    retryable: false
  }
end

File.write(
  "#{username}_posts.json",
  JSON.pretty_generate(posts_result)
)

puts "Posts result written to #{username}_posts.json"
