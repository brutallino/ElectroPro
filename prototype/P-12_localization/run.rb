# frozen_string_literal: true

require 'date'
require 'json'
require_relative '../shared/test_helpers'
require_relative '../shared/result_helpers'

module ElectroProPrototype
  module P12Localization
    SUPPORTED_LOCALES = %w[ru uk en].freeze
    PLURAL_FORMS = %w[one few many other].freeze
    REQUIRED_PLURAL_FORMS = {
      'en' => %w[one other],
      'ru' => %w[one few many other],
      'uk' => %w[one few many other]
    }.freeze
    PLACEHOLDER_RE = /\{([a-zA-Z0-9_]+)\}/
    NBSP = "\u00A0"

    module_function

    def run
      TestHelpers.assert_sketchup!
      model = TestHelpers.assert_blank_model!
      run_dir = ResultHelpers.create_run_directory('P-12_localization')
      checks = []
      observations = {}

      locales = load_locales
      observations[:locale_codes] = locales.keys
      TestHelpers.create_check(checks, 'three locale files load with locale codes ru/uk/en') do
        TestHelpers.assert_equal(SUPPORTED_LOCALES.sort, locales.keys.sort, 'unexpected locale codes')
        TestHelpers.assert(!locales.key?('UA'), 'UA must not be used as internal locale code')
        { locales: locales.keys, mapping: { ru: 'ru', uk: 'uk', en: 'en' } }
      end

      validation = validate_catalogs(locales)
      observations[:catalog_validation] = validation
      TestHelpers.create_check(checks, 'locale files are complete and placeholders/plural forms are consistent') do
        TestHelpers.assert(validation[:valid], "locale validation failed: #{validation.inspect}")
        validation
      end

      synthetic_validation = validate_synthetic_bad_catalogs(locales)
      observations[:synthetic_validation_probe] = synthetic_validation
      TestHelpers.create_check(checks, 'validator detects missing key, extra key, placeholder mismatch and missing plural form') do
        TestHelpers.assert(synthetic_validation[:missing_detected], 'missing key not detected')
        TestHelpers.assert(synthetic_validation[:extra_detected], 'extra key not detected')
        TestHelpers.assert(synthetic_validation[:placeholder_detected], 'placeholder mismatch not detected')
        TestHelpers.assert(synthetic_validation[:plural_detected], 'missing plural form not detected')
        synthetic_validation
      end

      resolution = resolve_all_keys(locales)
      observations[:key_resolution] = resolution
      TestHelpers.create_check(checks, '100 percent of test keys resolve for all three locales') do
        TestHelpers.assert(resolution[:unresolved].empty?, "unresolved keys: #{resolution[:unresolved].inspect}")
        TestHelpers.assert_equal(resolution[:expected_count], resolution[:resolved_count], 'resolved key count mismatch')
        resolution
      end

      missing_probe = missing_and_fallback_probe(locales)
      observations[:missing_and_fallback] = missing_probe
      TestHelpers.create_check(checks, 'missing key is logged and English fallback is used') do
        TestHelpers.assert(missing_probe[:fallback_text] == locales['en']['ui']['title'], 'English fallback did not apply')
        TestHelpers.assert_equal(1, missing_probe[:missing_keys_logged].length, 'missing key was not logged')
        TestHelpers.assert(missing_probe[:unknown_key_result].include?('missing:'), 'unknown key sentinel missing')
        missing_probe
      end

      plural_result = test_pluralization(locales)
      observations[:pluralization] = plural_result
      TestHelpers.create_check(checks, 'RU/UK/EN plural categories and forms are correct on test numbers') do
        TestHelpers.assert(plural_result[:all_categories_match], 'plural category mismatch')
        TestHelpers.assert(plural_result[:all_forms_non_empty], 'empty plural form')
        TestHelpers.assert(plural_result[:all_expected_texts_match], 'plural text mismatch')
        plural_result
      end

      formatting_result = test_formatting(locales)
      observations[:formatting] = formatting_result
      TestHelpers.create_check(checks, 'number/date/unit formatting is locale-aware without external libraries') do
        TestHelpers.assert(formatting_result[:all_match], "formatting mismatch: #{formatting_result[:mismatches].inspect}")
        formatting_result
      end

      annotations = create_annotations(model, locales)
      observations[:annotations] = annotations
      TestHelpers.create_check(checks, 'SketchUp text annotations contain exact RU/UK/EN strings after save/reopen') do
        annotation_path = File.join(run_dir, 'P-12_localization_annotations.skp')
        TestHelpers.assert_safe_output_path!(annotation_path, run_dir)
        save_details = TestHelpers.save_model_file(model, annotation_path)
        observations[:annotation_save] = save_details
        TestHelpers.assert(save_details[:saved], "annotation test SKP save failed: #{save_details.inspect}")
        TestHelpers.assert(save_details[:non_empty], "annotation test SKP save produced missing/empty file: #{save_details.inspect}")
        reopened = TestHelpers.reopen_model(annotation_path, close_model: model)
        observations[:annotation_reopen] = TestHelpers.last_reopen_info
        read_texts = reopened.entities.grep(Sketchup::Text).map(&:text)
        expected_texts = annotations[:texts].map { |item| item[:text] }
        TestHelpers.assert_equal(expected_texts.length, read_texts.length, 'annotation text count mismatch after reopen')
        TestHelpers.assert_equal(expected_texts.sort, read_texts.sort, 'annotation text mismatch after reopen')
        {
          saved_path: annotation_path,
          file_bytes: save_details[:bytes],
          text_count: read_texts.length,
          order_preserved: expected_texts == read_texts,
          texts: read_texts,
          expected_texts: expected_texts
        }
      end

      locale_files = SUPPORTED_LOCALES.each_with_object({}) do |locale, result|
        result[locale] = File.join(__dir__, 'locales', "#{locale}.json")
      end
      data = {
        observations: observations,
        locale_files: locale_files,
        external_dependencies: 'none; Ruby stdlib json/date only',
        visual_display_check: {
          status: 'pending_html_dialog_report',
          note: 'DOM text equality is reported by HtmlDialog; visual glyph/screenshot check remains manual.'
        }
      }

      @run_dir = run_dir
      @checks = checks
      @data = data
      @locales = locales
      @annotations = annotations
      @finalized = false

      # Write initial result before opening the dialog; updated when JS reports DOM verification.
      ResultHelpers.write_run_result('P-12_localization', @run_dir, @checks, @data)
      open_display_dialog(locales, annotations)
      ResultHelpers.output("P-12 localization results written to #{run_dir}")
      data
    rescue StandardError => e
      checks ||= []
      fatal_data = defined?(data) && data.is_a?(Hash) ? data : {}
      fatal_data[:observations] ||= defined?(observations) ? observations : {}
      ResultHelpers.record_fatal_error(checks, fatal_data, e)
      if defined?(run_dir) && run_dir
        ResultHelpers.write_run_result('P-12_localization', run_dir, checks, fatal_data)
      end
      ResultHelpers.output("P-12 localization aborted with fatal error: #{e.class}: #{e.message}; result.json written")
      nil
    end

    def load_locales
      SUPPORTED_LOCALES.each_with_object({}) do |locale, result|
        path = File.join(__dir__, 'locales', "#{locale}.json")
        TestHelpers.assert(File.file?(path), "Missing locale file: #{path}")
        result[locale] = JSON.parse(File.read(path, encoding: 'UTF-8'))
      end
    end

    def plural_hash?(value)
      value.is_a?(Hash) && !value.empty? && value.keys.all? { |key| PLURAL_FORMS.include?(key.to_s) }
    end

    def flatten_leaves(hash, prefix = '', leaves = {})
      hash.each do |key, value|
        path = prefix.empty? ? key.to_s : "#{prefix}.#{key}"
        if plural_hash?(value)
          leaves[path] = value
        elsif value.is_a?(Hash)
          flatten_leaves(value, path, leaves)
        else
          leaves[path] = value
        end
      end
      leaves
    end

    def placeholder_set(value)
      if value.is_a?(Hash)
        value.values.flat_map { |item| item.to_s.scan(PLACEHOLDER_RE).flatten }.uniq.sort
      else
        value.to_s.scan(PLACEHOLDER_RE).flatten.uniq.sort
      end
    end

    def validate_catalogs(catalogs)
      base_locale = 'en'
      base_leaves = flatten_leaves(catalogs[base_locale])
      result = {
        missing_keys: [],
        extra_keys: [],
        placeholder_mismatches: [],
        plural_form_errors: [],
        type_errors: []
      }
      catalogs.each do |locale, catalog|
        leaves = flatten_leaves(catalog)
        (base_leaves.keys - leaves.keys).each do |key|
          result[:missing_keys] << "#{locale}:#{key}"
        end
        (leaves.keys - base_leaves.keys).each do |key|
          result[:extra_keys] << "#{locale}:#{key}"
        end
        base_leaves.each do |key, base_value|
          next unless leaves.key?(key)

          value = leaves[key]
          base_placeholder = placeholder_set(base_value).sort
          value_placeholder = placeholder_set(value).sort
          if base_placeholder != value_placeholder
            result[:placeholder_mismatches] << {
              locale: locale, key: key, expected: base_placeholder, actual: value_placeholder
            }
          end
          if plural_hash?(base_value) != plural_hash?(value)
            result[:type_errors] << "#{locale}:#{key}"
          end
          if plural_hash?(value)
            required = REQUIRED_PLURAL_FORMS[locale] || []
            present = value.keys.map(&:to_s)
            (required - present).each do |form|
              result[:plural_form_errors] << "#{locale}:#{key}:missing:#{form}"
            end
            (present - PLURAL_FORMS).each do |form|
              result[:plural_form_errors] << "#{locale}:#{key}:unexpected:#{form}"
            end
            value.each do |form, form_text|
              form_placeholders = form_text.to_s.scan(PLACEHOLDER_RE).flatten.uniq.sort
              if form_placeholders != base_placeholder
                result[:placeholder_mismatches] << {
                  locale: locale, key: "#{key}.#{form}", expected: base_placeholder, actual: form_placeholders
                }
              end
            end
          end
        end
      end
      result[:valid] = result.values.all? { |value| !value.is_a?(Array) || value.empty? }
      result
    end

    def deep_clone(value)
      JSON.parse(JSON.generate(value))
    end

    def validate_synthetic_bad_catalogs(locales)
      bad_ru = deep_clone(locales['ru'])
      bad_ru['ui'].delete('title')
      bad_ru['ui']['obsolete_key'] = 'obsolete'
      bad_ru['ui']['greeting'] = 'Привет, {wrong_name}!'
      bad_ru['ui']['project_devices'].delete('few')
      result = validate_catalogs('en' => locales['en'], 'ru' => bad_ru, 'uk' => locales['uk'])
      {
        missing_detected: result[:missing_keys].include?('ru:ui.title'),
        extra_detected: result[:extra_keys].include?('ru:ui.obsolete_key'),
        placeholder_detected: result[:placeholder_mismatches].any? { |item| item[:locale] == 'ru' && item[:key] == 'ui.greeting' },
        plural_detected: result[:plural_form_errors].include?('ru:ui.project_devices:missing:few'),
        raw_result: result
      }
    end

    def lookup(catalog, key)
      key.split('.').reduce(catalog) do |current, part|
        current.is_a?(Hash) ? current[part] : nil
      end
    end

    def plural_category(locale, number)
      value = number.to_f
      if locale == 'en'
        return value == 1.0 ? 'one' : 'other'
      end
      if value != value.to_i
        return 'other'
      end
      absolute = value.abs.to_i
      mod10 = absolute % 10
      mod100 = absolute % 100
      if mod10 == 1 && mod100 != 11
        'one'
      elsif (2..4).include?(mod10) && !(12..14).include?(mod100)
        'few'
      elsif mod10 == 0 || (5..9).include?(mod10) || (11..14).include?(mod100)
        'many'
      else
        'other'
      end
    end

    def interpolate(template, params)
      template.to_s.gsub(PLACEHOLDER_RE) do
        name = Regexp.last_match(1)
        if params.key?(name.to_sym)
          params[name.to_sym].to_s
        elsif params.key?(name)
          params[name].to_s
        else
          "{#{name}}"
        end
      end
    end

    def translate(locales, locale, key, params = {}, missing_log: nil, fallback_locale: 'en')
      raw = lookup(locales[locale], key)
      if raw.nil?
        missing_log << { locale: locale, key: key, fallback_locale: fallback_locale } if missing_log
        raw = lookup(locales[fallback_locale], key)
      end
      return "{missing:#{key}}" if raw.nil?

      if plural_hash?(raw)
        count = params.key?(:count) ? params[:count] : params['count']
        category = plural_category(locale, count.to_i)
        text = raw[category] || raw['other'] || raw.values.first
      else
        text = raw
      end
      interpolate(text, params)
    end

    def resolve_all_keys(locales)
      keys = flatten_leaves(locales['en']).keys
      unresolved = []
      missing_log = []
      resolved = 0
      SUPPORTED_LOCALES.each do |locale|
        keys.each do |key|
          params = {
            name: 'Test',
            count: 2,
            value: format_number(12.5, locale),
            project_name: 'Project',
            height: '1000 mm'
          }
          text = translate(locales, locale, key, params, missing_log: missing_log)
          if text.to_s.include?('{missing:') || text.to_s.match?(PLACEHOLDER_RE)
            unresolved << { locale: locale, key: key, result: text }
          else
            resolved += 1
          end
        end
      end
      {
        expected_count: keys.length * SUPPORTED_LOCALES.length,
        resolved_count: resolved,
        key_count: keys.length,
        unresolved: unresolved,
        missing_log_during_valid_resolution: missing_log
      }
    end

    def missing_and_fallback_probe(locales)
      temporary = {
        'en' => deep_clone(locales['en']),
        'ru' => deep_clone(locales['ru']),
        'uk' => deep_clone(locales['uk'])
      }
      temporary['ru']['ui'].delete('title')
      log = []
      fallback_text = translate(temporary, 'ru', 'ui.title', {}, missing_log: log)
      unknown_log = []
      unknown_text = translate(temporary, 'ru', 'ui.this_key_does_not_exist', {}, missing_log: unknown_log)
      {
        fallback_text: fallback_text,
        expected_english_fallback: temporary['en']['ui']['title'],
        missing_keys_logged: log,
        unknown_key_result: unknown_text,
        unknown_key_logged: unknown_log
      }
    end

    def test_pluralization(locales)
      numbers = [0, 1, 2, 3, 4, 5, 10, 11, 12, 13, 14, 20, 21, 22, 25, 100, 101, 111, 112, 1.5]
      expected_categories = {
        'ru' => {
          0 => 'many', 1 => 'one', 2 => 'few', 3 => 'few', 4 => 'few', 5 => 'many', 10 => 'many',
          11 => 'many', 12 => 'many', 13 => 'many', 14 => 'many', 20 => 'many', 21 => 'one',
          22 => 'few', 25 => 'many', 100 => 'many', 101 => 'one', 111 => 'many', 112 => 'many', 1.5 => 'other'
        },
        'uk' => {
          0 => 'many', 1 => 'one', 2 => 'few', 3 => 'few', 4 => 'few', 5 => 'many', 10 => 'many',
          11 => 'many', 12 => 'many', 13 => 'many', 14 => 'many', 20 => 'many', 21 => 'one',
          22 => 'few', 25 => 'many', 100 => 'many', 101 => 'one', 111 => 'many', 112 => 'many', 1.5 => 'other'
        },
        'en' => {
          0 => 'other', 1 => 'one', 2 => 'other', 3 => 'other', 4 => 'other', 5 => 'other', 10 => 'other',
          11 => 'other', 12 => 'other', 13 => 'other', 14 => 'other', 20 => 'other', 21 => 'other',
          22 => 'other', 25 => 'other', 100 => 'other', 101 => 'other', 111 => 'other', 112 => 'other', 1.5 => 'other'
        }
      }
      expected_texts = {
        'ru' => { 1 => '1 устройство', 2 => '2 устройства', 5 => '5 устройств', 21 => '21 устройство' },
        'uk' => { 1 => '1 пристрій', 2 => '2 пристрої', 5 => '5 пристроїв', 21 => '21 пристрій' },
        'en' => { 1 => '1 device', 2 => '2 devices', 5 => '5 devices', 21 => '21 devices' }
      }
      category_checks = []
      forms_non_empty = true
      text_checks = []
      SUPPORTED_LOCALES.each do |locale|
        numbers.each do |number|
          actual = plural_category(locale, number)
          expected = expected_categories[locale][number]
          category_checks << { locale: locale, number: number, expected: expected, actual: actual, ok: actual == expected }
        end
        expected_texts[locale].each do |number, expected_text|
          text = translate(locales, locale, 'ui.project_devices', { count: number })
          forms_non_empty &&= !text.to_s.empty?
          text_checks << { locale: locale, number: number, expected: expected_text, actual: text, ok: text == expected_text }
        end
      end
      {
        numbers: numbers,
        category_checks: category_checks,
        text_checks: text_checks,
        all_categories_match: category_checks.all? { |item| item[:ok] },
        all_forms_non_empty: forms_non_empty,
        all_expected_texts_match: text_checks.all? { |item| item[:ok] }
      }
    end

    def format_number(value, locale, precision = 2)
      negative = value.to_f < 0
      raw = format("%.#{precision}f", value.to_f.abs)
      integer_part, fraction_part = raw.split('.')
      thousands_sep = locale == 'en' ? ',' : NBSP
      decimal_sep = locale == 'en' ? '.' : ','
      grouped = integer_part.reverse.scan(/\d{1,3}/).join(thousands_sep).reverse
      text = precision.zero? ? grouped : "#{grouped}#{decimal_sep}#{fraction_part}"
      negative ? "-#{text}" : text
    end

    def format_date(date, locale)
      case locale
      when 'en'
        date.strftime('%m/%d/%Y')
      when 'ru', 'uk'
        date.strftime('%d.%m.%Y')
      else
        raise ArgumentError, "Unsupported locale: #{locale}"
      end
    end

    def format_unit(value, unit, locale, locales)
      key = unit == :mm ? 'ui.units.mm' : 'ui.units.area'
      translate(locales, locale, key, { value: format_number(value, locale) })
    end

    def format_area(value, locale, locales)
      translate(locales, locale, 'ui.units.area', { value: format_number(value, locale) })
    end

    def test_formatting(locales)
      date = Date.new(2026, 12, 26)
      expected = {
        numbers: {
          'en' => { 1234567.89 => '1,234,567.89', -1234.5 => '-1,234.50', 12.5 => '12.50', 0.0 => '0.00' },
          'ru' => { 1234567.89 => "1#{NBSP}234#{NBSP}567,89", -1234.5 => "-1#{NBSP}234,50", 12.5 => '12,50', 0.0 => '0,00' },
          'uk' => { 1234567.89 => "1#{NBSP}234#{NBSP}567,89", -1234.5 => "-1#{NBSP}234,50", 12.5 => '12,50', 0.0 => '0,00' }
        },
        dates: { 'en' => '12/26/2026', 'ru' => '26.12.2026', 'uk' => '26.12.2026' },
        units_mm: { 'en' => '1500.25 mm', 'ru' => "1#{NBSP}500,25 мм", 'uk' => "1#{NBSP}500,25 мм" }.transform_values do |_value|
          nil
        end
      }
      mismatches = []
      samples = { numbers: {}, dates: {}, units_mm: {}, areas: {} }
      SUPPORTED_LOCALES.each do |locale|
        expected[:numbers][locale].each do |value, expected_text|
          actual = format_number(value, locale)
          samples[:numbers][locale] ||= []
          samples[:numbers][locale] << { value: value, actual: actual, expected: expected_text }
          mismatches << { type: 'number', locale: locale, value: value, expected: expected_text, actual: actual } unless actual == expected_text
        end
        actual_date = format_date(date, locale)
        samples[:dates][locale] = actual_date
        mismatches << { type: 'date', locale: locale, expected: expected[:dates][locale], actual: actual_date } unless actual_date == expected[:dates][locale]
        actual_unit = format_unit(1500.25, :mm, locale, locales)
        expected_unit = locale == 'en' ? '1,500.25 mm' : "1#{NBSP}500,25 мм"
        samples[:units_mm][locale] = actual_unit
        mismatches << { type: 'unit', locale: locale, expected: expected_unit, actual: actual_unit } unless actual_unit == expected_unit
        actual_area = format_area(45.5, locale, locales)
        expected_area = locale == 'en' ? '45.50 m²' : '45,50 м²'
        samples[:areas][locale] = actual_area
        mismatches << { type: 'area', locale: locale, expected: expected_area, actual: actual_area } unless actual_area == expected_area
      end
      {
        all_match: mismatches.empty?,
        mismatches: mismatches,
        samples: samples,
        locale_rules: {
          decimal_separator: { 'en' => '.', 'ru' => ',', 'uk' => ',' },
          thousands_separator: { 'en' => ',', 'ru' => NBSP, 'uk' => NBSP },
          date_pattern: { 'en' => 'MM/DD/YYYY', 'ru' => 'DD.MM.YYYY', 'uk' => 'DD.MM.YYYY' }
        }
      }
    end

    def create_annotations(model, locales)
      project_names = { 'ru' => 'Дом', 'uk' => 'Дім', 'en' => 'House' }
      greeting_names = { 'ru' => 'Иван', 'uk' => 'Іван', 'en' => 'John' }
      items = []
      index = 0
      TestHelpers.assert(model.entities.respond_to?(:add_text), 'Model#entities.add_text is unavailable')
      SUPPORTED_LOCALES.each do |locale|
        project_name = project_names[locale]
        plan_text = translate(locales, locale, 'ui.annotation.plan_title', { project_name: project_name })
        height_text = format_unit(1200.0, :mm, locale, locales)
        wall_text = translate(locales, locale, 'ui.annotation.wall_note', { height: height_text })
        greeting_text = translate(locales, locale, 'ui.greeting', { name: greeting_names[locale] })

        [plan_text, wall_text, greeting_text].each do |text|
          point = Geom::Point3d.new(index * 300.mm, (index % 3) * 300.mm, 0)
          entity = model.entities.add_text(text, point)
          items << {
            index: index,
            locale: locale,
            text: text,
            persistent_id: entity.respond_to?(:persistent_id) ? entity.persistent_id : nil
          }
          index += 1
        end
      end
      {
        placement: 'model.entities (top level)',
        texts: items,
        api_add_text_available: true
      }
    end

    def display_items(locales, annotations)
      greeting_names = { 'ru' => 'Иван', 'uk' => 'Іван', 'en' => 'John' }
      items = []
      SUPPORTED_LOCALES.each do |locale|
        items << { id: "title-#{locale}", group: 'title', locale: locale, expected: translate(locales, locale, 'ui.title') }
        items << {
          id: "greeting-#{locale}", group: 'greeting', locale: locale,
          expected: translate(locales, locale, 'ui.greeting', { name: greeting_names[locale] })
        }
        [1, 2, 5, 21].each do |count|
          items << {
            id: "plural-#{locale}-#{count}", group: 'plural', locale: locale, count: count,
            expected: translate(locales, locale, 'ui.project_devices', { count: count })
          }
        end
        items << { id: "number-#{locale}", group: 'number', locale: locale, expected: format_number(1234567.89, locale) }
        items << { id: "date-#{locale}", group: 'date', locale: locale, expected: format_date(Date.new(2026, 12, 26), locale) }
        items << { id: "unit-#{locale}", group: 'unit', locale: locale, expected: format_unit(1500.25, :mm, locale, locales) }
        items << { id: "area-#{locale}", group: 'area', locale: locale, expected: format_area(45.5, locale, locales) }
        items << { id: "special-#{locale}", group: 'special', locale: locale, expected: translate(locales, locale, 'ui.special') }
      end
      annotations[:texts].each do |item|
        items << {
          id: "annotation-#{item[:index]}", group: 'annotation', locale: item[:locale],
          expected: item[:text]
        }
      end
      items
    end

    def open_display_dialog(locales, annotations)
      items = display_items(locales, annotations)
      @display_items = items
      dialog = UI::HtmlDialog.new(
        dialog_title: 'ElectroPro Prototype P-12 Localization',
        preferences_key: 'ElectroProPrototypeP12Localization',
        resizable: true,
        width: 820,
        height: 760
      )
      dialog.set_file(File.join(__dir__, 'dialog.html'))

      dialog.add_action_callback('p12_get_data') do |_action_context, payload_json|
        request = parse_json(payload_json)
        payload = {
          request_id: request['request_id'],
          items: items,
          user_agent: 'CEF/HtmlDialog'
        }
        script = "window.__p12Render(#{JSON.generate(payload)});"
        dialog.execute_script(script)
      rescue StandardError => e
        ResultHelpers.append_log(File.join(@run_dir, 'localization.log'), "p12_get_data error: #{e.class}: #{e.message}")
      end

      dialog.add_action_callback('p12_report') do |_action_context, payload_json|
        report = parse_json(payload_json)
        handle_display_report(report)
        begin
          dialog.execute_script("window.__p12Ack(#{JSON.generate(received: true)});")
        rescue StandardError
          nil
        end
      end

      @dialog = dialog
      dialog.show
      dialog
    end

    def handle_display_report(report)
      return if @finalized

      @finalized = true
      @data[:visual_display_check] = {
        status: 'reported_by_dom',
        dom_report: report,
        note: 'DOM text equality is automated; visual glyph rendering must be confirmed by screenshot.'
      }
      ResultHelpers.write_json(File.join(@run_dir, 'display_result.json'), report)
      TestHelpers.create_check(@checks, 'HtmlDialog DOM renders all RU/UK/EN sample strings exactly') do
        total = report['total'].to_i
        passed = report['passed'].to_i
        failures = report['failures'] || []
        TestHelpers.assert(total > 0, 'No display items reported')
        TestHelpers.assert_equal(total, passed, "DOM display failures: #{failures.inspect}")
        TestHelpers.assert(failures.empty?, 'DOM display reported failures')
        { total: total, passed: passed, failures: failures }
      end
      ResultHelpers.write_run_result('P-12_localization', @run_dir, @checks, @data)
      ResultHelpers.output("P-12 display report received; result.json updated")
    rescue StandardError => e
      ResultHelpers.append_log(File.join(@run_dir, 'localization.log'), "handle_display_report error: #{e.class}: #{e.message}")
    end

    def parse_json(value)
      return value if value.is_a?(Hash)
      return {} if value.nil? || value.to_s.empty?

      JSON.parse(value)
    rescue JSON::ParserError
      {}
    end
  end
end

unless ENV['ELECTROPRO_PROTO_NO_AUTORUN'] == '1'
  ElectroProPrototype::P12Localization.run
end
