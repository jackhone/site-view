# frozen_string_literal: true

require "listen"
require "json"

# Watches theme files for changes and broadcasts SSE events to connected browsers.
class ThemeWatcher
  CSS_EXTENSIONS = %w[.css .scss .sass].freeze

  def initialize(theme_dir)
    @theme_dir = theme_dir
    @listeners = []
    @mutex = Mutex.new
    @listener = nil
  end

  # Subscribe a new SSE client. Returns a queue that receives events.
  def subscribe
    queue = Queue.new
    @mutex.synchronize { @listeners << queue }
    queue
  end

  # Unsubscribe an SSE client.
  def unsubscribe(queue)
    @mutex.synchronize { @listeners.delete(queue) }
  end

  # Start watching the theme directory in a background thread.
  def start!
    watch_dirs = %w[blocks templates partials assets].map { |d|
      File.join(@theme_dir, d)
    }.select { |d| File.directory?(d) }

    return if watch_dirs.empty?

    @listener = Listen.to(*watch_dirs, latency: 0.1) do |modified, added, removed|
      changed_files = [modified, added, removed].flatten.compact
      changed_files.each { |file| broadcast_change(file) }
    end

    @listener.start
    puts "Watching: #{watch_dirs.map { |d| d.sub(@theme_dir + "/", "") }.join(", ")}"
  end

  def stop!
    @listener&.stop
  end

  def broadcast_css_reload!
    event = { type: "css_reload", file: "colors" }.to_json
    @mutex.synchronize { @listeners.each { |q| q << event } }
  end

  private

  def broadcast_change(file)
    relative = file.sub("#{@theme_dir}/", "")
    event_type = css_only_change?(file) ? "css_reload" : "reload"

    puts "  → changed: #{relative} (#{event_type})"

    event = { type: event_type, file: relative }.to_json
    @mutex.synchronize do
      @listeners.each { |q| q << event }
    end
  end

  def css_only_change?(file)
    CSS_EXTENSIONS.include?(File.extname(file).downcase)
  end
end
