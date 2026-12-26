# frozen_string_literal: true

require_relative '../shared/test_helpers'
require_relative '../shared/result_helpers'

module ElectroProPrototype
  module P09ScanDuplicates
    DICT_NAME = 'ElectroProPrototypeP09'
    ROOT_NAME = 'ElectroPro_Root'

    module_function

    def run
      TestHelpers.assert_sketchup!
      model = Sketchup.active_model
      root = model.entities.grep(Sketchup::Group).find { |group| group.name == ROOT_NAME }
      run_dir = ResultHelpers.create_run_directory('P-09_components')
      unless root
        result = { error: "Root group #{ROOT_NAME} not found", model_path: model.path }
        path = ResultHelpers.write_json(File.join(run_dir, 'manual_copy_paste_scan.json'), result)
        ResultHelpers.output("P-09 duplicate scan written to #{path}")
        return result
      end

      instances = collect_instances(root)
      grouped = instances.group_by { |instance| instance.get_attribute(DICT_NAME, 'entity_uuid') }
      duplicates = grouped.select { |uuid, items| uuid && items.length > 1 }.map do |uuid, items|
        {
          entity_uuid: uuid,
          count: items.length,
          locations: items.map do |item|
            {
              definition_name: item.definition.name,
              persistent_id: safe_persistent_id(item),
              catalog_snapshot: item.get_attribute(DICT_NAME, 'catalog_version_snapshot')
            }
          end
        }
      end
      result = {
        model_path: model.path,
        instance_count: instances.length,
        unique_uuid_count: grouped.keys.compact.uniq.length,
        duplicate_group_count: duplicates.length,
        duplicates: duplicates,
        collected_at_utc: Time.now.utc.iso8601
      }
      path = ResultHelpers.write_json(File.join(run_dir, 'manual_copy_paste_scan.json'), result)
      ResultHelpers.output("P-09 duplicate scan written to #{path}")
      result
    end

    def collect_instances(entity)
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

    def safe_persistent_id(entity)
      entity.respond_to?(:persistent_id) ? entity.persistent_id : nil
    rescue StandardError
      nil
    end
  end
end

unless ENV['ELECTROPRO_PROTO_NO_AUTORUN'] == '1'
  ElectroProPrototype::P09ScanDuplicates.run
end
