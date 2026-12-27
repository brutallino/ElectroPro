# frozen_string_literal: true

require_relative 'test_helper'
require 'tmpdir'
require 'fileutils'

class LocalizationTest < Minitest::Test
  def setup
    @catalog = ElectroPro::Localization::Catalog.new
  end

  def test_supported_locales_are_ru_uk_en
    assert_equal %w[ru uk en], @catalog.supported_locales
  end

  def test_translates_ui_strings_in_all_supported_locales
    assert_equal 'Phase 1 UI skeleton', @catalog.translate('en', 'ui.dialog.subtitle')
    assert_equal 'Каркас интерфейса Phase 1', @catalog.translate('ru', 'ui.dialog.subtitle')
    assert_equal 'Каркас інтерфейсу Phase 1', @catalog.translate('uk', 'ui.dialog.subtitle')
  end

  def test_interpolates_parameters
    assert_equal 'Ada item', @catalog.translate('en', 'items.count.one', count: 'Ada')
  end

  def test_pluralization_rules_for_english_russian_and_ukrainian
    assert_equal '1 item', @catalog.plural('en', 'items.count', 1)
    assert_equal '2 items', @catalog.plural('en', 'items.count', 2)

    assert_equal '1 элемент', @catalog.plural('ru', 'items.count', 1)
    assert_equal '2 элемента', @catalog.plural('ru', 'items.count', 2)
    assert_equal '5 элементов', @catalog.plural('ru', 'items.count', 5)
    assert_equal '21 элемент', @catalog.plural('ru', 'items.count', 21)
    assert_equal '11 элементов', @catalog.plural('ru', 'items.count', 11)

    assert_equal '1 елемент', @catalog.plural('uk', 'items.count', 1)
    assert_equal '3 елементи', @catalog.plural('uk', 'items.count', 3)
    assert_equal '5 елементів', @catalog.plural('uk', 'items.count', 5)
  end

  def test_unknown_locale_and_missing_key_fall_back_to_english
    assert_equal 'Phase 1 UI skeleton', @catalog.translate('de', 'ui.dialog.subtitle')

    Dir.mktmpdir('electropro-locales') do |dir|
      File.write(File.join(dir, 'en.json'), JSON.generate('only' => 'English fallback'))
      File.write(File.join(dir, 'ru.json'), JSON.generate({}))
      File.write(File.join(dir, 'uk.json'), JSON.generate({}))
      catalog = ElectroPro::Localization::Catalog.new(resource_dir: dir)

      assert_equal 'English fallback', catalog.translate('ru', 'only')
      assert_raises(ElectroPro::Errors::ValidationError) { catalog.translate('ru', 'missing') }
    end
  end

  def test_locale_resources_have_complete_matching_keys_placeholders_and_plural_forms
    locale_dir = ElectroPro.root_path('locales')
    english = JSON.parse(File.read(File.join(locale_dir, 'en.json'), encoding: 'UTF-8'))
    required_plural_forms = {
      'en' => %w[one other],
      'ru' => %w[one few many other],
      'uk' => %w[one few many other]
    }

    %w[ru uk].each do |locale|
      localized = JSON.parse(File.read(File.join(locale_dir, "#{locale}.json"), encoding: 'UTF-8'))
      validate_locale_node(english, localized, locale, '', required_plural_forms)
    end
  end

  private

  def validate_locale_node(english, localized, locale, path, required_plural_forms)
    if plural_object?(english) || plural_object?(localized)
      assert localized.is_a?(Hash), "#{locale}.#{path} must be a plural object"
      assert english.is_a?(Hash), "en.#{path} must be a plural object"
      required_plural_forms.fetch(locale).each do |form|
        assert localized.key?(form), "#{locale}.#{path} missing plural form #{form}"
        assert_equal placeholders(english['other']), placeholders(localized[form]),
                     "#{locale}.#{path}.#{form} placeholder mismatch"
      end
      assert localized.keys.all? { |key| required_plural_forms.fetch(locale).include?(key) },
             "#{locale}.#{path} has unexpected plural forms: #{localized.keys.inspect}"
      return
    end

    if english.is_a?(Hash)
      assert localized.is_a?(Hash), "#{locale}.#{path} must be an object"
      assert_equal english.keys.sort, localized.keys.sort, "#{locale}.#{path} key mismatch"
      english.each do |key, value|
        child_path = path.empty? ? key : "#{path}.#{key}"
        validate_locale_node(value, localized.fetch(key), locale, child_path, required_plural_forms)
      end
    else
      assert_equal english.class, localized.class, "#{locale}.#{path} type mismatch"
      assert_equal placeholders(english), placeholders(localized), "#{locale}.#{path} placeholder mismatch"
    end
  end

  def plural_object?(value)
    value.is_a?(Hash) && !value.empty? &&
      value.keys.all? { |key| %w[one few many other].include?(key) }
  end

  def placeholders(value)
    return [] unless value.is_a?(String)

    value.scan(/\{([a-zA-Z0-9_]+)\}/).flatten.sort
  end
end
