# frozen_string_literal: true

require_relative '../shared/test_helpers'
require_relative '../shared/result_helpers'

module ElectroProPrototype
  module P04ScanDuplicates
    DICT_NAME = 'ElectroProPrototypeP04'

    module_function

    def run
      TestHelpers.assert_sketchup!
      model = Sketchup.active_model
      run_dir = ResultHelpers.create_run_directory('P-04_identity')
      observed = collect(model.entities, [], [])
      duplicates = observed.group_by { |item| item[:entity_uuid] }.select { |_uuid, items| items.length > 1 }.map do |uuid, items|
        { entity_uuid: uuid, count: items.length, paths: items.map { |item| item[:path] } }
      end
      result = {
        model_path: model.path,
        entity_count: observed.length,
        duplicate_count: duplicates.length,
        duplicates: duplicates,
        collected_at_utc: Time.now.utc.iso8601
      }
      path = ResultHelpers.write_json(File.join(run_dir, 'scan_duplicates.json'), result)
      ResultHelpers.output("P-04 duplicate scan written to #{path}")
      result
    end

    def collect(entities, path, results)
      entities.each do |entity|
        uuid = begin
          entity.get_attribute(DICT_NAME, 'entity_uuid', nil)
        rescue StandardError
          nil
        end
        results << { entity_uuid: uuid, path: path + [safe_persistent_id(entity)] } if uuid
        collect(entity.entities, path + [safe_persistent_id(entity)], results) if entity.respond_to?(:entities)
      end
      results
    end

    def safe_persistent_id(entity)
      entity.respond_to?(:persistent_id) ? entity.persistent_id : nil
    rescue StandardError
      nil
    end
  end
end

unless ENV['ELECTROPRO_PROTO_NO_AUTORUN'] == '1'
  ElectroProPrototype::P04ScanDuplicates.run
end
