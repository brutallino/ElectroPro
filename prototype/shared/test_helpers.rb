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

    def monotonic_time
      Process.clock_gettime(Process::CLOCK_MONOTONIC)
    rescue NameError
      Time.now.to_f
    end

    def last_reopen_info
      @last_reopen_info
    end

    def same_path?(path_a, path_b)
      expanded_a = File.expand_path(path_a.to_s)
      expanded_b = File.expand_path(path_b.to_s)
      if File::ALT_SEPARATOR
        expanded_a.tr('\\', '/').casecmp?(expanded_b.tr('\\', '/'))
      else
        expanded_a == expanded_b
      end
    end

    def save_model_file(model, path)
      started = monotonic_time
      assert_sketchup!
      result = model.save(path)
      seconds = monotonic_time - started
      exists = File.file?(path)
      bytes = exists ? File.size(path) : nil
      {
        path: path,
        result: result,
        saved: result != false,
        exists: exists,
        bytes: bytes,
        non_empty: bytes.to_i.positive?,
        seconds: seconds,
        active_model_path: Sketchup.active_model ? Sketchup.active_model.path.to_s : nil
      }
    rescue StandardError => e
      exists = File.file?(path) rescue false
      bytes = exists ? File.size(path) : nil
      {
        path: path,
        result: false,
        saved: false,
        exists: exists,
        bytes: bytes,
        non_empty: bytes.to_i.positive?,
        seconds: monotonic_time - started,
        active_model_path: Sketchup.active_model ? Sketchup.active_model.path.to_s : nil,
        error: "#{e.class}: #{e.message}"
      }
    end

    def close_model_for_reopen(model)
      info = { attempted: !model.nil?, close_method: nil, closed: false, active_model_path_after_close: nil }
      return info unless model

      unless model.respond_to?(:close)
        info[:error] = 'model.close is not available'
        return info
      end

      model.close(true)
      info[:close_method] = 'model.close(true)'
      info[:closed] = true
      sleep(0.05)
      active = Sketchup.active_model
      info[:active_model_path_after_close] = active ? active.path.to_s : nil
      info
    rescue StandardError => e
      info[:error] = "#{e.class}: #{e.message}"
      info
    end

    def open_model_file(path)
      version_number = Sketchup.respond_to?(:version_number) ? Sketchup.version_number.to_i : 0
      method_used = nil
      result = nil
      begin
        if version_number >= 2_600_000_000
          method_used = 'open_file(path, with_status: true, show_version_warning_dialog: false)'
          result = Sketchup.open_file(path, with_status: true, show_version_warning_dialog: false)
        elsif version_number >= 2_100_000_000
          method_used = 'open_file(path, with_status: true)'
          result = Sketchup.open_file(path, with_status: true)
        else
          method_used = 'open_file(path)'
          result = Sketchup.open_file(path)
        end
      rescue ArgumentError
        method_used = 'open_file(path) [fallback after ArgumentError]'
        result = Sketchup.open_file(path)
      end
      { result: result, method: method_used }
    end

    def reopen_model(path, close_model: nil, wait_timeout: 15.0)
      assert_sketchup!
      expanded_path = File.expand_path(path)
      assert(File.file?(expanded_path), "Saved model not found: #{path}")
      file_bytes = File.size(expanded_path)
      assert(file_bytes.positive?, "Saved model file is empty (0 bytes): #{path}")
      unless Sketchup.respond_to?(:open_file)
        raise AssertionError, 'Sketchup.open_file is not available; reopen the generated model manually and run verify stage'
      end

      close_info = close_model_for_reopen(close_model)
      open_info = open_model_file(expanded_path)
      first_open_result = open_info[:result]
      retried_after_file_new = false
      if open_info[:result] == false && Sketchup.active_model.nil? && Sketchup.respond_to?(:file_new)
        Sketchup.file_new
        retried_after_file_new = true
        open_info = open_model_file(expanded_path)
      end
      result = open_info[:result]
      active_after_open = Sketchup.active_model
      diagnostic = {
        path: expanded_path,
        file_bytes: file_bytes,
        close_info: close_info,
        open_method: open_info[:method],
        first_open_result: first_open_result,
        retried_after_file_new: retried_after_file_new,
        open_result: result,
        active_model_path_immediately_after_open: active_after_open ? active_after_open.path.to_s : nil
      }
      assert(
        result != false,
        "Sketchup.open_file returned false for #{path} (#{diagnostic.inspect})"
      )

      started = monotonic_time
      model = nil
      loop do
        model = Sketchup.active_model
        if model && !model.equal?(close_model) && same_path?(model.path.to_s, expanded_path)
          break
        end
        break if monotonic_time - started >= wait_timeout

        sleep(0.1)
      end
      diagnostic[:wait_seconds] = (monotonic_time - started).round(3)
      diagnostic[:active_model_path_after_wait] = model ? model.path.to_s : nil
      @last_reopen_info = diagnostic
      assert(model, "No active model after Sketchup.open_file (#{diagnostic.inspect})")
      assert(
        !model.equal?(close_model),
        "Active model is still the previously closed model after open_file (#{diagnostic.inspect})"
      )
      assert(
        same_path?(model.path.to_s, expanded_path),
        "Opened model path does not match requested path (#{diagnostic.inspect})"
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

    def undo
      assert_sketchup!
      if Sketchup.respond_to?(:undo)
        Sketchup.undo
        { ok: true, method: 'Sketchup.undo' }
      else
        result = trigger_action('editUndo:')
        result.is_a?(Hash) ? result : { ok: true, method: 'send_action(editUndo:)' }
      end
    rescue StandardError => e
      { ok: false, method: 'undo', error: "#{e.class}: #{e.message}" }
    end

    def redo
      assert_sketchup!
      if Sketchup.respond_to?(:redo)
        Sketchup.redo
        { ok: true, method: 'Sketchup.redo' }
      else
        result = trigger_action('editRedo:')
        result.is_a?(Hash) ? result : { ok: true, method: 'send_action(editRedo:)' }
      end
    rescue StandardError => e
      { ok: false, method: 'redo', error: "#{e.class}: #{e.message}" }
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
