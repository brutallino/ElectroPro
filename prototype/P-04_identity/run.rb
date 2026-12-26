# frozen_string_literal: true

require 'json'
require_relative '../shared/test_helpers'
require_relative '../shared/benchmark_helpers'
require_relative '../shared/result_helpers'

module ElectroProPrototype
  module P04Identity
    DICT_NAME = 'ElectroProPrototypeP04'
    ROOT_GROUP_NAME = 'P04_Root'
    NESTED_GROUP_NAME = 'P04_Nested'
    DEFINITION_COUNT = 5
    INSTANCE_COUNT = 1000

    module_function

    def run
      TestHelpers.assert_sketchup!
      model = TestHelpers.assert_blank_model!
      run_dir = ResultHelpers.create_run_directory('P-04_identity')
      checks = []
      measurements = {}

      definitions = build_definitions(model)
      create_seconds, built = BenchmarkHelpers.measure_seconds do
        build_instances(model, definitions)
      end
      root, expected = built
      measurements[:create] = { seconds: create_seconds, instance_count: INSTANCE_COUNT }
      TestHelpers.assert_equal(INSTANCE_COUNT, expected.length, 'unexpected created instance count')
      guid_before = safe_model_guid(model)

      skp_path = File.join(run_dir, 'P-04_identity_test.skp')
      TestHelpers.assert_safe_output_path!(skp_path, run_dir)
      save_details = TestHelpers.save_model_file(model, skp_path)
      measurements[:save] = save_details
      TestHelpers.assert(save_details[:saved], "model.save failed: #{save_details.inspect}")
      TestHelpers.assert(save_details[:non_empty], "model.save produced missing/empty SKP: #{save_details.inspect}")

      open_seconds, reopened = BenchmarkHelpers.measure_seconds do
        TestHelpers.reopen_model(skp_path, close_model: model)
      end
      measurements[:reopen] = { seconds: open_seconds, diagnostics: TestHelpers.last_reopen_info }
      model = reopened
      guid_after_reopen = safe_model_guid(model)

      TestHelpers.create_check(checks, 'persistent_id lookup after save/reopen') do
        result = verify_persistent_ids(model, expected)
        measurements[:reopen_persistent_id] = result
        TestHelpers.assert_equal(INSTANCE_COUNT, result[:matched_count], 'persistent_id lookup did not resolve all instances')
        TestHelpers.assert_equal([], result[:duplicate_uuids], 'duplicate UUIDs after reopen')
        result
      end

      TestHelpers.create_check(checks, 'nested instance_path traversal after reopen') do
        observed = collect_project_entities(model)
        nested = observed.select { |item| item[:path].any? { |part| part.to_s.include?(NESTED_GROUP_NAME) } }
        TestHelpers.assert(nested.length >= 1, 'Nested project entities were not found')
        { nested_count: nested.length, examples: nested.first(3) }
      end

      TestHelpers.create_check(checks, 'domain UUID is preserved independently of persistent_id') do
        observed = collect_project_entities(model)
        all_have_uuid = observed.all? { |item| item[:entity_uuid].is_a?(String) && !item[:entity_uuid].empty? }
        pids = observed.map { |item| item[:persistent_id] }
        TestHelpers.assert(all_have_uuid, 'Some entities lost domain UUID attribute')
        { entity_count: observed.length, persistent_id_unique_count: pids.uniq.length }
      end

      TestHelpers.create_check(checks, 'Save As preserves identity map') do
        save_as_path = File.join(run_dir, 'P-04_identity_save_as.skp')
        TestHelpers.assert_safe_output_path!(save_as_path, run_dir)
        guid_before_save_as = safe_model_guid(model)
        save_as_details = TestHelpers.save_model_file(model, save_as_path)
        model_after_save_as = Sketchup.active_model
        guid_after_save_as = safe_model_guid(model_after_save_as)
        measurements[:save_as] = {
          seconds: save_as_details[:seconds],
          save_result: save_as_details[:result],
          saved: save_as_details[:saved],
          bytes: save_as_details[:bytes],
          non_empty: save_as_details[:non_empty],
          model_path_after_save: model_after_save_as ? model_after_save_as.path : nil,
          guid_before: guid_before_save_as,
          guid_after: guid_after_save_as,
          save_details: save_as_details
        }
        TestHelpers.assert(save_as_details[:saved], "Save As failed: #{save_as_details.inspect}")
        TestHelpers.assert(save_as_details[:non_empty], "Save As produced missing/empty SKP: #{save_as_details.inspect}")
        reopened_as = TestHelpers.reopen_model(save_as_path, close_model: model_after_save_as)
        measurements[:save_as][:reopen_diagnostics] = TestHelpers.last_reopen_info
        observed = collect_project_entities(reopened_as)
        TestHelpers.assert_equal(INSTANCE_COUNT, observed.length, 'instance count changed after Save As')
        TestHelpers.assert_equal([], duplicate_uuids(observed), 'duplicate UUIDs after Save As')
        measurements[:save_as][:reopened_path] = reopened_as.path
        {
          saved: save_as_details[:saved],
          bytes: save_as_details[:bytes],
          model_path: model_after_save_as ? model_after_save_as.path : nil,
          guid_before: guid_before_save_as,
          guid_after: guid_after_save_as,
          entity_count: observed.length,
          duplicate_uuids: duplicate_uuids(observed).length
        }
      end

      TestHelpers.create_check(checks, 'duplicate UUID detector detects pasted/duplicated attributes') do
        model = Sketchup.active_model
        observed = collect_project_entities(model)
        duplicate_source = observed.first
        TestHelpers.assert(duplicate_source, 'No source entity for duplicate UUID probe')
        begin
          model.start_operation('P04 Duplicate UUID Probe', true)
          probe_group = model.entities.add_group
          probe_group.name = 'P04_Duplicate_UUID_Probe'
          probe_group.set_attribute(DICT_NAME, 'entity_uuid', duplicate_source[:entity_uuid])
          model.commit_operation
        rescue StandardError
          model.abort_operation rescue nil
          raise
        end
        observed_after = collect_project_entities(model)
        duplicates = scan_model_duplicates(model)
        persisted_group = model.entities.grep(Sketchup::Group).find { |group| group.name == 'P04_Duplicate_UUID_Probe' }
        persisted_uuid = begin
          persisted_group ? persisted_group.get_attribute(DICT_NAME, 'entity_uuid') : nil
        rescue StandardError => e
          "read_error: #{e.class}: #{e.message}"
        end
        diagnostics = {
          duplicate_group_present: !persisted_group.nil?,
          duplicate_group_uuid: persisted_uuid,
          observed_before_count: observed.length,
          observed_after_count: observed_after.length,
          duplicates: duplicates
        }
        TestHelpers.assert(persisted_group, "Duplicate probe group is missing (#{diagnostics.inspect})")
        TestHelpers.assert(
          duplicates.any? { |item| item[:entity_uuid] == duplicate_source[:entity_uuid] && item[:count] >= 2 },
          "Duplicate UUID detector did not report the intentional duplicate (#{diagnostics.inspect})"
        )
        { detected_duplicates: duplicates.length, duplicate_uuid: duplicate_source[:entity_uuid], diagnostics: diagnostics }
      end

      TestHelpers.create_check(checks, 'delete and Undo restore geometry and UUID') do
        model = Sketchup.active_model
        observed = collect_project_entities(model)
        target = observed.first
        TestHelpers.assert(target, 'No target entity for Undo test')
        entity = resolve_entity_by_uuid(model, target[:entity_uuid])
        TestHelpers.assert(entity, 'Target entity not resolvable before delete')
        model.start_operation('P04 Delete Undo Probe', true)
        entity.erase!
        model.commit_operation
        after_delete = find_entity_by_uuid(model, target[:entity_uuid])
        undo_result = TestHelpers.undo
        after_undo = find_entity_by_uuid(model, target[:entity_uuid])
        TestHelpers.assert(after_delete.nil?, 'Entity still present after delete')
        TestHelpers.assert(undo_result[:ok], "Undo call failed: #{undo_result.inspect}")
        TestHelpers.assert(after_undo, 'Entity was not restored by Undo')
        {
          uuid: target[:entity_uuid],
          persistent_id_before: target[:persistent_id],
          persistent_id_after_undo: safe_persistent_id(after_undo),
          persistent_id_preserved: target[:persistent_id] == safe_persistent_id(after_undo),
          undo_result: undo_result
        }
      end

      TestHelpers.create_check(checks, 'model.guid observed before/after Save As') do
        {
          before: guid_before,
          after_reopen: guid_after_reopen,
          after_save_as: safe_model_guid(Sketchup.active_model)
        }
      end

      data = {
        definition_count: definitions.length,
        instance_count: INSTANCE_COUNT,
        measurements: measurements,
        notes: [
          'Actual SketchUp copy/paste check is manual: run P-04_identity/scan_duplicates.rb after pasting the test root group.',
          'Automated duplicate check verifies detector behavior using an explicit duplicated UUID attribute.',
          'persistent_id is treated strictly as a geometry locator, never as domain identity.'
        ]
      }
      summary = ResultHelpers.write_run_result('P-04_identity', run_dir, checks, data)
      ResultHelpers.output("P-04 identity results written to #{run_dir}")
      summary
    rescue StandardError => e
      checks ||= []
      fatal_data = defined?(data) && data.is_a?(Hash) ? data : {}
      fatal_data[:measurements] ||= measurements if defined?(measurements) && measurements.is_a?(Hash)
      ResultHelpers.record_fatal_error(checks, fatal_data, e)
      if defined?(run_dir) && run_dir
        ResultHelpers.write_run_result('P-04_identity', run_dir, checks, fatal_data)
      end
      ResultHelpers.output("P-04 identity aborted with fatal error: #{e.class}: #{e.message}; result.json written")
      nil
    end

    def build_definitions(model)
      DEFINITION_COUNT.times.map do |index|
        definition = model.definitions.add(format('P04_Definition_%02d', index))
        definition.entities.add_line([0, 0, 0], [10.mm, 0, 0])
        definition
      end
    end

    def build_instances(model, definitions)
      root = model.entities.add_group
      root.name = ROOT_GROUP_NAME
      nested = root.entities.add_group
      nested.name = NESTED_GROUP_NAME
      expected = {}

      2.times do |index|
        definition = definitions[index % definitions.length]
        instance = nested.entities.add_instance(definition, Geom::Transformation.translation([index * 30.mm, 0, 0]))
        add_identity(instance, expected, [ROOT_GROUP_NAME, NESTED_GROUP_NAME])
      end

      (INSTANCE_COUNT - 2).times do |index|
        definition = definitions[index % definitions.length]
        x = (index % 50) * 25.mm
        y = (index / 50) * 25.mm
        instance = root.entities.add_instance(definition, Geom::Transformation.translation([x, y, 0]))
        add_identity(instance, expected, [ROOT_GROUP_NAME])
      end
      [root, expected]
    end

    def add_identity(instance, expected, path_prefix)
      entity_uuid = TestHelpers.uuid
      instance.set_attribute(DICT_NAME, 'entity_uuid', entity_uuid)
      expected[entity_uuid] = {
        entity_uuid: entity_uuid,
        persistent_id: safe_persistent_id(instance),
        path: path_prefix + [safe_persistent_id(instance)],
        path_names: path_prefix.dup
      }
    end

    def entity_path_part(entity)
      if entity.respond_to?(:name)
        name = entity.name.to_s
        return name unless name.empty?
      end
      "#{entity.class.name}##{safe_persistent_id(entity)}"
    rescue StandardError
      entity.class.name
    end

    def safe_persistent_id(entity)
      entity.respond_to?(:persistent_id) ? entity.persistent_id : nil
    rescue StandardError
      nil
    end

    def safe_model_guid(model)
      model.respond_to?(:guid) ? model.guid : nil
    rescue StandardError => e
      "error: #{e.class}: #{e.message}"
    end

    def collect_project_entities(root_or_model)
      entities = root_or_model.respond_to?(:entities) ? root_or_model.entities : root_or_model
      results = []
      walk_entities(entities, [], results)
      results
    end

    def walk_entities(entities, path, results)
      entities.each do |entity|
        entity_uuid = begin
          entity.get_attribute(DICT_NAME, 'entity_uuid', nil)
        rescue StandardError
          nil
        end
        if entity_uuid
          results << {
            entity_uuid: entity_uuid,
            persistent_id: safe_persistent_id(entity),
            path: path.dup,
            path_names: path.dup,
            class_name: entity.class.name
          }
        end
        if entity.respond_to?(:entities)
          walk_entities(entity.entities, path + [entity_path_part(entity)], results)
        elsif entity.respond_to?(:definition) && entity.respond_to?(:make_unique)
          # Do not recurse into shared definition geometry here; nested project groups are in group entities.
        end
      end
    end

    def duplicate_uuids(observed)
      groups = observed.group_by { |item| item[:entity_uuid] }
      groups.select { |_uuid, items| items.length > 1 }.keys
    end

    def scan_model_duplicates(model)
      observed = collect_project_entities(model)
      duplicate_uuids(observed).map do |uuid|
        items = observed.select { |item| item[:entity_uuid] == uuid }
        { entity_uuid: uuid, count: items.length, persistent_ids: items.map { |item| item[:persistent_id] } }
      end
    end

    def verify_persistent_ids(model, expected)
      started = BenchmarkHelpers.monotonic_time
      matched = 0
      unresolved = []
      lookup_supported = model.respond_to?(:find_entity_by_persistent_id)
      expected.each_value do |item|
        entity = nil
        if lookup_supported
          entity = model.find_entity_by_persistent_id(item[:persistent_id])
        end
        resolved_uuid = entity ? entity.get_attribute(DICT_NAME, 'entity_uuid', nil) : nil
        if resolved_uuid == item[:entity_uuid]
          matched += 1
        else
          unresolved << item
        end
      end
      observed = collect_project_entities(model)
      {
        lookup_supported: lookup_supported,
        seconds: BenchmarkHelpers.monotonic_time - started,
        expected_count: expected.length,
        matched_count: matched,
        unresolved_count: unresolved.length,
        first_unresolved: unresolved.first(3),
        observed_count: observed.length,
        duplicate_uuids: duplicate_uuids(observed)
      }
    end

    def find_entity_by_uuid(model, target_uuid)
      resolve_entity_by_uuid(model, target_uuid)
    end

    def resolve_entity_by_uuid(model, target_uuid)
      found = nil
      walk_for_uuid(model.entities, target_uuid) { |entity| found = entity }
      found
    end

    def walk_for_uuid(entities, target_uuid, &block)
      entities.each do |entity|
        entity_uuid = begin
          entity.get_attribute(DICT_NAME, 'entity_uuid', nil)
        rescue StandardError
          nil
        end
        if entity_uuid == target_uuid
          yield entity
          break
        end
        walk_for_uuid(entity.entities, target_uuid, &block) if entity.respond_to?(:entities)
      end
    end
  end
end

unless ENV['ELECTROPRO_PROTO_NO_AUTORUN'] == '1'
  ElectroProPrototype::P04Identity.run
end
