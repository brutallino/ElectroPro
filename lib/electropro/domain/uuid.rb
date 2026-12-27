# frozen_string_literal: true

require 'securerandom'

module ElectroPro
  module Domain
    module UUID
      V4_PATTERN = /\A[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\z/.freeze

      module_function

      def generate
        SecureRandom.uuid.downcase
      end

      def valid?(value)
        value.is_a?(String) && V4_PATTERN.match?(value)
      end
    end
  end
end
