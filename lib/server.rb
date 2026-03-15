# frozen_string_literal: true

require "sinatra/base"
require "sinatra/json"
require "json"
require "cgi"
require "timeout"

require_relative "renderer"
require_relative "watcher"
require_relative "block_explorer"
require_relative "css_compiler"

module ThemeDevEnv
  class Server < Sinatra::Base
    configure do
      set :show_exceptions, false
      set :raise_errors, false
    end

    class << self
      def run!(theme_dir)
        @theme_dir = theme_dir
        @fixtures = load_fixtures(theme_dir)
        @renderer = ThemeRenderer.new(theme_dir, @fixtures)
        @explorer = BlockExplorer.new(theme_dir)
        @color_overrides = {}
        @watcher = ThemeWatcher.new(theme_dir)

        # Invalidate renderer caches on file change
        orig_broadcast = @watcher.method(:broadcast_change)
        @watcher.define_singleton_method(:broadcast_change) do |file|
          orig_broadcast.call(file)
          ThemeDevEnv::Server.renderer.invalidate_partial_cache! if file.include?("/partials/")
        end

        @watcher.start!

        set :bind, "0.0.0.0"
        set :port, ENV.fetch("PORT", 3000).to_i
        set :public_folder, File.join(File.dirname(__dir__), "public")

        # Auto-open browser
        Thread.new do
          sleep 0.5
          system("open http://localhost:#{settings.port} 2>/dev/null || xdg-open http://localhost:#{settings.port} 2>/dev/null")
        end

        super()
      end

      def theme_dir = @theme_dir
      def fixtures = @fixtures
      def renderer = @renderer
      def explorer = @explorer
      def watcher = @watcher
      def color_overrides = @color_overrides

      def load_fixtures(theme_dir)
        default_dir = File.join(File.dirname(__dir__), "fixtures")
        override_dir = File.join(theme_dir, ".theme-dev-env", "fixtures")

        %w[site company products cart blog_posts page].each_with_object({}) { |name, h|
          h[name] = load_fixture(name, override_dir, default_dir)
        }
      end

      def load_fixture(name, override_dir, default_dir)
        [override_dir, default_dir].each do |dir|
          path = File.join(dir, "#{name}.json")
          return JSON.parse(File.read(path)) if File.exist?(path)
        end
        nil
      end
    end

    # ===== Block Explorer UI =====
    get "/" do
      send_file File.join(settings.public_folder, "explorer.html")
    end

    # ===== Block Explorer API =====
    get "/api/blocks" do
      content_type :json
      self.class.explorer.blocks_list.to_json
    end

    get "/api/blocks/:key/schema" do
      key = params[:key]
      schema = self.class.explorer.block_schema(key)

      content_type :json
      {
        key: key,
        name: schema["name"] || key,
        attributes: schema["attributes"] || {},
        layout: schema["layout"],
        custom_types: self.class.explorer.custom_types
      }.to_json
    end

    get "/api/blocks/:key/render" do
      key = params[:key]
      vars = params.reject { |k, _| k == "key" || k == "splat" || k == "captures" }

      # Try to parse JSON values
      parsed_vars = vars.transform_values { |v|
        JSON.parse(v) rescue v
      }

      content_type :html
      self.class.renderer.render_block_page(key, parsed_vars)
    end

    # ===== Color Overrides API =====
    get "/api/colors" do
      content_type :json
      site = self.class.fixtures["site"] || {}
      overrides = self.class.color_overrides
      {
        primary_color: overrides["primary_color"] || site["primary_color"] || "#2563eb",
        secondary_color: overrides["secondary_color"] || site["secondary_color"] || "#7c3aed",
        body_background_color: overrides["body_background_color"] || site["body_background_color"] || "#ffffff",
        body_color: overrides["body_color"] || site["body_color"] || "#111827"
      }.to_json
    end

    post "/api/colors" do
      data = JSON.parse(request.body.read)
      allowed = %w[primary_color secondary_color body_background_color body_color]
      self.class.color_overrides.merge!(data.slice(*allowed))
      self.class.watcher.broadcast_css_reload!
      content_type :json
      { ok: true }.to_json
    end

    delete "/api/colors" do
      self.class.instance_variable_set(:@color_overrides, {})
      self.class.watcher.broadcast_css_reload!
      content_type :json
      { ok: true }.to_json
    end

    # ===== CSS API (for live hot-swap) =====
    get "/api/css" do
      content_type "text/css"
      compile_css_safe
    end

    # ===== Page Previews =====
    get "/pages/:type" do
      page_type = params[:type]
      self.class.renderer.render_page(page_type)
    end

    # ===== SSE Live Reload =====
    get "/sse" do
      content_type "text/event-stream"
      cache_control "no-cache"

      # Sinatra streaming
      stream(:keep_open) do |out|
        queue = self.class.watcher.subscribe
        out << "data: #{JSON.generate(type: "connected")}\n\n"

        begin
          loop do
            event = begin
              Timeout.timeout(15) { queue.pop }
            rescue Timeout::Error
              nil
            end

            if event
              out << "data: #{event}\n\n"
            else
              out << ": ping\n\n"  # keepalive — raises if client has disconnected
            end
          end
        rescue StandardError
          # Client disconnected
        ensure
          self.class.watcher.unsubscribe(queue)
        end
      end
    end

    # ===== Error handling =====
    error do
      e = env["sinatra.error"]
      status 500
      content_type :html
      <<~HTML
        <!DOCTYPE html>
        <html>
        <head><title>Server Error</title><style>
          body { font-family: monospace; background: #1e1e2e; color: #cdd6f4; padding: 2rem; }
          pre { background: #313244; padding: 1rem; border-radius: 6px; white-space: pre-wrap; color: #a6e3a1; }
        </style></head>
        <body>
          <h1 style="color:#f38ba8">Server Error</h1>
          <pre>#{CGI.escapeHTML(e.message)}\n#{e.backtrace&.first(10)&.join("\n")}</pre>
        </body>
        </html>
      HTML
    end

    private

    def compile_css_safe
      site_config = self.class.fixtures["site"] || {}
      CssCompiler.new(self.class.theme_dir, site_config, color_overrides: self.class.color_overrides).compile
    rescue StandardError => e
      "/* CSS compilation failed: #{CGI.escapeHTML(e.message)} */"
    end
  end
end
