# frozen_string_literal: true

require 'fileutils'
require 'json'
require 'rbconfig'
require 'time'

module ElectroProPrototype
  module ResultHelpers
    module_function

    def repository_root
      File.expand_path('../..', __dir__)
    end

    def default_results_root
      ENV['ELECTROPRO_PROTO_RESULTS_DIR'] ||
        File.join(repository_root, 'docs', 'validation', 'prototype_results', 'evidence')
    end

    def create_run_directory(prototype_id)
      base = File.join(default_results_root, prototype_id)
      FileUtils.mkdir_p(base)
      stamp = Time.now.utc.strftime('%Y%m%dT%H%M%SZ')
      platform = (defined?(RUBY_PLATFORM) ? RUBY_PLATFORM : 'unknown').to_s.gsub(/[^a-zA-Z0-9_-]+/, '_')
      candidate = File.join(base, "#{stamp}_#{platform}")
      suffix = 1
      while File.exist?(candidate)
        candidate = File.join(base, "#{stamp}_#{platform}_#{suffix}")
        suffix += 1
      end
      FileUtils.mkdir_p(candidate)
      candidate
    end

    def collect_environment(prototype_id:, prototype_version: '1.0.0')
      {
        prototype_id: prototype_id,
        prototype_version: prototype_version,
        date_utc: Time.now.utc.iso8601,
        sketchup_version: sketchup_value { Sketchup.version },
        sketchup_version_number: sketchup_value { Sketchup.version_number },
        ruby_version: defined?(RUBY_VERSION) ? RUBY_VERSION : nil,
        ruby_patchlevel: defined?(RUBY_PATCHLEVEL) ? RUBY_PATCHLEVEL : nil,
        ruby_platform: defined?(RUBY_PLATFORM) ? RUBY_PLATFORM : nil,
        ruby_description: defined?(RUBY_DESCRIPTION) ? RUBY_DESCRIPTION : nil,
        ruby_engine: defined?(RUBY_ENGINE) ? RUBY_ENGINE : nil,
        os: rbconfig_value('host_os'),
        os_version: os_version_string,
        cpu_arch: rbconfig_value('host_cpu'),
        cef_version: ENV['ELECTROPRO_CEF_VERSION'] || 'not-exposed-by-ruby-api',
        git_revision: ENV['ELECTROPRO_GIT_REVISION'] || git_revision_from_cli,
        sketchup_pro: sketchup_value { Sketchup.is_pro? },
        active_model_path: sketchup_value { Sketchup.active_model&.path }
      }
    end

    def sketchup_value
      return nil unless defined?(Sketchup)

      yield
    rescue StandardError
      nil
    end

    def rbconfig_value(key)
      return nil unless defined?(RbConfig)

      RbConfig::CONFIG[key]
    rescue StandardError
      nil
    end

    def os_version_string
      return nil unless defined?(RbConfig)
      return "Windows #{RbConfig::CONFIG['host_os']}" if RbConfig::CONFIG['host_os'].to_s =~ /mswin|mingw/i

      "#{RbConfig::CONFIG['host_os']} #{RUBY_PLATFORM}"
    rescue StandardError
      nil
    end

    def git_revision_from_cli
      return 'unknown' unless ENV['ELECTROPRO_PROTO_DETECT_GIT'] == '1'

      output = IO.popen(['git', 'rev-parse', '--short', 'HEAD'], err: File::NULL, &:read)
      output.to_s.strip.empty? ? 'unknown' : output.strip
    rescue StandardError
      'unknown'
    end

    def write_json(path, data)
      FileUtils.mkdir_p(File.dirname(path))
      File.write(path, "#{JSON.pretty_generate(data)}\n", encoding: 'UTF-8')
      path
    end

    def append_log(path, line)
      FileUtils.mkdir_p(File.dirname(path))
      File.open(path, 'a:UTF-8') { |file| file.puts("[#{Time.now.utc.iso8601}] #{line}") }
      path
    end

    def record_fatal_error(checks, data, error, stage: nil)
      info = {
        class: error.class.name,
        message: error.message,
        backtrace: (error.backtrace || []).first(12),
        stage: stage,
        at_utc: Time.now.utc.iso8601
      }
      checks << {
        name: 'fatal prototype error',
        passed: false,
        started_at: Time.now.utc.iso8601,
        error: "#{info[:class]}: #{info[:message]}",
        backtrace: info[:backtrace]
      }
      data[:fatal_error] = info if data.is_a?(Hash)
      info
    end

    def write_run_result(prototype_id, run_dir, checks, extra = {})
      summary = {
        environment: collect_environment(prototype_id: prototype_id),
        prototype_id: prototype_id,
        summary: {
          checks_total: checks.length,
          checks_passed: checks.count { |item| item[:passed] },
          checks_failed: checks.count { |item| !item[:passed] }
        },
        checks: checks
      }.merge(extra)
      write_json(File.join(run_dir, 'result.json'), summary)
      summary
    end

    def output(message)
      puts("[ElectroPro prototype] #{message}")
    end
  end
end
