# frozen_string_literal: true

require_relative '../shared/test_helpers'
require_relative '../shared/result_helpers'

module ElectroProPrototype
  module P01Environment
    STDLIB_REQUIREMENTS = %w[json digest fileutils tempfile csv set time zlib rbconfig].freeze

    module_function

    def run
      TestHelpers.assert_sketchup!
      run_dir = ResultHelpers.create_run_directory('P-01_environment')
      checks = []
      stdlib = probe_stdlib
      features = probe_features
      environment = ResultHelpers.collect_environment(prototype_id: 'P-01_environment')

      write_probe = probe_temp_write
      TestHelpers.create_check(checks, 'core stdlib available') do
        missing = %w[json digest fileutils tempfile csv].reject { |name| stdlib[name] }
        TestHelpers.assert(missing.empty?, "Missing core stdlib: #{missing.join(', ')}")
        stdlib
      end
      TestHelpers.create_check(checks, 'temporary user directory is writable') do
        TestHelpers.assert(write_probe[:ok], write_probe[:error])
        write_probe
      end
      TestHelpers.create_check(checks, 'SketchUp extension APIs present') do
        TestHelpers.assert(features[:register_extension], 'Sketchup.register_extension is missing')
        TestHelpers.assert(features[:html_dialog], 'UI::HtmlDialog is missing')
        features
      end

      data = {
        environment: environment,
        stdlib: stdlib,
        features: features,
        temp_write_probe: write_probe,
        extension_directory_writable: extension_directory_writable,
        notes: [
          'CEF version is not exposed by a stable SketchUp Ruby API; set ELECTROPRO_CEF_VERSION manually if known.',
          'This probe does not write into the extension installation directory.'
        ]
      }
      ResultHelpers.write_json(File.join(run_dir, 'environment.json'), data)
      ResultHelpers.write_run_result('P-01_environment', run_dir, checks, data.slice(:stdlib, :features, :temp_write_probe))
      ResultHelpers.output("P-01 environment probe written to #{run_dir}")
      data
    end

    def probe_stdlib
      STDLIB_REQUIREMENTS.each_with_object({}) do |name, result|
        begin
          require name
          result[name] = true
        rescue LoadError, StandardError
          result[name] = false
        end
      end
    end

    def probe_features
      model = Sketchup.active_model
      {
        sketchup_version: Sketchup.respond_to?(:version) ? Sketchup.version : nil,
        ruby_version: RUBY_VERSION,
        register_extension: Sketchup.respond_to?(:register_extension),
        open_file: Sketchup.respond_to?(:open_file),
        send_action: Sketchup.respond_to?(:send_action),
        html_dialog: defined?(UI::HtmlDialog) ? true : false,
        html_dialog_methods: defined?(UI::HtmlDialog) ? UI::HtmlDialog.instance_methods(false).map(&:to_s).sort : [],
        start_operation: model.respond_to?(:start_operation),
        commit_operation: model.respond_to?(:commit_operation),
        abort_operation: model.respond_to?(:abort_operation),
        model_save: model.respond_to?(:save),
        model_guid: model.respond_to?(:guid),
        find_entity_by_persistent_id: model.respond_to?(:find_entity_by_persistent_id),
        model_raytest: model.respond_to?(:raytest),
        definitions_purge_unused: model.respond_to?(:definitions) && model.definitions.respond_to?(:purge_unused)
      }
    rescue StandardError => e
      { error: "#{e.class}: #{e.message}" }
    end

    def probe_temp_write
      require 'tmpdir'
      dir = Dir.mktmpdir('electropro_p01_')
      path = File.join(dir, 'write_probe.txt')
      File.write(path, 'ElectroPro write probe', encoding: 'UTF-8')
      value = File.read(path, encoding: 'UTF-8')
      {
        ok: value == 'ElectroPro write probe',
        path: path,
        temp_root: dir
      }
    rescue StandardError => e
      { ok: false, error: "#{e.class}: #{e.message}" }
    ensure
      if dir && Dir.exist?(dir)
        require 'fileutils'
        FileUtils.remove_entry(dir)
      end
    end

    def extension_directory_writable
      dir = File.dirname(__FILE__)
      { path: dir, writable: File.writable?(dir) }
    rescue StandardError => e
      { path: nil, writable: false, error: "#{e.class}: #{e.message}" }
    end
  end
end

unless ENV['ELECTROPRO_PROTO_NO_AUTORUN'] == '1'
  ElectroProPrototype::P01Environment.run
end
