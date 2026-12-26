# frozen_string_literal: true

require 'digest'
require 'json'
require_relative '../shared/test_helpers'
require_relative '../shared/benchmark_helpers'
require_relative '../shared/result_helpers'

module ElectroProPrototype
  module P10Performance
    DICT_NAME = 'ElectroProPrototypeP10'
    ROOT_NAME = 'ElectroPro_Root'
    CHUNK_SIZE = 500
    DATASETS = [
      { id: 'small_house', devices: 100, segments: 300 },
      { id: 'large_house', devices: 1000, segments: 3000 },
      { id: 'small_commercial', devices: 5000, segments: 15_000 }
    ].freeze
    REPEATS = [(ENV['ELECTROPRO_P10_REPEATS'] || 2).to_i, 1].max

    module_function

    def run
      TestHelpers.assert_sketchup!
      model = TestHelpers.assert_blank_model!
      run_dir = ResultHelpers.create_run_directory('P-10_performance')
      checks = []
      dataset_results = []
      selected_ids = ENV['ELECTROPRO_P10_DATASETS'].to_s.split(',').map(&:strip).reject(&:empty?)
      datasets = if selected_ids.empty?
                   DATASETS
                 else
                   DATASETS.select { |item| selected_ids.include?(item[:id]) }
                 end

      datasets.each_with_index do |dataset, dataset_index|
        model = Sketchup.active_model
        if model.nil?
          Sketchup.file_new if Sketchup.respond_to?(:file_new)
          model = Sketchup.active_model
        end
        TestHelpers.assert(model, 'No active SketchUp model available for P-10 dataset')
        reset_working_model!(model) unless dataset_index.zero?
        result = run_dataset(model, dataset, run_dir, checks)
        dataset_results << result
        GC.start if defined?(GC)
      end

      data = {
        datasets_requested: datasets.map { |item| item[:id] },
        datasets_executed: dataset_results.map { |item| item[:dataset] },
        repeats: REPEATS,
        chunk_size: CHUNK_SIZE,
        dataset_results: dataset_results,
        budgets: {
          status: 'No release budgets are approved by this prototype automatically.',
          proposal_required_from_architect: true,
          numeric_budgets: nil
        },
        notes: [
          'All datasets run in the same temporary test model, cleared and purged between datasets.',
          'AttributeDictionary benchmark uses chunked JSON records stored on the ElectroPro_Root group.',
          'Every dataset is saved and reopened in a new evidence directory; existing files are never overwritten.',
          'Release budgets must be approved by the architect after Windows and macOS measurements.'
        ]
      }
      summary = ResultHelpers.write_run_result('P-10_performance', run_dir, checks, data)
      ResultHelpers.output("P-10 performance results written to #{run_dir}")
      summary
    rescue StandardError => e
      checks ||= []
      fatal_data = defined?(data) && data.is_a?(Hash) ? data : {}
      fatal_data[:dataset_results] ||= defined?(dataset_results) ? dataset_results : []
      ResultHelpers.record_fatal_error(checks, fatal_data, e)
      if defined?(run_dir) && run_dir
        ResultHelpers.write_run_result('P-10_performance', run_dir, checks, fatal_data)
      end
      ResultHelpers.output("P-10 performance aborted with fatal error: #{e.class}: #{e.message}; result.json written")
      nil
    end

    def run_dataset(model, dataset, run_dir, checks)
      id = dataset[:id]
      devices_count = dataset[:devices]
      segments_count = dataset[:segments]
      total_records = devices_count + segments_count
      measurement = {
        dataset: id,
        expected: { devices: devices_count, segments: segments_count, total_records: total_records },
        repeats: []
      }

      records = build_records(id, total_records)
      device_uuids = records.first(devices_count).map { |record| record['entity_uuid'] }
      segment_uuids = records.last(segments_count).map { |record| record['entity_uuid'] }

      root = nil
      build_seconds, = BenchmarkHelpers.measure_seconds do
        model.start_operation("P10 build #{id}", true)
        root = build_dataset_geometry(model, id, devices_count, segments_count, device_uuids, segment_uuids)
        model.commit_operation
      end
      measurement[:geometry_build] = {
        seconds: build_seconds,
        entity_count: count_entities(root)
      }

      TestHelpers.create_check(checks, "P10 #{id}: geometry counts match dataset") do
        devices_group = find_subgroup(root, 'Devices')
        routes_group = find_subgroup(root, 'Cable_Routes')
        actual_devices = collect_component_instances(devices_group).length
        actual_segments = routes_group ? routes_group.entities.grep(Sketchup::Edge).length : 0
        TestHelpers.assert_equal(devices_count, actual_devices, "#{id} device count mismatch")
        TestHelpers.assert_equal(segments_count, actual_segments, "#{id} segment count mismatch")
        { devices: actual_devices, segments: actual_segments }
      end

      rebuild_seconds, = BenchmarkHelpers.measure_seconds do
        model.start_operation("P10 rebuild routes #{id}", true)
        rebuild_route_geometry(root, segments_count, segment_uuids)
        model.commit_operation
      end
      measurement[:route_rebuild] = {
        seconds: rebuild_seconds,
        segment_count: segments_count
      }

      json_text = nil
      generate_seconds, = BenchmarkHelpers.measure_seconds { json_text = JSON.generate(records) }
      hash_seconds, content_hash = BenchmarkHelpers.measure_seconds { Digest::SHA256.hexdigest(json_text) }
      measurement[:json_generation] = {
        records: total_records,
        bytes: json_text.bytesize,
        generate_seconds: generate_seconds,
        sha256_seconds: hash_seconds,
        content_hash: content_hash
      }

      chunks = records.each_slice(CHUNK_SIZE).to_a
      dict = root.attribute_dictionary(DICT_NAME, true)
      dict['chunk_size'] = CHUNK_SIZE
      dict['record_count'] = total_records
      dict['content_hash'] = content_hash
      write_attr_seconds, = BenchmarkHelpers.measure_seconds do
        chunks.each_with_index do |chunk, index|
          dict[format('chunk_%05d', index)] = JSON.generate(chunk)
        end
      end
      measurement[:attribute_write] = {
        records: total_records,
        chunks: chunks.length,
        seconds: write_attr_seconds,
        dictionary_size: dict.length
      }

      REPEATS.times do |repeat_index|
        repeat_result = run_repeat(model, dataset, run_dir, repeat_index, records, total_records, content_hash, device_uuids, segment_uuids, checks)
        measurement[:repeats] << repeat_result
        model = Sketchup.active_model
      end

      measurement[:variation_percent] = compute_variations(measurement[:repeats])
      measurement[:process_usage] = BenchmarkHelpers.process_usage
      measurement
    rescue StandardError => e
      message = "#{e.class}: #{e.message}"
      measurement ||= { dataset: dataset[:id] }
      measurement[:fatal_error] = {
        class: e.class.name,
        message: e.message,
        backtrace: (e.backtrace || []).first(12)
      }
      checks << {
        name: "P10 #{dataset[:id]}: dataset aborted",
        passed: false,
        started_at: Time.now.utc.iso8601,
        error: message,
        backtrace: (e.backtrace || []).first(8)
      }
      measurement
    end

    def run_repeat(model, dataset, run_dir, repeat_index, records, total_records, expected_hash, device_uuids, segment_uuids, checks)
      id = dataset[:id]
      devices_count = dataset[:devices]
      segments_count = dataset[:segments]
      repeat = { repeat_index: repeat_index }

      skp_path = File.join(run_dir, "#{id}_r#{repeat_index + 1}.skp")
      TestHelpers.assert_safe_output_path!(skp_path, run_dir)
      save_details = TestHelpers.save_model_file(model, skp_path)
      repeat[:save] = save_details
      TestHelpers.create_check(checks, "P10 #{id} repeat #{repeat_index + 1}: SKP save") do
        TestHelpers.assert(save_details[:saved], "SKP save failed: #{save_details.inspect}")
        TestHelpers.assert(save_details[:non_empty], "SKP save produced missing/empty file: #{save_details.inspect}")
        repeat[:save]
      end

      open_seconds, reopened = BenchmarkHelpers.measure_seconds do
        TestHelpers.reopen_model(skp_path, close_model: model)
      end
      repeat[:open] = { seconds: open_seconds, diagnostics: TestHelpers.last_reopen_info }
      model = reopened
      root = find_root(model)
      TestHelpers.assert(root, 'ElectroPro_Root missing after reopen')

      TestHelpers.create_check(checks, "P10 #{id} repeat #{repeat_index + 1}: geometry and UUID validation after reopen") do
        validation_seconds, validation = BenchmarkHelpers.measure_seconds do
          validate_dataset(root, devices_count, segments_count, device_uuids, segment_uuids)
        end
        repeat[:validation] = validation.merge(seconds: validation_seconds)
        TestHelpers.assert(validation[:counts_ok], 'entity counts changed after reopen')
        TestHelpers.assert_equal(0, validation[:missing_uuid_count], 'missing entity UUIDs')
        TestHelpers.assert_equal(0, validation[:duplicate_uuid_count], 'duplicate entity UUIDs')
        repeat[:validation]
      end

      TestHelpers.create_check(checks, "P10 #{id} repeat #{repeat_index + 1}: AttributeDictionary read/parse round-trip") do
        dict = root.attribute_dictionary(DICT_NAME, false)
        TestHelpers.assert(dict, 'performance attribute dictionary missing')
        read_seconds, read_result = BenchmarkHelpers.measure_seconds do
          read_and_parse_chunks(dict)
        end
        hash_matches = read_result[:content_hash] == expected_hash && read_result[:record_count] == total_records
        repeat[:attribute_read] = {
          seconds: read_seconds,
          chunks: read_result[:chunks],
          record_count: read_result[:record_count],
          parsed_hash: read_result[:content_hash],
          hash_matches: hash_matches
        }
        TestHelpers.assert(hash_matches, 'AttributeDictionary round-trip hash mismatch')
        repeat[:attribute_read]
      end

      export_path = File.join(run_dir, "#{id}_r#{repeat_index + 1}_export.json")
      TestHelpers.assert_safe_output_path!(export_path, run_dir)
      TestHelpers.create_check(checks, "P10 #{id} repeat #{repeat_index + 1}: JSON export/import") do
        generate_seconds, json_text = BenchmarkHelpers.measure_seconds { JSON.generate(records) }
        write_seconds, = BenchmarkHelpers.measure_seconds { File.write(export_path, json_text, encoding: 'UTF-8') }
        read_text_seconds, raw = BenchmarkHelpers.measure_seconds { File.read(export_path, encoding: 'UTF-8') }
        parse_seconds, parsed = BenchmarkHelpers.measure_seconds { JSON.parse(raw) }
        hash = Digest::SHA256.hexdigest(JSON.generate(parsed))
        repeat[:json_export_import] = {
          export_generate_seconds: generate_seconds,
          export_write_seconds: write_seconds,
          import_read_seconds: read_text_seconds,
          import_parse_seconds: parse_seconds,
          bytes: File.size(export_path),
          record_count: parsed.length,
          hash_matches: hash == expected_hash
        }
        TestHelpers.assert_equal(total_records, parsed.length, 'JSON import record count mismatch')
        TestHelpers.assert(hash == expected_hash, 'JSON import hash mismatch')
        repeat[:json_export_import]
      end

      repeat
    end

    def build_records(dataset_id, count)
      Array.new(count) do |index|
        {
          'entity_uuid' => format('p10-%s-%06d', dataset_id, index),
          'entity_type' => 'synthetic_performance_record',
          'name' => "Объект #{index} / Об'єкт #{index} / Object #{index}",
          'values' => [index, index * 0.001],
          'nested' => { 'group' => index % 13, 'tags' => ['a', 'б', 'в'], 'note' => 'x' * 320 }
        }
      end
    end

    def build_dataset_geometry(model, id, devices_count, segments_count, device_uuids, segment_uuids)
      root = model.entities.add_group
      root.name = ROOT_NAME
      root.set_attribute(DICT_NAME, 'marker', 'electropro_root')
      root.set_attribute(DICT_NAME, 'root_version', 1)
      root.set_attribute(DICT_NAME, 'dataset', id)
      devices = root.entities.add_group
      devices.name = 'Devices'
      routes = root.entities.add_group
      routes.name = 'Cable_Routes'

      definition = model.definitions.add("P10_Device_#{id}")
      definition.entities.add_line([0, 0, 0], [20.mm, 0, 0])
      definition.entities.add_line([20.mm, 0, 0], [20.mm, 20.mm, 0])

      devices_count.times do |index|
        x = (index % 80) * 25.mm
        y = (index / 80) * 25.mm
        instance = devices.entities.add_instance(definition, Geom::Transformation.translation([x, y, 0]))
        instance.set_attribute(DICT_NAME, 'entity_uuid', device_uuids[index])
        instance.set_attribute(DICT_NAME, 'entity_type', 'component_instance')
      end

      segments_count.times do |index|
        edge = create_route_edge(routes, index, segment_uuids[index])
        edge.set_attribute(DICT_NAME, 'entity_type', 'segment')
      end
      root
    end

    def create_route_edge(routes, index, uuid)
      y = index * 15.mm
      edge = routes.entities.add_line([0, y, 0], [120.mm, y, 0])
      edge.set_attribute(DICT_NAME, 'entity_uuid', uuid)
      edge
    end

    def rebuild_route_geometry(root, segments_count, segment_uuids)
      routes = find_subgroup(root, 'Cable_Routes')
      routes.entities.clear!
      segments_count.times do |index|
        create_route_edge(routes, index, segment_uuids[index])
      end
    end

    def validate_dataset(root, devices_count, segments_count, device_uuids, segment_uuids)
      devices_group = find_subgroup(root, 'Devices')
      routes_group = find_subgroup(root, 'Cable_Routes')
      device_instances = collect_component_instances(devices_group)
      edges = routes_group ? routes_group.entities.grep(Sketchup::Edge) : []
      expected = {}
      device_uuids.each { |uuid| expected[uuid] = 'device' }
      segment_uuids.each { |uuid| expected[uuid] = 'segment' }
      observed = Hash.new(0)
      missing_uuid = 0
      device_instances.each do |instance|
        uuid = instance.get_attribute(DICT_NAME, 'entity_uuid')
        missing_uuid += 1 if uuid.nil? || uuid.empty?
        observed[uuid] += 1 if uuid
      end
      edges.each do |edge|
        uuid = edge.get_attribute(DICT_NAME, 'entity_uuid')
        missing_uuid += 1 if uuid.nil? || uuid.empty?
        observed[uuid] += 1 if uuid
      end
      duplicates = observed.select { |_uuid, count| count > 1 }
      missing = expected.keys.reject { |uuid| observed.key?(uuid) }
      unexpected = observed.keys.reject { |uuid| expected.key?(uuid) }
      {
        counts_ok: device_instances.length == devices_count && edges.length == segments_count,
        device_count: device_instances.length,
        segment_count: edges.length,
        expected_count: expected.length,
        observed_unique_count: observed.length,
        missing_uuid_count: missing_uuid,
        duplicate_uuid_count: duplicates.length,
        missing_expected_count: missing.length,
        unexpected_uuid_count: unexpected.length
      }
    end

    def read_and_parse_chunks(dict)
      keys = []
      if dict.respond_to?(:keys)
        keys = dict.keys.grep(/\Achunk_\d+\z/).sort
      end
      records = []
      keys.each do |key|
        raw = dict[key]
        records.concat(JSON.parse(raw))
      end
      {
        chunks: keys.length,
        record_count: records.length,
        content_hash: Digest::SHA256.hexdigest(JSON.generate(records))
      }
    end

    def clear_working_model!(model)
      model.start_operation('P10 clear previous dataset', true)
      model.entities.clear!
      model.commit_operation
      if model.definitions.respond_to?(:purge_unused)
        model.definitions.purge_unused
      end
      true
    rescue StandardError
      model.abort_operation rescue nil
      raise
    end

    def reset_working_model!(model)
      clear_working_model!(model)
    end

    def compute_variations(repeats)
      {
        save_seconds: variation_percent(repeats.map { |item| item.dig(:save, :seconds) }),
        open_seconds: variation_percent(repeats.map { |item| item.dig(:open, :seconds) }),
        validation_seconds: variation_percent(repeats.map { |item| item.dig(:validation, :seconds) }),
        attribute_read_seconds: variation_percent(repeats.map { |item| item.dig(:attribute_read, :seconds) }),
        json_export_seconds: variation_percent(repeats.map { |item| item.dig(:json_export_import, :export_generate_seconds) }),
        json_import_parse_seconds: variation_percent(repeats.map { |item| item.dig(:json_export_import, :import_parse_seconds) })
      }
    end

    def variation_percent(values)
      filtered = values.compact.map(&:to_f)
      return nil if filtered.length < 2

      mean = filtered.sum / filtered.length
      return nil if mean <= 0.0

      ((filtered.max - filtered.min) / mean) * 100.0
    end

    def collect_component_instances(entity)
      results = []
      queue = [entity]
      until queue.empty?
        current = queue.shift
        next unless current.respond_to?(:entities)

        current.entities.each do |child|
          results << child if child.is_a?(Sketchup::ComponentInstance)
          queue << child if child.is_a?(Sketchup::Group)
        end
      end
      results
    end

    def find_root(model)
      model.entities.grep(Sketchup::Group).find { |group| group.respond_to?(:name) && group.name == ROOT_NAME }
    end

    def find_subgroup(root, name)
      return nil unless root

      root.entities.grep(Sketchup::Group).find { |group| group.name == name }
    end

    def count_entities(root)
      count = 0
      stack = [root]
      until stack.empty?
        entity = stack.pop
        count += 1
        next unless entity.is_a?(Sketchup::Group)

        entity.entities.each { |child| stack << child }
      end
      count
    end
  end
end

unless ENV['ELECTROPRO_PROTO_NO_AUTORUN'] == '1'
  ElectroProPrototype::P10Performance.run
end
