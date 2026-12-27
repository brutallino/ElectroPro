# frozen_string_literal: true

module ElectroPro
  module Errors
    class Error < StandardError
      attr_reader :code, :details

      def initialize(message, code: 'ELECTROPRO_ERROR', details: {})
        super(message)
        @code = code
        @details = details
      end
    end

    class ValidationError < Error
      def initialize(message, code: 'DOMAIN_INVARIANT_VIOLATION', details: {})
        super(message, code: code, details: details)
      end
    end
  end
end
