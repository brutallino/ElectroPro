# frozen_string_literal: true

require 'json'
require_relative '../shared/test_helpers'
require_relative '../shared/benchmark_helpers'
require_relative '../shared/result_helpers'

module ElectroProPrototype
  module P09Components
    DICT_NAME = 'ElectroProPrototypeP09'
    ROOT_NAME = 'ElectroPro_Root'
    DEFINITION_COUNT = 5
    INSTANCE_COUNT = (ENV['ELECTROPRO_P09_INSTANCES'] || 1000).to_i
    NESTED_ASSEMBLY_COUNT = 20
    NESTED_PER_ASSEMBLY = 2
    TOLERANCE_MM = 0.01
    SNAPSHOT_VERSION = 1

    module_function

    def run
      TestHelpers.assert_sketchup!
      model = TestHelpers.assert_blank_model!
      run_dir = ResultHelpers.create_run_directory('P-09_components')
      checks = []
      measurements = {}
      observations = {}

      definitions = nil
      definitions_seconds, = BenchmarkHelpers.measure_seconds do
        definitions = build_definitions(model)
      end
      measurements[:definitions] = { count: definitions.length, seconds: definitions_seconds }

      direct_count = INSTANCE_COUNT - NESTED_ASSEMBLY_COUNT * NESTED_PER_ASSEMBLY
      devices = nil
      root = nil
      nested_expectations = []
      create_seconds, built = BenchmarkHelpers.measure_seconds do
        root, devices, nested_expectations = build_instances(model, definitions, direct_count)
      end
      measurements[:instances] = {
        component_instance_count: INSTANCE_COUNT,
        direct_instances: direct_count,
        nested_assembly_count: NESTED_ASSEMBLY_COUNT,
        nested_instances: NESTED_ASSEMBLY_COUNT * NESTED_PER_ASSEMBLY,
        seconds: create_seconds
      }

      all_instances = collect_component_instances(root)
      uuid_map = all_instances.each_with_object(Hash.new(0)) do |item, counts|
        uuid = item.get_attribute(DICT_NAME, 'entity_uuid')
        counts[uuid] += 1 if uuid
      end

      TestHelpers.create_check(checks, '5 definitions and 1000 component instances are created') do
        TestHelpers.assert_equal(DEFINITION_COUNT, definitions.length, 'definition count mismatch')
        TestHelpers.assert_equal(INSTANCE_COUNT, all_instances.length, 'component instance count mismatch')
        {
          definitions: definitions.map { |definition| definition.name },
          instance_count: all_instances.length,
          unique_uuid_count: uuid_map.keys.compact.length
        }
      end

      TestHelpers.create_check(checks, 'each component instance has a unique UUID and definitions have no project UUID') do
        missing = all_instances.count { |instance| instance.get_attribute(DICT_NAME, 'entity_uuid').to_s.empty? }
        duplicates = uuid_map.select { |_uuid, count| count > 1 }
        definition_uuids = definitions.count do |definition|
          dict = definition.attribute_dictionary(DICT_NAME)
          keys = dict.respond_to?(:keys) ? dict.keys.map(&:to_s) : []
          dict && (keys.include?('entity_uuid') || keys.include?('project_uuid'))
        end
        TestHelpers.assert_equal(0, missing, 'instances missing UUID')
        TestHelpers.assert(duplicates.empty?, "duplicate instance UUIDs: #{duplicates.keys.first(3).inspect}")
        TestHelpers.assert_equal(0, definition_uuids, 'definitions contain project identity attributes')
        {
          instance_count: all_instances.length,
          unique_uuids: uuid_map.length,
          definitions_with_project_uuid: definition_uuids
        }
      end

      TestHelpers.create_check(checks, 'definition/instance separation and catalog snapshot attributes are present') do
        referenced_names = all_instances.map { |instance| instance.definition.name }.uniq.sort
        snapshot_versions = all_instances.map { |instance| instance.get_attribute(DICT_NAME, 'catalog_version_snapshot') }.uniq
        snapshot_names = all_instances.map { |instance| instance.get_attribute(DICT_NAME, 'catalog_name_snapshot') }.uniq
        template_keys = definitions.map { |definition| definition.get_attribute(DICT_NAME, 'template_key') }
        TestHelpers.assert_equal(DEFINITION_COUNT, referenced_names.length, 'not all definitions are referenced')
        TestHelpers.assert_equal([SNAPSHOT_VERSION], snapshot_versions, 'unexpected snapshot versions')
        TestHelpers.assert(snapshot_names.all? { |name| name.is_a?(String) && !name.empty? }, 'missing snapshot names')
        TestHelpers.assert(template_keys.all? { |key| key.is_a?(String) && !key.empty? }, 'missing definition template keys')
        {
          referenced_definition_names: referenced_names,
          snapshot_versions: snapshot_versions,
          snapshot_name_count: snapshot_names.length,
          template_keys: template_keys
        }
      end

      TestHelpers.create_check(checks, 'nested transforms produce expected world coordinates within tolerance') do
        result = verify_nested_transforms(root, nested_expectations)
        TestHelpers.assert(result[:mismatches].empty?, "nested transform mismatches: #{result[:mismatches].first(3).inspect}")
        TestHelpers.assert(result[:max_error_mm] <= TOLERANCE_MM, "nested transform error #{result[:max_error_mm]} mm")
        observations[:nested_initial] = result
        result
      end

      save_path = File.join(run_dir, 'P-09_catalog_components.skp')
      TestHelpers.assert_safe_output_path!(save_path, run_dir)
      save_details = TestHelpers.save_model_file(model, save_path)
      measurements[:initial_save] = save_details
      TestHelpers.create_check(checks, 'model saved to new SKP file') do
        TestHelpers.assert(save_details[:saved], "model.save failed: #{save_details.inspect}")
        TestHelpers.assert(save_details[:non_empty], "model.save produced missing/empty SKP: #{save_details.inspect}")
        measurements[:initial_save]
      end

      open_seconds, reopened_model = BenchmarkHelpers.measure_seconds do
        TestHelpers.reopen_model(save_path, close_model: model)
      end
      measurements[:initial_open] = { seconds: open_seconds, diagnostics: TestHelpers.last_reopen_info }
      model = reopened_model
      root = find_root(model)
      devices = find_subgroup(root, 'Devices') if root

      TestHelpers.create_check(checks, 'instances, UUIDs and definition links survive save/reopen') do
        TestHelpers.assert(root && devices, 'root or Devices group missing after reopen')
        instances = collect_component_instances(root)
        uuids = instances.map { |instance| instance.get_attribute(DICT_NAME, 'entity_uuid') }.compact
        names = instances.map { |instance| instance.definition.name }.uniq.sort
        TestHelpers.assert_equal(INSTANCE_COUNT, instances.length, 'instance count changed after reopen')
        TestHelpers.assert_equal(INSTANCE_COUNT, uuids.uniq.length, 'UUID uniqueness lost after reopen')
        TestHelpers.assert_equal(DEFINITION_COUNT, names.length, 'definition link set changed after reopen')
        { instance_count: instances.length, unique_uuids: uuids.uniq.length, definition_names: names }
      end

      TestHelpers.create_check(checks, 'nested transforms survive save/reopen') do
        result = verify_nested_transforms(root, nested_expectations)
        TestHelpers.assert(result[:mismatches].empty?, 'nested transform mismatch after reopen')
        TestHelpers.assert(result[:max_error_mm] <= TOLERANCE_MM, 'nested transform error after reopen')
        observations[:nested_after_reopen] = result
        result
      end

      TestHelpers.create_check(checks, 'catalog definition mutation does not auto-change instance snapshot attributes') do
        target_definition = model.definitions['P09_Definition_00']
        TestHelpers.assert(target_definition, 'target definition missing')
        sample = collect_component_instances(root).find { |instance| instance.definition == target_definition }
        TestHelpers.assert(sample, 'no instance references target definition')
        before_snapshot_version = sample.get_attribute(DICT_NAME, 'catalog_version_snapshot')
        before_snapshot_name = sample.get_attribute(DICT_NAME, 'catalog_name_snapshot')
        before_geometry_count = target_definition.entities.length
        shared_instances_before = collect_component_instances(root).count { |instance| instance.definition == target_definition }

        # Simulate a catalog definition geometry change in-place, which is how a shared SketchUp Definition behaves.
        target_definition.entities.add_line([0, 0, 0], [0, 0, 50.mm])
        target_definition.set_attribute(DICT_NAME, 'template_version', 2)
        if target_definition.respond_to?(:name=)
          target_definition.name = 'P09_Definition_00_catalog_v2_probe'
        end
        after_snapshot_version = sample.get_attribute(DICT_NAME, 'catalog_version_snapshot')
        after_snapshot_name = sample.get_attribute(DICT_NAME, 'catalog_name_snapshot')
        after_geometry_count = target_definition.entities.length
        shared_instances_after = collect_component_instances(root).count { |instance| instance.definition == target_definition }

        # Explicit command: update snapshot only for one chosen instance.
        model.start_operation('P09 explicit catalog snapshot update', true)
        sample.set_attribute(DICT_NAME, 'catalog_version_snapshot', 2)
        sample.set_attribute(DICT_NAME, 'catalog_name_snapshot', 'Catalog Item 0 v2 explicit')
        model.commit_operation

        snapshot_unchanged_automatically = before_snapshot_version == after_snapshot_version && before_snapshot_name == after_snapshot_name
        TestHelpers.assert(snapshot_unchanged_automatically, 'Instance snapshot changed automatically after definition mutation')
        TestHelpers.assert(after_geometry_count > before_geometry_count, 'Definition geometry mutation was not observed')
        TestHelpers.assert_equal(2, sample.get_attribute(DICT_NAME, 'catalog_version_snapshot'), 'Explicit snapshot update failed')
        observations[:catalog_update_probe] = {
          shared_instances_before: shared_instances_before,
          shared_instances_after: shared_instances_after,
          snapshot_version_before: before_snapshot_version,
          snapshot_version_after_automatic_mutation: after_snapshot_version,
          snapshot_name_before: before_snapshot_name,
          snapshot_name_after_automatic_mutation: after_snapshot_name,
          definition_geometry_count_before: before_geometry_count,
          definition_geometry_count_after: after_geometry_count,
          all_shared_instances_see_mutated_definition_geometry: shared_instances_before == shared_instances_after,
          explicit_command_updated_only_selected_snapshot: sample.get_attribute(DICT_NAME, 'catalog_version_snapshot') == 2
        }
        observations[:catalog_update_probe]
      end

      TestHelpers.create_check(checks, 'make_unique preserves instance UUID and snapshot while isolating definition') do
        instances = collect_component_instances(root)
        pair = instances.group_by { |instance| instance.definition }.find { |_definition, items| items.length >= 2 }
        TestHelpers.assert(pair, 'No shared definition pair available for make_unique probe')
        target = pair[1].first
        sibling = pair[1][1]
        original_definition = target.definition
        uuid_before = target.get_attribute(DICT_NAME, 'entity_uuid')
        snapshot_before = target.get_attribute(DICT_NAME, 'catalog_version_snapshot')
        transform_before = target.transformation.origin
        TestHelpers.assert(target.respond_to?(:make_unique), 'ComponentInstance#make_unique not available')
        model.start_operation('P09 make_unique probe', true)
        target.make_unique
        model.commit_operation
        after_definition = target.definition
        uuid_after = target.get_attribute(DICT_NAME, 'entity_uuid')
        snapshot_after = target.get_attribute(DICT_NAME, 'catalog_version_snapshot')
        transform_after = target.transformation.origin
        result = {
          original_definition: original_definition.name,
          target_definition_after: after_definition.name,
          target_definition_changed: !after_definition.equal?(original_definition),
          sibling_still_shares_old_definition: sibling.definition.equal?(original_definition),
          uuid_preserved: uuid_before == uuid_after,
          snapshot_preserved: snapshot_before == snapshot_after,
          transform_origin_delta_mm: distance_mm(point_a: transform_before, point_b: transform_after)
        }
        TestHelpers.assert(result[:uuid_preserved], 'make_unique changed UUID')
        TestHelpers.assert(result[:snapshot_preserved], 'make_unique changed snapshot attribute')
        TestHelpers.assert(result[:sibling_still_shares_old_definition], 'sibling definition link was broken')
        observations[:make_unique_probe] = result
        result
      end

      TestHelpers.create_check(checks, 'purge_unused removes orphan definition without breaking used links') do
        unless model.definitions.respond_to?(:purge_unused)
          observations[:purge_probe] = { available: false }
          next { available: false }
        end
        orphan_name = 'P09_Orphan_Unused_Definition'
        orphan = model.definitions.add(orphan_name)
        orphan.entities.add_line([0, 0, 0], [5.mm, 0, 0])
        used_before = collect_component_instances(root).map { |instance| instance.definition }.uniq
        purge_result = model.definitions.purge_unused
        orphan_exists = model.definitions[orphan_name]
        used_after = collect_component_instances(root).map { |instance| instance.definition }.uniq
        broken = collect_component_instances(root).count { |instance| instance.definition.nil? }
        result = {
          available: true,
          purge_return: purge_result,
          orphan_removed: orphan_exists.nil?,
          used_definitions_before: used_before.length,
          used_definitions_after: used_after.length,
          broken_instance_links: broken
        }
        TestHelpers.assert(result[:orphan_removed], 'purge_unused did not remove orphan definition')
        TestHelpers.assert_equal(0, broken, 'purge_unused broke instance links')
        observations[:purge_probe] = result
        result
      end

      TestHelpers.create_check(checks, 'Save As preserves component identity map and nested transforms') do
        save_as_path = File.join(run_dir, 'P-09_catalog_components_save_as.skp')
        TestHelpers.assert_safe_output_path!(save_as_path, run_dir)
        guid_before = model.respond_to?(:guid) ? model.guid : nil
        save_as_details = TestHelpers.save_model_file(model, save_as_path)
        model_after_save_as = Sketchup.active_model
        guid_after = model_after_save_as.respond_to?(:guid) ? model_after_save_as.guid : nil
        measurements[:save_as] = {
          seconds: save_as_details[:seconds],
          save_result: save_as_details[:result],
          saved: save_as_details[:saved],
          non_empty: save_as_details[:non_empty],
          bytes: save_as_details[:bytes],
          guid_before: guid_before,
          guid_after: guid_after,
          model_path_after_save: model_after_save_as ? model_after_save_as.path : nil,
          save_details: save_as_details
        }
        TestHelpers.assert(save_as_details[:saved], "Save As failed: #{save_as_details.inspect}")
        TestHelpers.assert(save_as_details[:non_empty], "Save As produced missing/empty SKP: #{save_as_details.inspect}")
        reopened = TestHelpers.reopen_model(save_as_path, close_model: model_after_save_as)
        measurements[:save_as][:reopen_diagnostics] = TestHelpers.last_reopen_info
        root_as = find_root(reopened)
        TestHelpers.assert(root_as, 'root missing after Save As reopen')
        instances = collect_component_instances(root_as)
        uuids = instances.map { |instance| instance.get_attribute(DICT_NAME, 'entity_uuid') }.compact
        nested = verify_nested_transforms(root_as, nested_expectations)
        TestHelpers.assert_equal(INSTANCE_COUNT, instances.length, 'instance count changed after Save As')
        TestHelpers.assert_equal(INSTANCE_COUNT, uuids.uniq.length, 'UUID uniqueness lost after Save As')
        TestHelpers.assert(nested[:mismatches].empty?, 'nested transforms mismatch after Save As')
        measurements[:save_as].merge!(
          instance_count: instances.length,
          unique_uuids: uuids.uniq.length,
          max_nested_error_mm: nested[:max_error_mm]
        )
        observations[:nested_after_save_as] = nested
        measurements[:save_as]
      end

      TestHelpers.create_check(checks, 'duplicate UUID detector catches a simulated copy/paste clone') do
        model = Sketchup.active_model
        root = find_root(model)
        source = collect_component_instances(root).first
        TestHelpers.assert(source, 'No source instance available')
        clone = nil
        model.start_operation('P09 simulated copy paste clone', true)
        clone = source.parent.entities.add_instance(source.definition, source.transformation)
        copy_attributes_from(source, clone)
        model.commit_operation
        duplicates = scan_duplicates(root)
        TestHelpers.assert(
          duplicates.any? { |item| item[:entity_uuid] == source.get_attribute(DICT_NAME, 'entity_uuid') && item[:count] >= 2 },
          'Duplicate UUID scanner did not detect simulated copy/paste clone'
        )
        observations[:copy_paste_simulated] = {
          source_uuid: source.get_attribute(DICT_NAME, 'entity_uuid'),
          clone_uuid: clone.get_attribute(DICT_NAME, 'entity_uuid'),
          duplicate_groups_found: duplicates.length
        }
        observations[:copy_paste_simulated]
      end

      data = {
        definition_count: DEFINITION_COUNT,
        instance_count: INSTANCE_COUNT,
        measurements: measurements,
        observations: observations,
        notes: [
          'Manual SketchUp copy/paste and Save As verification steps are documented in README.md.',
          'Changing a shared SketchUp::ComponentDefinition in place affects every instance geometry by design; catalog versioning must use immutable definition versions if automatic visual change is forbidden.',
          'Instance snapshot attributes are not changed automatically when catalog definition attributes/geometry change.',
          'All 1000 component instances are stored under ElectroPro_Root/Devices; definitions carry no project UUID.'
        ]
      }
      summary = ResultHelpers.write_run_result('P-09_components', run_dir, checks, data)
      ResultHelpers.output("P-09 components results written to #{run_dir}")
      summary
    rescue StandardError => e
      checks ||= []
      fatal_data = defined?(data) && data.is_a?(Hash) ? data : {}
      fatal_data[:measurements] ||= measurements if defined?(measurements) && measurements.is_a?(Hash)
      fatal_data[:observations] ||= observations if defined?(observations) && observations.is_a?(Hash)
      ResultHelpers.record_fatal_error(checks, fatal_data, e)
      if defined?(run_dir) && run_dir
        ResultHelpers.write_run_result('P-09_components', run_dir, checks, fatal_data)
      end
      ResultHelpers.output("P-09 components aborted with fatal error: #{e.class}: #{e.message}; result.json written")
      nil
    end

    def build_definitions(model)
      DEFINITION_COUNT.times.map do |index|
        definition = model.definitions.add(format('P09_Definition_%02d', index))
        definition.entities.add_line([0, 0, 0], [20.mm, 0, 0])
        definition.entities.add_line([20.mm, 0, 0], [20.mm, 20.mm, 0])
        definition.entities.add_line([20.mm, 20.mm, 0], [0, 20.mm, 0])
        definition.set_attribute(DICT_NAME, 'template_key', format('catalog_template_%02d', index))
        definition.set_attribute(DICT_NAME, 'template_version', 1)
        definition
      end
    end

    def build_instances(model, definitions, direct_count)
      root = model.entities.add_group
      root.name = ROOT_NAME
      root.set_attribute(DICT_NAME, 'marker', 'electropro_root')
      root.set_attribute(DICT_NAME, 'root_version', 1)
      devices = root.entities.add_group
      devices.name = 'Devices'

      direct_count.times do |index|
        definition = definitions[index % definitions.length]
        x = (index % 40) * 40.mm
        y = (index / 40) * 40.mm
        instance = devices.entities.add_instance(definition, Geom::Transformation.translation([x, y, 0]))
        add_instance_attributes(instance, definition, index)
      end

      nested_expectations = []
      NESTED_ASSEMBLY_COUNT.times do |assembly_index|
        assembly = devices.entities.add_group
        assembly.name = format('P09_Assembly_%02d', assembly_index)
        base = Geom::Transformation.translation([3000.mm + assembly_index * 100.mm, 1000.mm, 0])
        rotation = Geom::Transformation.rotation(ORIGIN, Z_AXIS, 90.degrees)
        assembly.transformation = base * rotation
        NESTED_PER_ASSEMBLY.times do |inner_index|
          definition = definitions[(assembly_index + inner_index) % definitions.length]
          local_transform = Geom::Transformation.translation([100.mm + inner_index * 50.mm, 0, 0])
          inner = assembly.entities.add_instance(definition, local_transform)
          uuid = add_instance_attributes(inner, definition, direct_count + assembly_index * NESTED_PER_ASSEMBLY + inner_index)
          expected_world = assembly.transformation * local_transform
          nested_expectations << {
            assembly_name: assembly.name,
            inner_index: inner_index,
            entity_uuid: uuid,
            expected_world_origin_mm: point_to_mm(expected_world.origin)
          }
        end
      end
      [root, devices, nested_expectations]
    end

    def add_instance_attributes(instance, definition, index)
      uuid = TestHelpers.uuid
      instance.set_attribute(DICT_NAME, 'entity_uuid', uuid)
      instance.set_attribute(DICT_NAME, 'entity_type', 'component_instance')
      instance.set_attribute(DICT_NAME, 'definition_template_key', definition.get_attribute(DICT_NAME, 'template_key'))
      instance.set_attribute(DICT_NAME, 'catalog_version_snapshot', SNAPSHOT_VERSION)
      instance.set_attribute(DICT_NAME, 'catalog_name_snapshot', "Catalog Item #{definition.name} v#{SNAPSHOT_VERSION}")
      instance.set_attribute(DICT_NAME, 'creation_index', index)
      uuid
    end

    def copy_attributes_from(source, clone)
      source.attribute_dictionaries&.each do |dictionary|
        dictionary.each_pair do |key, value|
          clone.set_attribute(dictionary.name, key, value)
        end
      end
    end

    def collect_component_instances(entity)
      results = []
      queue = [entity]
      until queue.empty?
        current = queue.shift
        unless current.respond_to?(:entities)
          next
        end

        current.entities.each do |child|
          results << child if child.is_a?(Sketchup::ComponentInstance)
          queue << child if child.is_a?(Sketchup::Group)
        end
      end
      results
    end

    def verify_nested_transforms(root, expectations)
      mismatches = []
      max_error = 0.0
      expectations.each do |expected|
        assembly = root.entities.grep(Sketchup::Group).flat_map { |g| [g] + g.entities.grep(Sketchup::Group) }.find do |group|
          group.name == expected[:assembly_name]
        end
        unless assembly
          mismatches << { assembly: expected[:assembly_name], error: 'assembly missing' }
          next
        end
        inner = assembly.entities.grep(Sketchup::ComponentInstance)[expected[:inner_index]]
        unless inner
          mismatches << { assembly: expected[:assembly_name], inner_index: expected[:inner_index], error: 'instance missing' }
          next
        end
        actual_uuid = inner.get_attribute(DICT_NAME, 'entity_uuid')
        actual_origin = (assembly.transformation * inner.transformation).origin
        actual_mm = point_to_mm(actual_origin)
        error = distance_mm(expected_world_origin_mm: expected[:expected_world_origin_mm], actual: actual_origin)
        max_error = [max_error, error].max
        if actual_uuid != expected[:entity_uuid] || error > TOLERANCE_MM
          mismatches << {
            assembly: expected[:assembly_name],
            inner_index: expected[:inner_index],
            expected_uuid: expected[:entity_uuid],
            actual_uuid: actual_uuid,
            expected_mm: expected[:expected_world_origin_mm],
            actual_mm: actual_mm,
            error_mm: error
          }
        end
      end
      { checked: expectations.length, max_error_mm: max_error, mismatches: mismatches }
    end

    def distance_mm(expected_world_origin_mm: nil, actual: nil, point_a: nil, point_b: nil)
      if point_a && point_b
        ax = TestHelpers.mm_value(point_a.x)
        ay = TestHelpers.mm_value(point_a.y)
        az = TestHelpers.mm_value(point_a.z)
        bx = TestHelpers.mm_value(point_b.x)
        by = TestHelpers.mm_value(point_b.y)
        bz = TestHelpers.mm_value(point_b.z)
        return Math.sqrt((ax - bx)**2 + (ay - by)**2 + (az - bz)**2)
      end
      ax = expected_world_origin_mm[:x]
      ay = expected_world_origin_mm[:y]
      az = expected_world_origin_mm[:z]
      bx = TestHelpers.mm_value(actual.x)
      by = TestHelpers.mm_value(actual.y)
      bz = TestHelpers.mm_value(actual.z)
      Math.sqrt((ax - bx)**2 + (ay - by)**2 + (az - bz)**2)
    end

    def scan_duplicates(root)
      instances = collect_component_instances(root)
      grouped = instances.group_by { |instance| instance.get_attribute(DICT_NAME, 'entity_uuid') }
      grouped.select { |uuid, items| uuid && items.length > 1 }.map do |uuid, items|
        {
          entity_uuid: uuid,
          count: items.length,
          definition_names: items.map { |item| item.definition.name }.uniq
        }
      end
    end

    def find_root(model)
      model.entities.grep(Sketchup::Group).find { |group| group.name == ROOT_NAME }
    end

    def find_subgroup(root, name)
      return nil unless root

      root.entities.grep(Sketchup::Group).find { |group| group.name == name }
    end

    def point_to_mm(point)
      {
        x: TestHelpers.mm_value(point.x),
        y: TestHelpers.mm_value(point.y),
        z: TestHelpers.mm_value(point.z)
      }
    end
  end
end

unless ENV['ELECTROPRO_PROTO_NO_AUTORUN'] == '1'
  ElectroProPrototype::P09Components.run
end
