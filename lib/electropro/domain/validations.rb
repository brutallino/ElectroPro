# frozen_string_literal: true

require 'time'

module ElectroPro
  module Domain
    module Validations
      module_function

      def now_utc
        Time.now.utc.iso8601
      end

      def uuid!(value, field:)
        return value if UUID.valid?(value)

        raise validation_error("#{field} must be a canonical lowercase UUID v4 string", field)
      end

      def optional_uuid!(value, field:)
        return nil if value.nil?

        uuid!(value, field: field)
      end

      def timestamp!(value, field:)
        unless value.is_a?(String)
          raise validation_error("#{field} must be a UTC ISO-8601 string", field)
        end

        parsed = Time.iso8601(value).utc
        unless parsed.iso8601 == value
          raise validation_error("#{field} must be a canonical UTC ISO-8601 timestamp", field)
        end

        value
      rescue ArgumentError
        raise validation_error("#{field} must be a valid UTC ISO-8601 timestamp", field)
      end

      def not_before!(updated_at, created_at, updated_field: 'updated_at', created_field: 'created_at')
        if Time.iso8601(updated_at) < Time.iso8601(created_at)
          raise validation_error("#{updated_field} must not be earlier than #{created_field}", updated_field)
        end

        updated_at
      end

      def string!(value, field:, allow_empty: false)
        unless value.is_a?(String) && (allow_empty || !value.strip.empty?)
          raise validation_error("#{field} must be a non-empty string", field)
        end

        value
      end

      def optional_string!(value, field:, allow_empty: true)
        return nil if value.nil?

        string!(value, field: field, allow_empty: allow_empty)
      end

      def boolean!(value, field:)
        return value if value == true || value == false

        raise validation_error("#{field} must be true or false", field)
      end

      def integer!(value, field:, min: nil)
        unless value.is_a?(Integer)
          raise validation_error("#{field} must be an integer", field)
        end
        if min && value < min
          raise validation_error("#{field} must be >= #{min}", field)
        end

        value
      end

      def finite_number!(value, field:, min: nil)
        unless value.is_a?(Numeric) && value.to_f.finite?
          raise validation_error("#{field} must be a finite number", field)
        end

        number = value.to_f
        if min && number < min
          raise validation_error("#{field} must be >= #{min}", field)
        end

        number
      end

      def json_object!(value, field:)
        unless value.is_a?(Hash)
          raise validation_error("#{field} must be a JSON-compatible object", field)
        end

        JsonCompatible.validate!(value, path: field)
      end

      def validation_error(message, field)
        ElectroPro::Errors::ValidationError.new(
          message,
          code: 'DOMAIN_INVARIANT_VIOLATION',
          details: { field: field }
        )
      end
    end
  end
end
