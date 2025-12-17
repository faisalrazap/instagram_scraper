# frozen_string_literal: true

require 'httparty'
require 'nokogiri'
require 'json'
require 'uri'

class ProfileScraper
  BASE_URL = 'https://www.instagram.com'

  def initialize(username)
    @username = username
  end

  def scrape_profile
    html = fetch_profile_html
    json = extract_next_data(html)
    parse_profile(json)
  rescue StandardError => e
    warn "Primary method failed: #{e.message}"
    scrape_via_public_api
  end

  private

  def fetch_profile_html
    url = "#{BASE_URL}/#{URI.encode_www_form_component(@username)}/"
    response = HTTParty.get(url, headers: browser_headers, timeout: 10)
    raise "HTTP #{response.code}" unless response.success?
    response.body
  end

  def extract_next_data(html)
    doc = Nokogiri::HTML(html)
    script = doc.at_css('script#__NEXT_DATA__')
    raise '__NEXT_DATA__ not found' unless script
    JSON.parse(script.text)
  end

  def parse_profile(data)
    user = data.dig('props', 'pageProps', 'user')
    raise 'User data missing' unless user

    build_profile_hash(user)
  end

  def scrape_via_public_api
    url = "#{BASE_URL}/api/v1/users/web_profile_info/?username=#{@username}"

    response = HTTParty.get(
      url,
      headers: browser_headers.merge(
        'X-IG-App-ID' => '936619743392459' # required header
      ),
      timeout: 10
    )

    raise "Fallback HTTP #{response.code}" unless response.success?

    user = response.dig('data', 'user')
    raise 'Fallback user data missing' unless user

    build_profile_hash(user)
  rescue StandardError => e
    warn "Fallback failed: #{e.message}"
    nil
  end

  def build_profile_hash(user)
    {
      username: user['username'],
      full_name: user['full_name'],
      biography: user['biography'],
      follower_count: user.dig('edge_followed_by', 'count')&.to_i,
      following_count: user.dig('edge_follow', 'count'),
      posts_count: user.dig('edge_owner_to_timeline_media', 'count'),
      profile_picture_url: user['profile_pic_url_hd'],
      is_verified: user['is_verified'],
      category: user['category_name'],
      external_url: user['external_url']
    }
  end

  def browser_headers
    {
      'User-Agent' => user_agents.sample,
      'Accept' => 'text/html,application/json',
      'Accept-Language' => 'en-US,en;q=0.9',
      'Referer' => 'https://www.instagram.com/',
      'Connection' => 'keep-alive'
    }
  end

  def user_agents
    [
      'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)',
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
      'Mozilla/5.0 (iPhone; CPU iPhone OS 16_0 like Mac OS X)'
    ]
  end
end
