# frozen_string_literal: true

module ElectroPro
  module Domain
    module JsonCompatible
      module_function

      def validate!(value, path: 'properties')
        case value
        when nil, true, false, String, Integer
          value
        when Float
          raise validation_error("#{path} must be a finite number", path) unless value.finite?

          value
        when Array
          value.each_with_index do |item, index|
            validate!(item, path: "#{path}[#{index}]")
          end
          value
        when Hash
          value.each do |key, item|
            unless key.is_a?(String)
              raise validation_error("#{path} must use string keys", path)
            end

            validate!(item, path: "#{path}.#{key}")
          end
          value
        else
          raise validation_error("#{path} contains a non-JSON-compatible #{value.class}", path)
        end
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
