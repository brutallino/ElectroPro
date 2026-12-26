# frozen_string_literal: true

require 'fileutils'
require 'time'
require 'tmpdir'

module ElectroProPrototype
  module TestHelpers
    class AssertionError < StandardError; end

    module_function

    def assert(condition, message = 'assertion failed')
      raise AssertionError, message unless condition

      true
    end

    def assert_equal(expected, actual, message = nil)
      return true if expected == actual

      raise AssertionError, "#{message || 'values differ'}: expected=#{expected.inspect} actual=#{actual.inspect}"
    end

    def assert_raises(expected_class = StandardError, message = nil)
      raised = nil
      begin
        yield
      rescue expected_class => e
        raised = e
      rescue StandardError => e
        raise AssertionError, "#{message || 'unexpected exception'}: expected #{expected_class}, got #{e.class}: #{e.message}"
      end
      raise AssertionError, message || "expected #{expected_class} but nothing was raised" unless raised

      raised
    end

    def assert_sketchup!
      assert(
        defined?(Sketchup) && Sketchup.respond_to?(:active_model),
        'Sketchup Ruby API is not available; run this script inside SketchUp Pro 2024+'
      )
    end

    def assert_blank_model!(model = Sketchup.active_model)
      assert_sketchup!
      assert(model, 'No active SketchUp model')
      entities = model.entities
      assert(entities.respond_to?(:length), 'Active model entities are not accessible')
      assert(
        entities.length.zero?,
        'Prototype requires a brand-new blank model; refusing to modify a non-empty model'
      )
      model
    end

    def assert_safe_output_path!(path, allowed_root)
      assert_safe_path_within!(path, allowed_root)
      assert(!File.exist?(path), "Refusing to overwrite existing output path: #{path}")
      path
    end

    def assert_safe_path_within!(path, allowed_root)
      expanded_path = File.expand_path(path)
      expanded_root = File.expand_path(allowed_root)
      allowed = expanded_path == expanded_root || expanded_path.start_with?(expanded_root + File::SEPARATOR)
      assert(allowed, "Path escapes the allowed workspace: #{path}")
      expanded_path
    end

    def with_temp_directory(prefix = 'electropro_prototype')
      dir = Dir.mktmpdir(prefix)
      yield dir
    ensure
      if dir && Dir.exist?(dir) && ENV['ELECTROPRO_PROTO_KEEP_TMP'] != '1'
        FileUtils.remove_entry(dir)
      end
    end

    def create_check(checks, name)
      started = Time.now.utc
      details = yield
      checks << {
        name: name,
        passed: true,
        started_at: started.iso8601,
        details: details
      }
    rescue StandardError => e
      checks << {
        name: name,
        passed: false,
        started_at: started.iso8601,
        error: "#{e.class}: #{e.message}",
        backtrace: (e.backtrace || []).first(8)
      }
    end

    def reopen_model(path)
      assert_sketchup!
      assert(File.file?(path), "Saved model not found: #{path}")
      unless Sketchup.respond_to?(:open_file)
        raise AssertionError, 'Sketchup.open_file is not available; reopen the generated model manually and run verify stage'
      end

      result = Sketchup.open_file(path)
      assert(result != false, "Sketchup.open_file returned false for #{path}")
      model = Sketchup.active_model
      assert(model, 'No active model after Sketchup.open_file')
      assert_equal(
        File.expand_path(path),
        File.expand_path(model.path.to_s),
        'Opened model path does not match requested path'
      )
      model
    end

    def trigger_action(action)
      assert_sketchup!
      assert(Sketchup.respond_to?(:send_action), 'Sketchup.send_action is not available')
      Sketchup.send_action(action)
    rescue StandardError => e
      { ok: false, action: action, error: "#{e.class}: #{e.message}" }
    end

    def mm_value(value)
      return value.to_mm if value.respond_to?(:to_mm)

      value.to_f / 1.mm
    end

    def uuid
      require 'securerandom'
      SecureRandom.uuid
    end
  end
end
