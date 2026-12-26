# frozen_string_literal: true

require 'digest'
require 'fileutils'
require 'json'
require_relative '../shared/test_helpers'
require_relative '../shared/benchmark_helpers'
require_relative '../shared/result_helpers'

module ElectroProPrototype
  module P05Persistence
    RECORD_COUNT = (ENV['ELECTROPRO_P05_RECORD_COUNT'] || 10_000).to_i
    PROJECT_UUID = '5f4e3d2c-1b0a-4f9e-8d7c-6b5a49382716'

    module_function

    def run
      TestHelpers.assert_sketchup!
      model = TestHelpers.assert_blank_model!
      run_dir = ResultHelpers.create_run_directory('P-05_persistence')
      checks = []
      measurements = {}
      observations = {}

      observations[:initial_model_path_empty] = model.path.to_s.empty?
      observations[:sidecar_root_for_unsaved_model] = sidecar_root_for(model)
      TestHelpers.create_check(checks, 'unsaved model has explicit no-sidecar policy') do
        TestHelpers.assert(model.path.to_s.empty?, 'Expected blank unsaved model for this stage')
        TestHelpers.assert(sidecar_root_for(model).nil?, 'Unsaved model must not resolve a sidecar directory')
        { model_path: model.path, sidecar_root: sidecar_root_for(model) }
      end

      test_dir = File.join(run_dir, 'project_a')
      FileUtils.mkdir_p(test_dir)
      skp_path = File.join(test_dir, 'Test_Project.skp')
      TestHelpers.assert_safe_output_path!(skp_path, run_dir)
      save_details = TestHelpers.save_model_file(model, skp_path)
      observations[:save_details] = save_details
      TestHelpers.assert(save_details[:saved], "model.save failed: #{save_details.inspect}")
      TestHelpers.assert(save_details[:non_empty], "model.save produced missing/empty SKP: #{save_details.inspect}")
      model = Sketchup.active_model
      sidecar_root = sidecar_root_for(model)
      observations[:saved_model_path] = model.path
      observations[:sidecar_root] = sidecar_root
      TestHelpers.assert(sidecar_root, 'Sidecar root was not resolved for saved model')

      records = build_records(RECORD_COUNT)
      generate_seconds, json_text = BenchmarkHelpers.measure_seconds { JSON.generate(records) }
      parse_seconds, parsed = BenchmarkHelpers.measure_seconds { JSON.parse(json_text) }
      hash_seconds, content_hash = BenchmarkHelpers.measure_seconds { sha256(canonical_json(records)) }
      measurements[:json_scale] = {
        record_count: RECORD_COUNT,
        bytes: json_text.bytesize,
        generate_seconds: generate_seconds,
        parse_seconds: parse_seconds,
        canonical_hash_seconds: hash_seconds,
        content_hash: content_hash
      }

      TestHelpers.create_check(checks, 'canonical JSON hash is order-independent and change-sensitive') do
        a = canonical_json({ 'b' => 2, 'a' => { 'y' => [1, 2], 'x' => 'Кириллица' } })
        b = canonical_json({ 'a' => { 'x' => 'Кириллица', 'y' => [1, 2] }, 'b' => 2 })
        changed = canonical_json({ 'a' => { 'x' => 'Кириллица!', 'y' => [1, 2] }, 'b' => 2 })
        TestHelpers.assert_equal(a, b, 'canonical JSON must ignore hash insertion order')
        TestHelpers.assert_equal(sha256(a), sha256(b), 'equal canonical data must produce equal SHA-256')
        TestHelpers.assert(sha256(a) != sha256(changed), 'changed field must change hash')
        TestHelpers.assert_equal(parsed.length, RECORD_COUNT, 'JSON parse record count mismatch')
        { hash_equal: sha256(a) == sha256(b), changed_hash_differs: sha256(a) != sha256(changed) }
      end

      state = { sync_state: 'SYNCED', history: ['SYNCED'] }
      first_snapshot = nil
      TestHelpers.create_check(checks, 'initial snapshot write creates manifest and domain file') do
        state[:sync_state] = 'SKP_DIRTY'
        state[:history] << 'SKP_DIRTY'
        first_snapshot = write_snapshot(sidecar_root, 1, records, state)
        TestHelpers.assert(first_snapshot[:ok], "snapshot write failed: #{first_snapshot.inspect}")
        TestHelpers.assert(first_snapshot[:manifest_valid], 'manifest validation failed')
        TestHelpers.assert(first_snapshot[:file_valid], 'domain file validation failed')
        first_snapshot
      end

      TestHelpers.create_check(checks, 'failed export before rename preserves old snapshot') do
        old_manifest = File.binread(File.join(sidecar_root, 'manifest.json'))
        state[:sync_state] = 'EXPORTING'
        state[:history] << 'EXPORTING'
        failed_snapshot = write_snapshot(sidecar_root, 2, records, state, fail_before_rename: true)
        state[:sync_state] = 'SYNC_ERROR'
        state[:history] << 'SYNC_ERROR'
        current_manifest = File.binread(File.join(sidecar_root, 'manifest.json'))
        orphan_path = File.join(sidecar_root, 'data', 'records_r2.json')
        TestHelpers.assert_equal(old_manifest, current_manifest, 'failed export modified old manifest')
        TestHelpers.assert(!failed_snapshot[:ok], 'failure injection must fail')
        TestHelpers.assert_equal(first_snapshot[:content_hash], current_manifest ? JSON.parse(current_manifest)['content_hash'] : nil, 'old snapshot hash changed')
        TestHelpers.assert(!File.exist?(orphan_path), "failed export left orphan data file: #{orphan_path}")
        TestHelpers.assert(failed_snapshot[:cleanup] && failed_snapshot[:cleanup][:removed], "failed export did not record cleanup: #{failed_snapshot[:cleanup].inspect}")
        {
          failed_result: failed_snapshot,
          old_manifest_unchanged: true,
          orphan_path: orphan_path,
          orphan_removed: !File.exist?(orphan_path),
          sync_state: state[:sync_state]
        }
      end

      TestHelpers.create_check(checks, 'retry export replaces snapshot and reaches SYNCED') do
        state[:sync_state] = 'EXPORTING'
        state[:history] << 'EXPORTING'
        retry_snapshot = write_snapshot(sidecar_root, 3, records, state)
        state[:sync_state] = 'SYNCED'
        state[:history] << 'SYNCED'
        TestHelpers.assert(retry_snapshot[:ok], "retry snapshot failed: #{retry_snapshot.inspect}")
        TestHelpers.assert(retry_snapshot[:manifest_valid], 'retry manifest invalid')
        manifest = JSON.parse(File.read(File.join(sidecar_root, 'manifest.json'), encoding: 'UTF-8'))
        TestHelpers.assert_equal(3, manifest['revision'], 'manifest revision mismatch')
        TestHelpers.assert_equal(retry_snapshot[:content_hash], manifest['content_hash'], 'manifest hash mismatch')
        { retry_result: retry_snapshot, manifest: manifest, sync_history: state[:history] }
      end

      TestHelpers.create_check(checks, 'existing destination replacement behavior is recorded') do
        observations[:replace_result] = atomic_write(File.join(sidecar_root, 'replace_probe.json'), "{\"old\":true}\n")
        observations[:replace_overwrite_result] = atomic_write(File.join(sidecar_root, 'replace_probe.json'), "{\"new\":true}\n")
        {
          first: observations[:replace_result],
          overwrite: observations[:replace_overwrite_result],
          content: File.read(File.join(sidecar_root, 'replace_probe.json'), encoding: 'UTF-8')
        }
      end

      TestHelpers.create_check(checks, 'Cyrillic and Unicode path round-trip') do
        cyrillic_dir = File.join(run_dir, 'Кириллица_проект_Її_测试')
        FileUtils.mkdir_p(cyrillic_dir)
        path = File.join(cyrillic_dir, 'manifest.json')
        write_result = atomic_write(path, "{\"name\":\"Кириллица / Українська / 日本語\"}\n")
        parsed_value = write_result[:ok] ? JSON.parse(File.read(path, encoding: 'UTF-8')) : nil
        TestHelpers.assert(write_result[:ok], "Cyrillic path write failed: #{write_result.inspect}")
        TestHelpers.assert_equal('Кириллица / Українська / 日本語', parsed_value['name'], 'Unicode JSON mismatch')
        { path: path, write_result: write_result, parsed: parsed_value }
      end

      TestHelpers.create_check(checks, 'permission error behavior is observed and recorded (platform-dependent)') do
        probe_path = File.join(run_dir, 'readonly_file_probe.json')
        FileUtils.mkdir_p(File.dirname(probe_path))
        File.write(probe_path, "{\"old\":true}\n", encoding: 'UTF-8')
        File.chmod(0o444, probe_path)
        direct_error = nil
        begin
          File.open(probe_path, 'w:UTF-8') { |file| file.write("{\"direct\":true}\n") }
        rescue StandardError => e
          direct_error = "#{e.class}: #{e.message}"
        end
        atomic_replace = atomic_write(probe_path, "{\"replacement\":true}\n")
        final_content = begin
          File.read(probe_path, encoding: 'UTF-8')
        rescue StandardError => e
          "read_error: #{e.class}: #{e.message}"
        end
        File.chmod(0o644, probe_path) rescue nil
        result = {
          probe_path: probe_path,
          platform: RUBY_PLATFORM,
          chmod_readonly_applied: true,
          direct_write_error: direct_error,
          direct_write_blocked: !direct_error.nil?,
          atomic_replace_result: atomic_replace,
          atomic_replace_blocked: !atomic_replace[:ok],
          final_content: final_content,
          note: 'chmod/read-only semantics differ between Windows and POSIX; result is recorded as observed, not assumed.'
        }
        observations[:permission_probe] = result
        TestHelpers.assert(result.key?(:direct_write_blocked) && result.key?(:atomic_replace_blocked), 'permission probe was not recorded')
        result
      ensure
        if defined?(probe_path) && probe_path && File.exist?(probe_path)
          File.chmod(0o644, probe_path) rescue nil
        end
      end

      TestHelpers.create_check(checks, 'file operations remain outside SketchUp Operation and survive model Undo') do
        model = Sketchup.active_model
        before_json = File.binread(File.join(sidecar_root, 'manifest.json'))
        model.start_operation('P05 External Persistence Probe', true)
        model.set_attribute('ElectroProPrototypeP05', 'probe', 'inside_operation')
        model.commit_operation
        after_commit_probe = model.get_attribute('ElectroProPrototypeP05', 'probe')
        # Sidecar write is intentionally performed outside any SketchUp operation.
        after_model_op = atomic_write(File.join(sidecar_root, 'sidecar_after_op.json'), "{\"probe\":\"after_operation\"}\n")
        undo_result = TestHelpers.undo
        after_undo_probe = model.get_attribute('ElectroProPrototypeP05', 'probe')
        after_json = File.binread(File.join(sidecar_root, 'manifest.json'))
        TestHelpers.assert(undo_result[:ok], "Undo call failed: #{undo_result.inspect}")
        TestHelpers.assert_equal('inside_operation', after_commit_probe, 'model attribute operation did not commit')
        TestHelpers.assert(after_undo_probe.nil?, "Undo did not revert model attribute: #{after_undo_probe.inspect}")
        TestHelpers.assert(before_json == after_json, 'model Undo modified sidecar manifest')
        {
          undo_result: undo_result,
          sidecar_write: after_model_op,
          model_attribute_after_commit: after_commit_probe,
          model_attribute_after_undo: after_undo_probe,
          manifest_preserved: before_json == after_json
        }
      end

      TestHelpers.create_check(checks, 'sync state snapshot can be read after simulated restart') do
        state_path = File.join(sidecar_root, 'sync_state_probe.json')
        state_content = JSON.pretty_generate(state: state[:sync_state], history: state[:history], revision: 3)
        write_result = atomic_write(state_path, state_content)
        reloaded = JSON.parse(File.read(state_path, encoding: 'UTF-8'))
        TestHelpers.assert(write_result[:ok], 'sync state write failed')
        TestHelpers.assert_equal('SYNCED', reloaded['state'], 'sync state not restored')
        reloaded
      end

      data = {
        model_path: model.path,
        sidecar_root: sidecar_root,
        observations: observations,
        sync_state_history: state[:history],
        measurements: measurements,
        notes: [
          'UNC/network path on Windows requires ELECTROPRO_P05_UNC_PATH and manual environment-specific test.',
          'Full SketchUp process restart persistence is verified manually according to README.',
          'Simulated failure is injected before rename after temp validation.'
        ]
      }
      summary = ResultHelpers.write_run_result('P-05_persistence', run_dir, checks, data)
      ResultHelpers.output("P-05 persistence results written to #{run_dir}")
      summary
    rescue StandardError => e
      checks ||= []
      fatal_data = defined?(data) && data.is_a?(Hash) ? data : {}
      fatal_data[:observations] ||= defined?(observations) ? observations : {}
      ResultHelpers.record_fatal_error(checks, fatal_data, e)
      if defined?(run_dir) && run_dir
        ResultHelpers.write_run_result('P-05_persistence', run_dir, checks, fatal_data)
      end
      ResultHelpers.output("P-05 persistence aborted with fatal error: #{e.class}: #{e.message}; result.json written")
      nil
    end

    def build_records(count)
      Array.new(count) do |index|
        {
          entity_uuid: format('p05-%06d', index),
          name: "Проект #{index} / Project #{index}",
          values: [index, index * 0.001],
          nested: { index: index, tags: ['a', 'б'] }
        }
      end
    end

    def canonical_json(value)
      case value
      when Hash
        pairs = value.map { |key, item| [key.to_s, item] }.sort_by { |key, _item| key }
        '{' + pairs.map { |key, item| "#{JSON.generate(key)}:#{canonical_json(item)}" }.join(',') + '}'
      when Array
        '[' + value.map { |item| canonical_json(item) }.join(',') + ']'
      when Float
        return 'null' if value.nan? || value.infinite?

        JSON.generate(value == 0.0 ? 0.0 : value)
      else
        JSON.generate(value)
      end
    end

    def sha256(text)
      Digest::SHA256.hexdigest(text)
    end

    def sidecar_root_for(model)
      model_path = model.path.to_s
      return nil if model_path.empty?

      File.join(File.dirname(model_path), '.electropro')
    end

    def atomic_write(path, content, fail_before_rename: false)
      require 'fileutils'
      dir = File.dirname(path)
      FileUtils.mkdir_p(dir)
      temp = File.join(dir, ".#{File.basename(path)}.tmp-#{TestHelpers.uuid}")
      File.open(temp, 'w:UTF-8') { |file| file.write(content) }
      if path.end_with?('.json')
        JSON.parse(File.read(temp, encoding: 'UTF-8'))
      end
      raise IOError, 'simulated failure before rename' if fail_before_rename

      File.rename(temp, path)
      { ok: true, path: path, temp_exists: false }
    rescue StandardError => e
      FileUtils.rm_f(temp) if temp && File.exist?(temp)
      { ok: false, error: "#{e.class}: #{e.message}", path: path, target_exists: File.exist?(path) }
    end

    def write_snapshot(sidecar_root, revision, records, state, fail_before_rename: false)
      data_dir = File.join(sidecar_root, 'data')
      FileUtils.mkdir_p(data_dir)
      content_json = canonical_json(records)
      content_hash = sha256(content_json)
      data_file_name = "records_r#{revision}.json"
      data_path = File.join(data_dir, data_file_name)
      data_existed_before = File.exist?(data_path)
      data_write = atomic_write(data_path, JSON.generate(records))
      return { ok: false, stage: 'data', data_write: data_write, content_hash: content_hash } unless data_write[:ok]

      manifest = {
        project_uuid: PROJECT_UUID,
        schema_version: 1,
        revision: revision,
        content_hash: content_hash,
        timestamp: Time.now.utc.iso8601,
        files: [
          {
            path: "data/#{data_file_name}",
            count: records.length,
            sha256: sha256(File.binread(data_path))
          }
        ]
      }
      manifest_path = File.join(sidecar_root, 'manifest.json')
      manifest_write = atomic_write(manifest_path, "#{JSON.pretty_generate(manifest)}\n", fail_before_rename: fail_before_rename)
      cleanup = nil
      if !manifest_write[:ok] && !data_existed_before && File.file?(data_path)
        begin
          File.delete(data_path)
          cleanup = { removed: true, path: data_path }
        rescue StandardError => e
          cleanup = { removed: false, path: data_path, error: "#{e.class}: #{e.message}" }
        end
      end
      {
        ok: manifest_write[:ok],
        stage: manifest_write[:ok] ? 'complete' : 'manifest',
        data_write: data_write,
        manifest_write: manifest_write,
        cleanup_on_failure: cleanup,
        cleanup: cleanup,
        manifest_valid: manifest_write[:ok] && File.file?(manifest_path),
        file_valid: manifest_write[:ok] && File.file?(data_path),
        revision: revision,
        content_hash: content_hash
      }
    rescue StandardError => e
      { ok: false, error: "#{e.class}: #{e.message}", revision: revision, content_hash: nil }
    end
  end
end

unless ENV['ELECTROPRO_PROTO_NO_AUTORUN'] == '1'
  ElectroProPrototype::P05Persistence.run
end
