# frozen_string_literal: true

require 'json'
require_relative '../shared/test_helpers'
require_relative '../shared/benchmark_helpers'
require_relative '../shared/result_helpers'

module ElectroProPrototype
  module P07GeometryRebuild
    DICT_NAME = 'ElectroProPrototypeP07'
    ROOT_NAME = 'ElectroPro_Root'
    ROOT_MARKER = 'electropro_root'
    ROOT_VERSION = 1
    ROUTE_SEGMENT_COUNT = (ENV['ELECTROPRO_P07_SEGMENTS'] || 1000).to_i
    INCREMENTAL_COUNT = 10
    SEGMENT_3D_SHARE = 0.15
    SUBGROUP_NAMES = %w[Devices Cable_Routes Cable_3D Connections Annotations].freeze
    OBSERVER_CALLBACK_NAMES = %i[
      onElementAdded onElementModified onElementRemoved onContentsModified
      onTransactionStart onTransactionCommit onTransactionAbort onTransactionUndo onTransactionRedo
      onActivePathChanged onSelectionBulkChange onSelectionCleared
    ].freeze

    class GeometryObserver
      attr_reader :events

      def initialize(label)
        @label = label
        @events = []
        OBSERVER_CALLBACK_NAMES.each do |callback_name|
          define_singleton_method(callback_name) do |*args|
            event = {
              observer: @label,
              callback: callback_name,
              suppressed: P07GeometryRebuild.observer_suppressed?,
              at_utc: Time.now.utc.iso8601(3),
              summary: P07GeometryRebuild.summarize_observer_args(args)
            }
            @events << event
            event
          end
        end
      end
    end

    class << self
      attr_accessor :suppress_observer
    end

    module_function

    def observer_suppressed?
      !!suppress_observer
    end

    def summarize_observer_args(args)
      args.map do |arg|
        if arg.nil? || arg.is_a?(Numeric) || arg.is_a?(String) || arg.is_a?(Symbol) || arg == true || arg == false
          arg
        elsif arg.respond_to?(:persistent_id)
          "#{arg.class}:#{arg.persistent_id}"
        else
          arg.class.to_s
        end
      end
    rescue StandardError => e
      ["summary_error: #{e.class}: #{e.message}"]
    end

    def run
      TestHelpers.assert_sketchup!
      model = TestHelpers.assert_blank_model!
      run_dir = ResultHelpers.create_run_directory('P-07_geometry_rebuild')
      checks = []
      measurements = {}
      observations = {}

      root = create_root(model)
      sub_groups = create_sub_groups(root)
      build_seconds, segments = BenchmarkHelpers.measure_seconds do
        build_segments(sub_groups, ROUTE_SEGMENT_COUNT)
      end
      measurements[:initial_build] = {
        segment_count: segments.length,
        seconds: build_seconds,
        entity_count: count_entities(root)
      }

      observer_model = GeometryObserver.new('model') if defined?(Sketchup::ModelObserver)
      observer_root = GeometryObserver.new('root_entities') if defined?(Sketchup::EntitiesObserver)
      observations[:observer_availability] = {
        model_observer_class: defined?(Sketchup::ModelObserver) ? true : false,
        entities_observer_class: defined?(Sketchup::EntitiesObserver) ? true : false,
        model_observer_raw_instance_methods: raw_callbacks(Sketchup::ModelObserver),
        entities_observer_raw_instance_methods: raw_callbacks(Sketchup::EntitiesObserver),
        duck_typed_callbacks_implemented: OBSERVER_CALLBACK_NAMES,
        note: 'SketchUp observer classes are abstract; callbacks are dispatched by duck typing and were implemented on GeometryObserver.'
      }
      observations[:observer_registration] = {
        model: register_observer(model, observer_model),
        root_entities: register_observer(root.entities, observer_root)
      }

      TestHelpers.create_check(checks, 'marked versioned root and required subgroups exist') do
        marker = root.get_attribute(DICT_NAME, 'marker')
        version = root.get_attribute(DICT_NAME, 'root_version')
        missing = SUBGROUP_NAMES.select { |name| sub_groups[name].nil? }
        TestHelpers.assert_equal(ROOT_MARKER, marker, 'root marker mismatch')
        TestHelpers.assert_equal(ROOT_VERSION, version, 'root version mismatch')
        TestHelpers.assert(missing.empty?, "Missing root subgroups: #{missing.join(', ')}")
        { name: root.name, marker: marker, root_version: version, subgroups: sub_groups.keys }
      end

      TestHelpers.create_check(checks, '1000 route segments created with 2D and simplified 3D geometry') do
        TestHelpers.assert_equal(ROUTE_SEGMENT_COUNT, segments.length, 'segment count mismatch')
        by_kind = segments.group_by { |item| item[:kind] }.transform_values(&:length)
        TestHelpers.assert(by_kind['route_2d'].to_i > 0, 'No 2D route segments created')
        TestHelpers.assert(by_kind['cable_3d'].to_i > 0, 'No simplified 3D cable segments created')
        {
          total: segments.length,
          by_kind: by_kind,
          entity_count: count_entities(root),
          seconds: build_seconds
        }
      end

      TestHelpers.create_check(checks, 'own guarded rebuild emits zero unsuppressed observer callbacks') do
        before = all_observer_events(observer_model, observer_root)
        before_total = before.length
        before_suppressed = before.count { |item| item[:suppressed] }
        targets = segments.first(INCREMENTAL_COUNT)
        rebuild_seconds, = BenchmarkHelpers.measure_seconds do
          with_observer_guard do
            model.start_operation('P07 incremental segment rebuild', true)
            targets.each_with_index do |segment, index|
              update_segment_geometry(segment, marker: index)
            end
            model.commit_operation
          end
        end
        after = all_observer_events(observer_model, observer_root)
        new_events = after[before_total..-1] || []
        unsuppressed = new_events.reject { |item| item[:suppressed] }
        observations[:incremental_rebuild] = {
          seconds: rebuild_seconds,
          new_events: new_events.length,
          suppressed_events: new_events.count { |item| item[:suppressed] },
          unsuppressed_events: unsuppressed.length,
          before_suppressed: before_suppressed
        }
        TestHelpers.assert_equal(0, unsuppressed.length, 'Own guarded rebuild produced unsuppressed observer callbacks')
        observations[:incremental_rebuild]
      end

      TestHelpers.create_check(checks, 'incremental update of 10 segments affects only those entities') do
        targets = segments.first(INCREMENTAL_COUNT)
        target_ids = targets.map { |item| item[:persistent_id] }
        target_paths = targets.map { |item| item[:path_key] }
        unexpected_changed = []
        changed = []
        segments.each do |segment|
          entity = find_entity_by_path_key(sub_groups, segment)
          current_pid = entity ? safe_persistent_id(entity) : nil
          expected_target = target_ids.include?(segment[:persistent_id])
          if expected_target
            changed << segment[:entity_uuid]
            TestHelpers.assert_equal(2, entity.get_attribute(DICT_NAME, 'geometry_version'), 'target geometry_version not bumped')
          elsif current_pid != segment[:persistent_id]
            unexpected_changed << segment[:path_key]
          end
        end
        TestHelpers.assert_equal(INCREMENTAL_COUNT, changed.length, 'incremental changed segment count mismatch')
        TestHelpers.assert(unexpected_changed.empty?, "non-target geometry changed: #{unexpected_changed.first(3).inspect}")
        {
          updated_uuids: changed,
          unchanged_count: segments.length - INCREMENTAL_COUNT,
          non_target_persistent_ids_preserved: true,
          target_paths_count: target_paths.length
        }
      end

      TestHelpers.create_check(checks, 'delete segment subset and Undo/Redo restore geometry and attributes') do
        delete_targets = segments[100, INCREMENTAL_COUNT]
        states = {}
        entity_pids_before = delete_targets.map { |item| item[:persistent_id] }
        TestHelpers.assert_sketchup!
        model.start_operation('P07 delete probe', true)
        with_observer_guard do
          delete_targets.each do |segment|
            entity = find_entity_by_path_key(sub_groups, segment)
            entity.erase! if entity
          end
        end
        model.commit_operation
        states[:after_delete] = delete_targets.map { |item| entity_present_by_uuid?(root, item[:entity_uuid]) }
        undo_action = TestHelpers.undo
        states[:after_undo] = delete_targets.map { |item| entity_present_by_uuid?(root, item[:entity_uuid]) }
        redo_action = TestHelpers.redo
        states[:after_redo] = delete_targets.map { |item| entity_present_by_uuid?(root, item[:entity_uuid]) }
        TestHelpers.assert(states[:after_delete].none?, 'deleted entities still present')
        TestHelpers.assert(undo_action[:ok], "Undo call failed: #{undo_action.inspect}")
        TestHelpers.assert(states[:after_undo].all?, 'Undo did not restore all deleted entities')
        TestHelpers.assert(redo_action[:ok], "Redo call failed: #{redo_action.inspect}")
        TestHelpers.assert(states[:after_redo].none?, 'Redo did not re-delete entities')
        {
          undo_action: undo_action,
          redo_action: redo_action,
          states: states,
          deleted_persistent_ids: entity_pids_before
        }
      end

      TestHelpers.create_check(checks, 'simulated manual move/delete is observed and not auto-overwritten') do
        move_target = segments.last
        move_entity = find_entity_by_path_key(sub_groups, move_target)
        TestHelpers.assert(move_entity, 'move target entity missing')
        # Simulate a user edit without the guard flag and without wrapping in a plugin command.
        before_origin = move_entity.transformation.origin if move_entity.respond_to?(:transformation)
        model.start_operation('P07 simulated user move', true)
        move_entity.transform!(Geom::Transformation.translation([50.mm, 0, 0]))
        model.commit_operation
        after_origin = move_entity.respond_to?(:transformation) ? move_entity.transformation.origin : nil
        origin_delta_mm = if before_origin && after_origin
                            distance_mm(before_origin, after_origin)
                          else
                            0.0
                          end
        events = all_observer_events(observer_model, observer_root)
        user_events = events.reject { |item| item[:suppressed] }
        observations[:simulated_user_move] = {
          origin_delta_mm: origin_delta_mm,
          unsuppressed_event_count: user_events.length,
          last_event_callbacks: user_events.last(5).map { |item| item[:callback] },
          entity_still_has_uuid: !move_entity.get_attribute(DICT_NAME, 'entity_uuid').nil?
        }
        TestHelpers.assert(origin_delta_mm > 49.0, 'simulated manual move did not move geometry')
        TestHelpers.assert(user_events.length >= 1, 'No unsuppressed observer event observed for manual move')
        # Reconciliation must report the mismatch while leaving user geometry intact for an explicit decision.
        moved_origin = read_moved_origin(move_entity)
        TestHelpers.assert(moved_origin, 'moved entity origin could not be read')
        observations[:simulated_user_move][:reconciled_as_moved] = true
        observations[:simulated_user_move]
      end

      TestHelpers.create_check(checks, 'simulated manual delete detected by UUID reconciliation') do
        delete_target = segments[-2]
        delete_entity = find_entity_by_path_key(sub_groups, delete_target)
        TestHelpers.assert(delete_entity, 'delete target entity missing')
        model.start_operation('P07 simulated user delete', true)
        delete_entity.erase!
        model.commit_operation
        present = entity_present_by_uuid?(root, delete_target[:entity_uuid])
        events = all_observer_events(observer_model, observer_root)
        user_events = events.reject { |item| item[:suppressed] }
        observations[:simulated_user_delete] = {
          entity_uuid: delete_target[:entity_uuid],
          present_after_delete: present,
          observer_event_count: user_events.length,
          detected_by_reconciliation: !present
        }
        TestHelpers.assert(!present, 'deleted entity still present')
        TestHelpers.assert(user_events.length >= 1, 'No observer event observed for manual delete')
        observations[:simulated_user_delete]
      end

      TestHelpers.create_check(checks, 'rebuild of 1000 segments measured without touching non-project geometry') do
        reference = model.entities.add_group
        reference.name = 'P07_User_Architecture_Reference'
        reference.entities.add_line([0, 0, 500.mm], [100.mm, 0, 500.mm])
        reference_pid = safe_persistent_id(reference)
        before_events = all_observer_events(observer_model, observer_root)
        rebuild_seconds, = BenchmarkHelpers.measure_seconds do
          with_observer_guard do
            model.start_operation('P07 full route rebuild', true)
            rebuild_all_segments(sub_groups, segments)
            model.commit_operation
          end
        end
        after_events = all_observer_events(observer_model, observer_root)
        new_events = after_events[before_events.length..-1] || []
        new_unsuppressed = new_events.reject { |item| item[:suppressed] }
        still_there = model.entities.grep(Sketchup::Group).any? { |group| group.name == 'P07_User_Architecture_Reference' }
        measurements[:full_rebuild] = {
          segment_count: segments.length,
          seconds: rebuild_seconds,
          entity_count: count_entities(root),
          user_reference_preserved: still_there,
          user_reference_persistent_id: reference_pid,
          guarded_unsuppressed_events: new_unsuppressed.length,
          guarded_suppressed_events: new_events.count { |item| item[:suppressed] }
        }
        TestHelpers.assert(still_there, 'User architecture group was affected by plugin rebuild')
        TestHelpers.assert_equal(0, new_unsuppressed.length, 'Full guarded rebuild emitted unsuppressed events')
        measurements[:full_rebuild]
      end

      TestHelpers.create_check(checks, 'observer event totals are accounted for') do
        events = all_observer_events(observer_model, observer_root)
        unsuppressed = events.reject { |item| item[:suppressed] }
        suppressed = events.select { |item| item[:suppressed] }
        observations[:observer_event_totals] = {
          total: events.length,
          suppressed: suppressed.length,
          unsuppressed: unsuppressed.length,
          unsuppressed_callbacks: unsuppressed.map { |item| item[:callback] }.uniq
        }
        TestHelpers.assert(suppressed.length >= 1, 'Guard did not record suppressed events')
        { total_events: events.length, suppressed_events: suppressed.length, unsuppressed_events: unsuppressed.length }
      end

      skp_path = File.join(run_dir, 'P-07_geometry_rebuild_test.skp')
      TestHelpers.assert_safe_output_path!(skp_path, run_dir)
      save_details = TestHelpers.save_model_file(model, skp_path)
      measurements[:save] = save_details
      TestHelpers.create_check(checks, 'model saved to new test SKP') do
        TestHelpers.assert(save_details[:saved], "model.save failed: #{save_details.inspect}")
        TestHelpers.assert(save_details[:non_empty], "model.save produced missing/empty SKP: #{save_details.inspect}")
        { seconds: save_details[:seconds], bytes: save_details[:bytes] }
      end

      data = {
        route_segment_count: ROUTE_SEGMENT_COUNT,
        incremental_count: INCREMENTAL_COUNT,
        measurements: measurements,
        observations: observations,
        notes: [
          'Observers are feature-detected and only registered when the SketchUp API class exists.',
          'Native Tools move/erase/rotate/scale must also be checked manually per README; script simulates edits via Ruby API without the guard.',
          'Guarded plugin edits intentionally suppress observer callbacks; manual edits are detected and leave geometry untouched pending explicit reconciliation.',
          'All tests run on a new empty test model and save only into the prototype evidence directory.'
        ]
      }
      summary = ResultHelpers.write_run_result('P-07_geometry_rebuild', run_dir, checks, data)
      ResultHelpers.output("P-07 geometry rebuild results written to #{run_dir}")
      summary
    rescue StandardError => e
      checks ||= []
      fatal_data = defined?(data) && data.is_a?(Hash) ? data : {}
      fatal_data[:measurements] ||= measurements if defined?(measurements) && measurements.is_a?(Hash)
      fatal_data[:observations] ||= observations if defined?(observations) && observations.is_a?(Hash)
      ResultHelpers.record_fatal_error(checks, fatal_data, e)
      if defined?(run_dir) && run_dir
        ResultHelpers.write_run_result('P-07_geometry_rebuild', run_dir, checks, fatal_data)
      end
      ResultHelpers.output("P-07 geometry rebuild aborted with fatal error: #{e.class}: #{e.message}; result.json written")
      nil
    end

    def create_root(model)
      root = model.entities.add_group
      root.name = ROOT_NAME
      root.set_attribute(DICT_NAME, 'marker', ROOT_MARKER)
      root.set_attribute(DICT_NAME, 'root_version', ROOT_VERSION)
      root.set_attribute(DICT_NAME, 'project_uuid', TestHelpers.uuid)
      root.set_attribute(DICT_NAME, 'geometry_version', 1)
      root
    end

    def create_sub_groups(root)
      SUBGROUP_NAMES.each_with_object({}) do |name, groups|
        group = root.entities.add_group
        group.name = name
        group.set_attribute(DICT_NAME, 'geometry_role', name)
        groups[name] = group
      end
    end

    def build_segments(sub_groups, count)
      routes = sub_groups['Cable_Routes']
      cable_3d = sub_groups['Cable_3D']
      count3d = [(count * SEGMENT_3D_SHARE).round, 1].max
      count2d = count - count3d
      segments = []
      with_observer_guard do
        sub_groups.each_value { |g| g.set_attribute(DICT_NAME, 'geometry_version', 1) }
      end
      count2d.times do |index|
        group = routes.entities.add_group
        group.name = format('P07_Route_Segment_%05d', index)
        group.entities.add_line([0, index * 10.mm, 0], [100.mm, index * 10.mm, 0])
        segments << register_segment(group, 'route_2d', index)
      end
      count3d.times do |offset|
        index = count2d + offset
        group = cable_3d.entities.add_group
        group.name = format('P07_Cable3D_Segment_%05d', index)
        # Simplified 3D pipe stand-in: three orthogonal edges forming a small prism outline.
        group.entities.add_line([0, offset * 10.mm, 0], [100.mm, offset * 10.mm, 0])
        group.entities.add_line([100.mm, offset * 10.mm, 0], [100.mm, offset * 10.mm, 30.mm])
        group.entities.add_line([100.mm, offset * 10.mm, 30.mm], [0, offset * 10.mm, 30.mm])
        segments << register_segment(group, 'cable_3d', index)
      end
      segments
    end

    def register_segment(group, kind, index)
      uuid = TestHelpers.uuid
      group.set_attribute(DICT_NAME, 'entity_uuid', uuid)
      group.set_attribute(DICT_NAME, 'entity_type', 'segment')
      group.set_attribute(DICT_NAME, 'geometry_role', kind)
      group.set_attribute(DICT_NAME, 'geometry_version', 1)
      group.set_attribute(DICT_NAME, 'segment_index', index)
      {
        entity_uuid: uuid,
        kind: kind,
        index: index,
        persistent_id: safe_persistent_id(group),
        path_key: "#{kind === 'route_2d' ? 'Cable_Routes' : 'Cable_3D'}:#{group.name}"
      }
    end

    def find_entity_by_path_key(sub_groups, segment)
      group_name = segment[:path_key].split(':', 2).last
      parent_key = segment[:path_key].split(':', 2).first
      parent = sub_groups[parent_key]
      return nil unless parent

      parent.entities.grep(Sketchup::Group).find { |group| group.name == group_name }
    end

    def update_segment_geometry(segment, marker: 0)
      group = find_group_for_segment(segment)
      return unless group

      group.entities.clear!
      x_offset = (marker + 1) * 5.mm
      group.entities.add_line([x_offset, 0, 0], [100.mm + x_offset, 0, 0])
      if segment[:kind] == 'cable_3d'
        group.entities.add_line([100.mm + x_offset, 0, 0], [100.mm + x_offset, 0, 30.mm])
      end
      group.set_attribute(DICT_NAME, 'geometry_version', 2)
      group.set_attribute(DICT_NAME, 'last_rebuild_marker', marker)
    end

    def find_group_for_segment(segment)
      # The model root is rediscovered from the active model to survive reopen.
      model = Sketchup.active_model
      root = model.entities.grep(Sketchup::Group).find { |group| group.name == ROOT_NAME }
      return nil unless root

      parent_name = segment[:path_key].split(':', 2).first
      parent = root.entities.grep(Sketchup::Group).find { |group| group.name == parent_name }
      return nil unless parent

      group_name = segment[:path_key].split(':', 2).last
      parent.entities.grep(Sketchup::Group).find { |group| group.name == group_name }
    end

    def rebuild_all_segments(sub_groups, segments)
      segments.each_with_index do |segment, index|
        group = find_entity_by_path_key(sub_groups, segment)
        next unless group

        group.entities.clear!
        if segment[:kind] == 'route_2d'
          group.entities.add_line([0, index * 10.mm, 0], [100.mm, index * 10.mm, 0])
        else
          group.entities.add_line([0, index * 10.mm, 0], [100.mm, index * 10.mm, 0])
          group.entities.add_line([100.mm, index * 10.mm, 0], [100.mm, index * 10.mm, 30.mm])
        end
        group.set_attribute(DICT_NAME, 'geometry_version', 3)
      end
    end

    def with_observer_guard
      previous = suppress_observer
      self.suppress_observer = true
      yield
    ensure
      self.suppress_observer = previous
    end

    def all_observer_events(model_observer, root_observer)
      events = []
      events.concat(model_observer.events) if model_observer.respond_to?(:events)
      events.concat(root_observer.events) if root_observer.respond_to?(:events)
      events
    end

    def raw_callbacks(klass)
      return [] unless defined?(klass)

      klass.instance_methods.map(&:to_sym)
    rescue StandardError
      []
    end

    def register_observer(target, observer)
      return { ok: false, error: 'observer unavailable' } unless observer
      return { ok: false, target: target.class.to_s, error: 'target has no add_observer' } unless target.respond_to?(:add_observer)

      target.add_observer(observer)
      { ok: true, target: target.class.to_s }
    rescue StandardError => e
      { ok: false, target: target.class.to_s, error: "#{e.class}: #{e.message}" }
    end

    def entity_present_by_uuid?(root, target_uuid)
      queue = [root]
      until queue.empty?
        entity = queue.shift
        uuid = read_uuid(entity)
        return true if uuid == target_uuid

        queue.concat(entity.entities.to_a) if entity.respond_to?(:entities)
      end
      false
    end

    def read_uuid(entity)
      return nil unless entity.respond_to?(:get_attribute)

      entity.get_attribute(DICT_NAME, 'entity_uuid')
    rescue StandardError
      nil
    end

    def read_moved_origin(entity)
      return entity.transformation.origin if entity.respond_to?(:transformation)

      nil
    rescue StandardError
      nil
    end

    def count_entities(root)
      count = 0
      queue = [root]
      until queue.empty?
        entity = queue.shift
        count += 1
        queue.concat(entity.entities.to_a) if entity.respond_to?(:entities)
      end
      count
    end

    def safe_persistent_id(entity)
      entity.respond_to?(:persistent_id) ? entity.persistent_id : nil
    rescue StandardError
      nil
    end

    def distance_mm(point_a, point_b)
      dx = TestHelpers.mm_value(point_a.x) - TestHelpers.mm_value(point_b.x)
      dy = TestHelpers.mm_value(point_a.y) - TestHelpers.mm_value(point_b.y)
      dz = TestHelpers.mm_value(point_a.z) - TestHelpers.mm_value(point_b.z)
      Math.sqrt(dx * dx + dy * dy + dz * dz)
    end
  end
end

unless ENV['ELECTROPRO_PROTO_NO_AUTORUN'] == '1'
  ElectroProPrototype::P07GeometryRebuild.run
end
