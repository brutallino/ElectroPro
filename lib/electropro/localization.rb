# frozen_string_literal: true

require 'json'

module ElectroPro
  module Localization
    SUPPORTED_LOCALES = %w[ru uk en].freeze
    FALLBACK_LOCALE = 'en'

    class Catalog
      attr_reader :resource_dir

      def initialize(resource_dir: ElectroPro.root_path('locales'))
        @resource_dir = resource_dir
        @cache = {}
      end

      def supported_locales
        SUPPORTED_LOCALES.dup
      end

      def translate(locale, key, params = {})
        effective_locale = normalize_locale(locale)
        template = lookup(effective_locale, key)
        template = lookup(FALLBACK_LOCALE, key) if template.nil?
        raise missing_key_error(effective_locale, key) if template.nil?
        raise type_error(effective_locale, key, 'string') unless template.is_a?(String)

        interpolate(template, params)
      end

      def plural(locale, key, count, params = {})
        effective_locale = normalize_locale(locale)
        forms = lookup(effective_locale, key)
        forms = lookup(FALLBACK_LOCALE, key) if forms.nil?
        raise missing_key_error(effective_locale, key) if forms.nil?
        raise type_error(effective_locale, key, 'object') unless forms.is_a?(Hash)

        form = plural_form(effective_locale, count)
        template = forms[form] || forms['other']
        if template.nil?
          fallback = lookup(FALLBACK_LOCALE, key)
          if fallback.is_a?(Hash)
            template = fallback[form] || fallback['other']
          end
        end
        raise missing_key_error(effective_locale, "#{key}.#{form}") if template.nil?
        raise type_error(effective_locale, "#{key}.#{form}", 'string') unless template.is_a?(String)

        interpolate(template, params.merge(count: count))
      end

      def reload!
        @cache.clear
      end

      private

      def normalize_locale(locale)
        code = locale.to_s
        SUPPORTED_LOCALES.include?(code) ? code : FALLBACK_LOCALE
      end

      def lookup(locale, key)
        data = load_locale(locale)
        key.to_s.split('.').reduce(data) do |node, part|
          return nil unless node.is_a?(Hash)

          node[part]
        end
      end

      def load_locale(locale)
        @cache[locale] ||= begin
          path = File.join(resource_dir, "#{locale}.json")
          unless File.file?(path)
            raise ElectroPro::Errors::ValidationError.new(
              "Localization resource not found: #{path}",
              code: 'LOCALIZATION_RESOURCE_MISSING',
              details: { locale: locale, path: path }
            )
          end

          parsed = JSON.parse(File.read(path, encoding: 'UTF-8'))
          unless parsed.is_a?(Hash)
            raise ElectroPro::Errors::ValidationError.new(
              "Localization resource must be an object: #{path}",
              code: 'LOCALIZATION_RESOURCE_INVALID',
              details: { locale: locale, path: path }
            )
          end

          parsed
        end
      end

      def interpolate(template, params)
        normalized = params.transform_keys(&:to_s)
        template.gsub(/\{([a-zA-Z0-9_]+)\}/) do |placeholder|
          key = Regexp.last_match(1)
          unless normalized.key?(key)
            raise KeyError, "Missing interpolation parameter #{key.inspect} for #{placeholder}"
          end

          normalized[key].to_s
        end
      end

      def plural_form(locale, count)
        number = count.to_i.abs
        if locale == 'en'
          return number == 1 ? 'one' : 'other'
        end

        mod10 = number % 10
        mod100 = number % 100
        return 'one' if mod10 == 1 && mod100 != 11
        return 'few' if mod10.between?(2, 4) && !mod100.between?(12, 14)
        return 'many' if mod10.zero? || mod10.between?(5, 9) || mod100.between?(11, 14)

        'other'
      end

      def missing_key_error(locale, key)
        ElectroPro::Errors::ValidationError.new(
          "Missing localization key #{key} for locale #{locale}",
          code: 'LOCALIZATION_KEY_MISSING',
          details: { locale: locale, key: key }
        )
      end

      def type_error(locale, key, expected)
        ElectroPro::Errors::ValidationError.new(
          "Localization key #{key} for locale #{locale} must be a #{expected}",
          code: 'LOCALIZATION_RESOURCE_INVALID',
          details: { locale: locale, key: key, expected: expected }
        )
      end
    end
  end
end
