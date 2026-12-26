# frozen_string_literal: true

require 'json'
require_relative '../shared/test_helpers'
require_relative '../shared/result_helpers'

module ElectroProPrototype
  module P03Operations
    DICT_NAME = 'ElectroProPrototypeP03'
    COMMAND_GROUP_PREFIX = 'P03_Command_'

    class ProbeObserver
      attr_reader :name, :events, :registered_callbacks

      def initialize(name, callbacks)
        @name = name
        @events = []
        @registered_callbacks = callbacks
        callbacks.each do |callback_name|
          define_singleton_method(callback_name) do |*args|
            @events << {
              callback: callback_name,
              time_utc: Time.now.utc.iso8601,
              arguments: summarize_arguments(args)
            }
            true
          end
        end
      end

      private

      def summarize_arguments(args)
        args.map do |arg|
          case arg
          when nil, Numeric, String, Symbol, TrueClass, FalseClass
            arg
          else
            arg.respond_to?(:persistent_id) ? "#{arg.class}:#{arg.persistent_id}" : arg.class.to_s
          end
        end
      rescue StandardError => e
        ["argument summarization failed: #{e.class}: #{e.message}"]
      end
    end

    module_function

    def run
      TestHelpers.assert_sketchup!
      model = TestHelpers.assert_blank_model!
      run_dir = ResultHelpers.create_run_directory('P-03_operations')
      checks = []
      observations = {}

      revision_dict = model.attribute_dictionary(DICT_NAME, true)
      unless revision_dict.respond_to?(:keys) && revision_dict.keys.include?('revision')
        revision_dict['revision'] = 0
      end

      observations[:observer_callbacks_introspection] = {
        model_observer_defined: defined?(Sketchup::ModelObserver) ? true : false,
        entities_observer_defined: defined?(Sketchup::EntitiesObserver) ? true : false,
        model_instance_methods: defined?(Sketchup::ModelObserver) ? Sketchup::ModelObserver.instance_methods.map(&:to_sym) : [],
        entities_instance_methods: defined?(Sketchup::EntitiesObserver) ? Sketchup::EntitiesObserver.instance_methods.map(&:to_sym) : [],
        note: 'SketchUp observer classes dispatch callbacks by duck typing; abstract classes expose no concrete instance_methods to introspect.'
      }
      observations[:available_model_observer_callbacks] = callback_names(Sketchup::ModelObserver, %i[
        onTransactionStart onTransactionCommit onTransactionAbort onTransactionUndo onTransactionRedo
      ])
      observations[:available_entities_observer_callbacks] = callback_names(Sketchup::EntitiesObserver, %i[
        onElementAdded onElementModified onElementRemoved onContentsModified
      ])
      model_observer = build_observer('model', Sketchup::ModelObserver, observations[:available_model_observer_callbacks])
      entities_observer = build_observer('entities', Sketchup::EntitiesObserver, observations[:available_entities_observer_callbacks])
      observations[:observer_registration] = {
        model: register_observer(model, model_observer),
        entities: register_observer(model.entities, entities_observer)
      }

      TestHelpers.create_check(checks, 'abort_operation leaves no partial geometry or attributes') do
        before = snapshot_state(model, 'P03_Abort_Probe')
        error = nil
        begin
          model.start_operation('P03 Abort Probe', true)
          group = model.entities.add_group
          group.name = 'P03_Abort_Probe'
          group.entities.add_line([0, 0, 0], [10.mm, 0, 0])
          group.set_attribute(DICT_NAME, 'uuid', TestHelpers.uuid)
          model.attribute_dictionary(DICT_NAME, true)['revision'] = 99
          raise 'intentional prototype abort'
        rescue StandardError => e
          error = "#{e.class}: #{e.message}"
          model.abort_operation
        end
        after = snapshot_state(model, 'P03_Abort_Probe')
        TestHelpers.assert_equal(before, after, 'abort changed model state')
        { intentional_error: error, before: before, after: after }
      end

      TestHelpers.create_check(checks, 'commit, Undo, revision bump and Redo scenario') do
        scenario = run_mandatory_scenario(model)
        observations[:undo_redo_scenario] = scenario
        TestHelpers.assert(scenario[:undo_action][:ok], "Undo call failed: #{scenario[:undo_action].inspect}")
        TestHelpers.assert(!scenario[:after_undo][:group_present], 'Undo did not remove committed group geometry')
        TestHelpers.assert(
          scenario[:after_undo][:group_present] == (scenario[:after_undo][:uuid_attr] != nil),
          'Undo left inconsistent geometry/attribute state'
        )
        TestHelpers.assert_equal(2, scenario[:after_bump][:revision_attr], 'revision bump after Undo was not applied')
        scenario
      end

      TestHelpers.create_check(checks, 'nested start_operation behavior is recorded') do
        observations[:nested_operation] = nested_operation_scenario(model)
        observations[:nested_operation]
      end

      TestHelpers.create_check(checks, 'Undo/Redo consistency on clean operation pair') do
        scenario = clean_undo_redo_scenario(model)
        observations[:clean_undo_redo] = scenario
        TestHelpers.assert_equal(false, scenario[:after_undo][:group_present], 'Undo did not remove clean operation group')
        TestHelpers.assert(scenario[:after_redo][:group_present], 'Redo did not restore clean operation group')
        TestHelpers.assert_equal(scenario[:after_commit][:uuid_attr], scenario[:after_redo][:uuid_attr], 'Redo did not restore UUID')
        TestHelpers.assert_equal(scenario[:after_commit][:revision_attr], scenario[:after_redo][:revision_attr], 'Redo did not restore revision attribute')
        scenario
      end

      TestHelpers.create_check(checks, '100 create/undo/redo cycles') do
        observations[:cycles] = cycle_scenario(model)
        TestHelpers.assert_equal(0, observations[:cycles][:failures_count], "Undo/Redo cycle failures: #{observations[:cycles][:first_failures].inspect}")
        observations[:cycles]
      end

      TestHelpers.create_check(checks, 'observer callbacks and transaction detection') do
        observations[:observer_events] = {
          model: model_observer ? model_observer.events : nil,
          entities: entities_observer ? entities_observer.events : nil
        }
        model_events = Array(observations[:observer_events][:model])
        entities_events = Array(observations[:observer_events][:entities])
        callbacks = (model_events + entities_events).map { |event| event[:callback] }.uniq
        TestHelpers.assert(!model_events.empty?, 'ModelObserver received no callbacks')
        transaction_callbacks = callbacks & %i[onTransactionStart onTransactionCommit onTransactionAbort onTransactionUndo onTransactionRedo]
        TestHelpers.assert(!transaction_callbacks.empty?, "No transaction observer callbacks captured: #{callbacks.inspect}")
        {
          model_event_count: model_events.length,
          entities_event_count: entities_events.length,
          callbacks: callbacks,
          transaction_callbacks: transaction_callbacks
        }
      end

      data = {
        available_model_observer_callbacks: observations[:available_model_observer_callbacks],
        available_entities_observer_callbacks: observations[:available_entities_observer_callbacks],
        observer_registration: observations[:observer_registration],
        undo_redo_scenario: observations[:undo_redo_scenario],
        clean_undo_redo: observations[:clean_undo_redo],
        nested_operation: observations[:nested_operation],
        cycles: observations[:cycles],
        observer_events: observations[:observer_events],
        notes: [
          'Raw revision displayed here is stored in an AttributeDictionary and may be rolled back by SketchUp Undo.',
          'Observer callbacks are registered only if they exist in the inspected SketchUp Ruby API classes.',
          'Any monotonicity failure is an API finding, not a reason to rewrite approved architecture.'
        ]
      }
      summary = ResultHelpers.write_run_result('P-03_operations', run_dir, checks, data)
      ResultHelpers.output("P-03 operations results written to #{run_dir}")
      summary
    rescue StandardError => e
      checks ||= []
      fatal_data = defined?(data) && data.is_a?(Hash) ? data : {}
      fatal_data[:observations] ||= defined?(observations) ? observations : {}
      ResultHelpers.record_fatal_error(checks, fatal_data, e)
      if defined?(run_dir) && run_dir
        ResultHelpers.write_run_result('P-03_operations', run_dir, checks, fatal_data)
      end
      ResultHelpers.output("P-03 operations aborted with fatal error: #{e.class}: #{e.message}; result.json written")
      nil
    end

    def callback_names(klass, candidates)
      return [] unless defined?(klass)

      # SketchUp observer base classes are abstract and expose no concrete instance_methods.
      # Callbacks are dispatched by duck typing, so all candidate methods are implemented on the probe.
      candidates
    end

    def build_observer(label, klass, callbacks)
      return nil unless defined?(klass)
      return nil if callbacks.empty?

      ProbeObserver.new(label, callbacks)
    rescue StandardError => e
      { registration_error: "#{e.class}: #{e.message}" }
    end

    def register_observer(target, observer)
      return { ok: false, error: 'observer unavailable' } if observer.nil? || !observer.is_a?(ProbeObserver)
      return { ok: false, target: target.class.to_s, error: 'target has no add_observer' } unless target.respond_to?(:add_observer)

      target.add_observer(observer)
      { ok: true, target: target.class.to_s, callbacks: observer.registered_callbacks }
    rescue StandardError => e
      { ok: false, target: target.class.to_s, error: "#{e.class}: #{e.message}" }
    end

    def snapshot_state(model, group_name)
      group = model.entities.grep(Sketchup::Group).find { |item| item.name == group_name }
      dict = model.attribute_dictionary(DICT_NAME, false)
      {
        group_present: !group.nil?,
        geometry_entity_count: group ? group.entities.length : 0,
        uuid_attr: group ? group.get_attribute(DICT_NAME, 'uuid', nil) : nil,
        revision_attr: dict ? dict['revision'] : nil
      }
    end

    def add_command_group(model, group_name, uuid)
      group = model.entities.add_group
      group.name = group_name
      group.entities.add_line([0, 0, 0], [20.mm, 0, 0])
      group.set_attribute(DICT_NAME, 'uuid', uuid)
      group
    end

    def bump_revision(model, value)
      model.start_operation("P03 revision #{value}", true)
      model.attribute_dictionary(DICT_NAME, true)['revision'] = value
      model.commit_operation
    end

    def trigger_undo
      TestHelpers.undo
    end

    def trigger_redo
      TestHelpers.redo
    end

    def run_mandatory_scenario(model)
      group_name = "#{COMMAND_GROUP_PREFIX}1"
      uuid = TestHelpers.uuid
      before = snapshot_state(model, group_name)

      model.start_operation('P03 Command 1', true)
      add_command_group(model, group_name, uuid)
      model.attribute_dictionary(DICT_NAME, true)['revision'] = 1
      model.commit_operation
      after_commit = snapshot_state(model, group_name)

      undo_action = trigger_undo
      after_undo = snapshot_state(model, group_name)
      revision_dropped_on_undo = after_commit[:revision_attr].to_i > after_undo[:revision_attr].to_i

      # Mandatory scenario asks to increase revision after Undo before Redo.
      bump_revision(model, 2)
      after_bump = snapshot_state(model, group_name)

      redo_action = trigger_redo
      after_redo_with_bump = snapshot_state(model, group_name)
      bump_revision(model, 3)

      {
        before: before,
        after_commit: after_commit,
        undo_action: undo_action,
        after_undo: after_undo,
        revision_dropped_on_undo: revision_dropped_on_undo,
        undo_preserved_data_and_geometry_consistency: after_undo[:group_present] == (after_undo[:uuid_attr] != nil),
        after_bump: after_bump,
        redo_action: redo_action,
        after_redo_with_bump: after_redo_with_bump
      }
    end

    def clean_undo_redo_scenario(model)
      group_name = "#{COMMAND_GROUP_PREFIX}2"
      uuid = TestHelpers.uuid
      model.start_operation('P03 Command 2', true)
      add_command_group(model, group_name, uuid)
      model.attribute_dictionary(DICT_NAME, true)['revision'] = 10
      model.commit_operation
      after_commit = snapshot_state(model, group_name)
      undo_action = trigger_undo
      after_undo = snapshot_state(model, group_name)
      redo_action = trigger_redo
      after_redo = snapshot_state(model, group_name)
      {
        after_commit: after_commit,
        undo_action: undo_action,
        after_undo: after_undo,
        redo_action: redo_action,
        after_redo: after_redo,
        geometry_and_attrs_restored_by_redo: after_redo[:group_present] && after_redo[:uuid_attr] == uuid
      }
    end

    def nested_operation_scenario(model)
      dict = model.attribute_dictionary(DICT_NAME, true)
      result = { steps: [] }
      begin
        model.start_operation('P03 Nested Outer', true)
        result[:steps] << 'outer_started'
        dict['nested_outer'] = true
        begin
          model.start_operation('P03 Nested Inner', true)
          result[:steps] << 'inner_started'
          dict['nested_inner'] = true
          model.commit_operation
          result[:steps] << 'inner_committed'
        rescue StandardError => e
          result[:inner_error] = "#{e.class}: #{e.message}"
          model.abort_operation rescue nil
        end
        model.commit_operation
        result[:steps] << 'outer_committed'
      rescue StandardError => e
        result[:outer_error] = "#{e.class}: #{e.message}"
        model.abort_operation rescue nil
      end
      result[:nested_outer] = dict['nested_outer']
      result[:nested_inner] = dict['nested_inner']
      result
    end

    def cycle_scenario(model)
      cycles = (ENV['ELECTROPRO_P03_CYCLES'] || 100).to_i
      group_name_prefix = "#{COMMAND_GROUP_PREFIX}Cycle"
      failures = []
      cycles.times do |index|
        uuid = TestHelpers.uuid
        cycle_group_name = "#{group_name_prefix}_#{index}"
        begin
          model.start_operation("P03 Cycle #{index}", true)
          add_command_group(model, cycle_group_name, uuid)
          model.commit_operation
          trigger_undo
          undo_state = snapshot_state(model, cycle_group_name)
          trigger_redo
          redo_state = snapshot_state(model, cycle_group_name)
          if undo_state[:group_present] || undo_state[:uuid_attr]
            failures << { cycle: index, stage: 'undo', state: undo_state }
          end
          unless redo_state[:group_present] && redo_state[:uuid_attr] == uuid
            failures << { cycle: index, stage: 'redo', state: redo_state }
          end
        rescue StandardError => e
          failures << { cycle: index, error: "#{e.class}: #{e.message}" }
        end
      end
      {
        requested_cycles: cycles,
        failures_count: failures.length,
        first_failures: failures.first(5)
      }
    end
  end
end

unless ENV['ELECTROPRO_PROTO_NO_AUTORUN'] == '1'
  ElectroProPrototype::P03Operations.run
end
