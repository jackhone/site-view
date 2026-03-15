#!/usr/bin/env ruby
# frozen_string_literal: true

# sync.rb — Sync relevant files from the Easol app repo into theme-dev-env.
#
# Usage:
#   EASOL_PATH=~/Repos/easol ruby sync.rb
#
# What it syncs:
#   app/filters/          → lib/filters/easol_filters.rb  (pure Ruby, no Rails deps)
#   app/models/color_system/ → lib/color_system/           (pure Ruby)
#
# What it does NOT sync:
#   app/tags/  — tags intentionally differ (mock vs real). Instead, prints a diff
#                of tag changes so you can update mock stubs if needed.

require "fileutils"
require "open3"

EASOL_PATH = ENV["EASOL_PATH"] || File.expand_path("~/Repos/easol")
DEV_ENV_PATH = File.dirname(__FILE__)

unless File.directory?(EASOL_PATH)
  abort "Error: EASOL_PATH not found at #{EASOL_PATH}\nUsage: EASOL_PATH=/path/to/easol ruby sync.rb"
end

puts "Syncing from: #{EASOL_PATH}"
puts "Into: #{DEV_ENV_PATH}"
puts ""

# ===== Sync color_system =====
def sync_color_system(easol_path, dev_path)
  puts "=== Syncing color_system ==="
  src = File.join(easol_path, "app", "models", "color_system")
  dst = File.join(dev_path, "lib", "color_system")

  %w[scale_generator.rb token_generator.rb].each do |file|
    src_file = File.join(src, file)
    dst_file = File.join(dst, file)

    unless File.exist?(src_file)
      puts "  SKIP #{file} — not found in Easol"
      next
    end

    content = File.read(src_file)

    # Remove Rails-specific requires
    content = content
      .gsub(/^require "rails_helper"\n?/, "")
      .gsub(/^require_relative ".*application_record.*"\n?/, "")

    if File.exist?(dst_file) && File.read(dst_file) == content
      puts "  OK   #{file} — unchanged"
    else
      File.write(dst_file, content)
      puts "  SYNC #{file} — updated"
    end
  end
  puts ""
end

# ===== Show tag diff =====
def show_tag_diff(easol_path)
  puts "=== Tag interface changes (review stubs manually) ==="
  tag_dir = File.join(easol_path, "app", "tags")

  unless File.directory?(tag_dir)
    puts "  app/tags/ not found — skipping"
    puts ""
    return
  end

  tag_files = Dir.glob(File.join(tag_dir, "*.rb")).map { File.basename(it) }
  puts "  Production tags in Easol (#{tag_files.length}):"
  tag_files.sort.each { |f| puts "    - #{f}" }
  puts ""
  puts "  If any tag parse/render interface changed, update the corresponding"
  puts "  stub in lib/tags/ to match the new expected output."
  puts ""
end

# ===== Sync filters =====
def sync_filters(easol_path, dev_path)
  puts "=== Reviewing filters ==="
  filter_dir = File.join(easol_path, "app", "filters")

  unless File.directory?(filter_dir)
    puts "  app/filters/ not found — skipping"
    puts ""
    return
  end

  filter_files = Dir.glob(File.join(filter_dir, "*.rb")).map { File.basename(it) }
  puts "  Production filters (#{filter_files.length}): #{filter_files.sort.join(", ")}"
  puts ""
  puts "  NOTE: Filters are manually adapted in lib/filters/easol_filters.rb"
  puts "  (Rails dependencies removed). Review production filters for new methods:"

  filter_files.sort.each do |fname|
    src = File.join(filter_dir, fname)
    methods = File.read(src).scan(/^\s+def (\w+)/).flatten
    puts "    #{fname}: #{methods.join(", ")}"
  end
  puts ""
end

sync_color_system(EASOL_PATH, DEV_ENV_PATH)
sync_filters(EASOL_PATH, DEV_ENV_PATH)
show_tag_diff(EASOL_PATH)

puts "Done. Review any changes and run 'bundle exec ruby serve.rb' to test."
