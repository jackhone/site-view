# frozen_string_literal: true

require "bundler"
# Puma 6.6+ expects Bundler::ORIGINAL_ENV to be set (normally done by `bundle exec`).
# When running as `ruby serve.rb` directly, set it here before Puma loads.
Bundler::ORIGINAL_ENV = ENV.to_h.freeze unless defined?(Bundler::ORIGINAL_ENV)
require "bundler/setup"
require_relative "lib/server"

theme_dir = Dir.pwd

puts "Starting theme-dev-env server..."
puts "Theme directory: #{theme_dir}"
puts "Server: http://localhost:3000"
puts ""

ThemeDevEnv::Server.run!(theme_dir)
