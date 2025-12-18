# frozen_string_literal: true

require 'httparty'
require 'json'
require 'uri'

class PostScraper
  BASE_URL = 'https://www.instagram.com/graphql/query/'
  POSTS_PER_PAGE = 12

  # NOTE:
  # Instagram frequently invalidates query_hash values.
  # This hash may stop working at any time.
  QUERY_HASH = '003056d32c2554def87228bc3fd9668a'

  def initialize(user_id, max_posts: 50)
    @user_id = user_id
    @max_posts = max_posts
    @posts = []
  end

  def scrape_posts
    return [] unless numeric_user_id?

    scrape_via_graphql
    @posts
  rescue StandardError => e
    warn "PostScraper aborted: #{e.message}"
    {
      status: 'partial',
      posts: [],
      error: {
        type: e.class.name,
        message: e.message,
        retryable: true
      }
    }
  end

  private

  def numeric_user_id?
    @user_id.to_s.match?(/^\d+$/)
  end

  def scrape_via_graphql
    cursor = nil

    loop do
      response = fetch_page(cursor)
      edges = extract_edges(response)

      break if edges.empty?

      edges.each do |edge|
        @posts << parse_post(edge['node'])
        return if @posts.size >= @max_posts
      end

      page_info = extract_page_info(response)
      break unless page_info['has_next_page']

      cursor = page_info['end_cursor']
      sleep rand(1.5..3.0)
    end
  end

  def fetch_page(cursor)
    variables = {
      id: @user_id,
      first: POSTS_PER_PAGE,
      after: cursor
    }.compact

    response = HTTParty.get(
      BASE_URL,
      query: {
        query_hash: QUERY_HASH,
        variables: variables.to_json
      },
      headers: headers,
      timeout: 10
    )

    raise "HTTP #{response.code}" unless response.success?

    body = JSON.parse(response.body)

    if body['errors']
      raise "GraphQL query invalid or expired"
    end

    body
  end

  def extract_edges(response)
    response.dig('data', 'user', 'edge_owner_to_timeline_media', 'edges') || []
  end

  def extract_page_info(response)
    response.dig('data', 'user', 'edge_owner_to_timeline_media', 'page_info') || {}
  end

  def parse_post(node)
    {
      id: node['id'],
      shortcode: node['shortcode'],
      caption: node.dig('edge_media_to_caption', 'edges')&.first&.dig('node', 'text'),
      like_count: node.dig('edge_media_preview_like', 'count'),
      comment_count: node.dig('edge_media_to_comment', 'count'),
      timestamp: node['taken_at_timestamp'],
      media_type: node['__typename'],
      media_url: node['display_url'],
      permalink: "https://www.instagram.com/p/#{node['shortcode']}/"
    }
  end

  def headers
    {
      'User-Agent' => user_agents.sample,
      'Accept' => 'application/json',
      'Referer' => 'https://www.instagram.com/'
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
