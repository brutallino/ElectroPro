# frozen_string_literal: true

require 'json'
require_relative '../shared/test_helpers'
require_relative '../shared/benchmark_helpers'
require_relative '../shared/result_helpers'

module ElectroProPrototype
  module P02Storage
    DICT_TYPES = 'ElectroProPrototypeP02Types'
    DICT_RECORDS_PREFIX = 'ElectroProPrototypeP02Records'
    DICT_LARGE = 'ElectroProPrototypeP02LargeStrings'
    SET_SIZES = [100, 1000, 10_000].freeze
    BASE_CHUNK_SIZE = 500
    CHUNK_COMPARISON_SIZE = 1000
    CHUNK_COMPARISON_SIZES = [100, 1000].freeze
    LARGE_STRING_BYTES = [100 * 1024, 1024 * 1024, 5 * 1024 * 1024].freeze
    TYPE_KEYS = %w[int_value float_value bool_true bool_false ascii_string unicode_string empty_string empty_array empty_hash nested_hash nil_probe].freeze

    module_function

    def run
      TestHelpers.assert_sketchup!
      model = TestHelpers.assert_blank_model!
      run_dir = ResultHelpers.create_run_directory('P-02_storage')
      checks = []
      measurements = {}
      type_errors = {}
      records_by_dataset = {}

      write_types(model, type_errors)
      write_large_strings(model, measurements)
      SET_SIZES.each do |count|
        key = "#{count}_chunks_#{BASE_CHUNK_SIZE}"
        dict_name = "#{DICT_RECORDS_PREFIX}_#{key}"
        records = build_records(count)
        records_by_dataset[key] = {
          count: count,
          chunk_size: BASE_CHUNK_SIZE,
          dict_name: dict_name,
          checksum: checksum_records(records)
        }
        measurements[key] = write_chunked_records(model, dict_name, records, BASE_CHUNK_SIZE)
      end
      CHUNK_COMPARISON_SIZES.each do |chunk_size|
        key = "#{CHUNK_COMPARISON_SIZE}_compare_chunks_#{chunk_size}"
        dict_name = "#{DICT_RECORDS_PREFIX}_#{key}"
        records = build_records(CHUNK_COMPARISON_SIZE)
        records_by_dataset[key] = {
          count: CHUNK_COMPARISON_SIZE,
          chunk_size: chunk_size,
          dict_name: dict_name,
          checksum: checksum_records(records)
        }
        measurements[key] = write_chunked_records(model, dict_name, records, chunk_size)
      end

      skp_path = File.join(run_dir, 'P-02_storage_test.skp')
      TestHelpers.assert_safe_output_path!(skp_path, run_dir)
      save_details = TestHelpers.save_model_file(model, skp_path)
      measurements[:save] = save_details

      TestHelpers.create_check(checks, 'model saved to new test file') do
        TestHelpers.assert(save_details[:saved], "model.save failed: #{save_details.inspect}")
        TestHelpers.assert(save_details[:exists], 'model.save did not create a test SKP')
        TestHelpers.assert(save_details[:non_empty], 'model.save created an empty (0-byte) test SKP')
        { seconds: save_details[:seconds], bytes: save_details[:bytes] }
      end

      open_seconds, reopened_model = BenchmarkHelpers.measure_seconds do
        TestHelpers.reopen_model(skp_path, close_model: model)
      end
      measurements[:open] = { seconds: open_seconds, diagnostics: TestHelpers.last_reopen_info }
      model = reopened_model

      TestHelpers.create_check(checks, 'types and Unicode round-trip after reopen') do
        read_types(model, type_errors).merge(write_errors: type_errors)
      end
      TestHelpers.create_check(checks, 'large strings round-trip after reopen') do
        verify_large_strings(model, measurements[:large_strings])
      end

      records_by_dataset.each do |key, expected|
        TestHelpers.create_check(checks, "records round-trip #{key}") do
          read_seconds, actual = BenchmarkHelpers.measure_seconds do
            read_chunked_records(model, expected[:dict_name], expected[:count])
          end
          measurements[key][:read_seconds] = read_seconds
          actual_checksum = checksum_records(actual)
          TestHelpers.assert_equal(expected[:count], actual.length, 'record count mismatch')
          TestHelpers.assert_equal(expected[:checksum], actual_checksum, 'record content mismatch')
          { count: actual.length, checksum: actual_checksum, read_seconds: read_seconds }
        end
      end

      data = {
        dictionary_names: [DICT_TYPES, DICT_LARGE] + records_by_dataset.values.map { |item| item[:dict_name] },
        dataset_sizes: SET_SIZES,
        base_chunk_size: BASE_CHUNK_SIZE,
        chunk_comparison: { size: CHUNK_COMPARISON_SIZE, chunk_sizes: CHUNK_COMPARISON_SIZES },
        type_errors: type_errors,
        measurements: measurements,
        notes: [
          '10,000 records is a test point, not an asserted universal limit.',
          'Float precision, nil behaviour and nested attribute types are recorded as observed API behavior.'
        ]
      }
      summary = ResultHelpers.write_run_result('P-02_storage', run_dir, checks, data)
      ResultHelpers.output("P-02 storage results written to #{run_dir}")
      summary
    rescue StandardError => e
      checks ||= []
      fatal_data = defined?(data) && data.is_a?(Hash) ? data : {}
      fatal_data[:measurements] ||= measurements if defined?(measurements) && measurements.is_a?(Hash)
      ResultHelpers.record_fatal_error(checks, fatal_data, e)
      if defined?(run_dir) && run_dir
        ResultHelpers.write_run_result('P-02_storage', run_dir, checks, fatal_data)
      end
      ResultHelpers.output("P-02 storage aborted with fatal error: #{e.class}: #{e.message}; result.json written")
      nil
    end

    def write_types(model, errors)
      dict = model.attribute_dictionary(DICT_TYPES, true)
      values = {
        'int_value' => 42,
        'float_value' => 1234.567,
        'bool_true' => true,
        'bool_false' => false,
        'ascii_string' => 'ASCII test string',
        'unicode_string' => 'Кириллица / Українська / 日本語 / emoji: ✓',
        'empty_string' => '',
        'empty_array' => [],
        'empty_hash' => {},
        'nested_hash' => { 'a' => 1, 'b' => ['x', 2, { 'c' => 3.25 }] }
      }
      values.each do |key, value|
        begin
          dict[key] = value
          if value.is_a?(Hash) && dict[key].nil?
            errors[key] = "unsupported value type #{value.class}: assignment did not persist (read back nil)"
          end
        rescue StandardError => e
          errors[key] = "#{e.class}: #{e.message}"
        end
      end
      begin
        dict['nil_probe'] = nil
        if dict.respond_to?(:keys) && !dict.keys.include?('nil_probe')
          errors['nil_probe'] = 'nil value is not persisted as an attribute key (observed read-back absent)'
        end
      rescue StandardError => e
        errors['nil_probe'] = "#{e.class}: #{e.message}"
      end
    end

    def read_types(model, write_errors)
      dict = model.attribute_dictionary(DICT_TYPES, false)
      TestHelpers.assert(dict, 'type dictionary missing after reopen')
      expected = {
        'int_value' => 42,
        'float_value' => 1234.567,
        'bool_true' => true,
        'bool_false' => false,
        'ascii_string' => 'ASCII test string',
        'unicode_string' => 'Кириллица / Українська / 日本語 / emoji: ✓',
        'empty_string' => '',
        'empty_array' => [],
        'empty_hash' => {},
        'nested_hash' => { 'a' => 1, 'b' => ['x', 2, { 'c' => 3.25 }] }
      }
      observed = {}
      mismatches = {}
      expected.each do |key, expected_value|
        next if write_errors.key?(key)

        actual = dict[key]
        observed[key] = actual
        mismatches[key] = { expected: expected_value, actual: actual } unless equal_values?(expected_value, actual)
      end
      TestHelpers.assert(mismatches.empty?, "type round-trip mismatches: #{mismatches.inspect}")
      observed['nil_probe'] = dict['nil_probe'] if dict.respond_to?(:keys) && dict.keys.include?('nil_probe')
      observed
    end

    def equal_values?(expected, actual)
      if expected.is_a?(Float) || actual.is_a?(Float)
        expected.to_f == actual.to_f
      else
        expected == actual
      end
    end

    def write_large_strings(model, measurements)
      dict = model.attribute_dictionary(DICT_LARGE, true)
      measurements[:large_strings] = {}
      LARGE_STRING_BYTES.each do |bytes|
        key = "large_#{bytes}"
        content = if bytes >= 4
                    'Ж' * (bytes / 2)
                  else
                    'A' * bytes
                  end
        begin
          seconds, = BenchmarkHelpers.measure_seconds { dict[key] = content }
          measurements[:large_strings][key] = {
            requested_bytes: bytes,
            actual_bytes: content.bytesize,
            write_seconds: seconds,
            error: nil
          }
        rescue StandardError => e
          measurements[:large_strings][key] = {
            requested_bytes: bytes,
            error: "#{e.class}: #{e.message}"
          }
        end
      end
    end

    def verify_large_strings(model, write_measurements = nil)
      dict = model.attribute_dictionary(DICT_LARGE, false)
      TestHelpers.assert(dict, 'large string dictionary missing after reopen')
      result = {}
      skipped = []
      LARGE_STRING_BYTES.each do |bytes|
        key = "large_#{bytes}"
        write_info = write_measurements.is_a?(Hash) ? write_measurements[key] : nil
        if write_info.is_a?(Hash) && write_info[:error]
          skipped << { key: key, write_error: write_info[:error] }
          next
        end
        expected = bytes >= 4 ? 'Ж' * (bytes / 2) : 'A' * bytes
        actual = dict[key]
        result[key] = {
          expected_bytes: expected.bytesize,
          actual_bytes: actual ? actual.bytesize : nil,
          present: !actual.nil?
        }
        TestHelpers.assert_equal(expected, actual, "large string mismatch for #{key}")
      end
      { observed: result, skipped_due_to_write_error: skipped, write_errors: write_measurements }
    end

    def build_records(count)
      Array.new(count) do |index|
        {
          entity_uuid: format('p02-%06d', index),
          entity_type: 'prototype_record',
          name: "Запись #{index} / Запис #{index} / Record #{index}",
          values: [index, index * 0.001, true, false],
          nested: { group: index % 7, tags: ['a', 'б', 'в'], note: 'x' * 620 }
        }
      end
    end

    def checksum_records(records)
      require 'digest'
      canonical = JSON.generate(records)
      Digest::SHA256.hexdigest(canonical)
    end

    def write_chunked_records(model, dict_name, records, chunk_size)
      dict = model.attribute_dictionary(dict_name, true)
      chunks = records.each_slice(chunk_size).to_a
      write_seconds, = BenchmarkHelpers.measure_seconds do
        chunks.each_with_index do |chunk, index|
          dict[format('chunk_%05d', index)] = JSON.generate(chunk)
        end
      end
      {
        record_count: records.length,
        chunk_count: chunks.length,
        chunk_size: chunk_size,
        write_seconds: write_seconds,
        read_seconds: nil
      }
    end

    def read_chunked_records(model, dict_name, expected_count)
      dict = model.attribute_dictionary(dict_name, false)
      TestHelpers.assert(dict, "record dictionary missing after reopen: #{dict_name}")
      keys = if dict.respond_to?(:keys)
               dict.keys.grep(/\Achunk_\d+\z/).sort
             else
               Array.new((expected_count.to_f / BASE_CHUNK_SIZE).ceil) { |i| format('chunk_%05d', i) }
             end
      records = []
      keys.each do |key|
        raw = dict[key]
        TestHelpers.assert(raw.is_a?(String), "chunk #{key} is not a string after reopen")
        parsed = JSON.parse(raw)
        TestHelpers.assert(parsed.is_a?(Array), "chunk #{key} is not a JSON array")
        records.concat(parsed)
      end
      records
    end
  end
end

unless ENV['ELECTROPRO_PROTO_NO_AUTORUN'] == '1'
  ElectroProPrototype::P02Storage.run
end
