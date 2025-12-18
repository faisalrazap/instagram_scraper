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
    parse_profile(html)
  rescue StandardError => e
    warn "Failed to scrape profile for #{@username}: #{e.message}"
    nil
  end

  private

  # ------------------ fetch HTML ------------------
  def fetch_profile_html
    retries = 0
    begin
      url = "#{BASE_URL}/#{URI.encode_www_form_component(@username)}/"
      response = HTTParty.get(url, headers: browser_headers, timeout: 10)
      raise "HTTP #{response.code}" unless response.success?

      html = response.body
      raise 'Empty HTML' if html.strip.empty?

      html
    rescue StandardError => e
      retries += 1
      if retries <= 3
        sleep 2**retries # exponential backoff
        retry
      else
        raise e
      end
    end
  end

  # ------------------ parse HTML ------------------
  def parse_profile(html)
    doc = Nokogiri::HTML(html)

    meta_description = doc.at('meta[property="og:description"]')&.[]('content')
    meta_image       = doc.at('meta[property="og:image"]')&.[]('content')
    title_tag        = doc.at('title')&.text

    raise 'Profile data not found in HTML' unless meta_description && title_tag

    # Example meta_description: "292M Followers, 911 Following, 8,836 Posts - See Instagram photos and videos from lilbieber (@lilbieber)"
    # followers, following, posts_count = meta_description.scan(/([\d,\.]+) Followers, ([\d,\.]+) Following, ([\d,\.]+) Posts/).flatten
    matches = meta_description.match(/([\d,.KM]+)\s+Followers,\s+([\d,.KM]+)\s+Following,\s+([\d,.KM]+)\s+Posts/)
    followers, following, posts_count = matches.captures if matches

    followers = parse_count(followers)
    following = parse_count(following)
    posts_count = parse_count(posts_count)

    {
      username: @username,
      full_name: extract_full_name(title_tag),
      biography: extract_meta_description(doc),
      follower_count: followers,
      following_count: following,
      posts_count: posts_count,
      profile_picture_url: meta_image,
      is_verified: verified?(doc),
      category: extract_category(doc),
      external_url: extract_external_url(doc)
    }
  end

  def parse_count(str)
    return 0 if str.nil?
    str = str.gsub(',', '').upcase
    if str.end_with?('M')
      (str.to_f * 1_000_000).to_i
    elsif str.end_with?('K')
      (str.to_f * 1_000).to_i
    else
      str.to_i
    end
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

  def str
    return 0 unless str
    str.gsub(/[^\d]/, '').to_i
  end

  def extract_full_name(title)
    title.match(/^(.*?) \(@#{@username}\)/)&.captures&.first || ''
  end

  def extract_meta_description(doc)
    doc.at('meta[name="description"]')&.[]('content') || ''
  end

  def verified?(doc)
    return nil if doc.css('svg').empty?
    !doc.css('svg[aria-label="Verified"]').empty?
  end

  def extract_category(doc)
    # category appears sometimes in profile header
    doc.at('a[href*="/explore/locations"]')&.text
  end

  def extract_external_url(doc)
    doc.at('a[href^="http"]')&.[]('href')
  end
end
