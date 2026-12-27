# frozen_string_literal: true

module ElectroPro
  module Domain
    module ValueObjects
      class Point3Mm
        attr_reader :x, :y, :z

        def initialize(x: 0.0, y: 0.0, z: 0.0)
          @x = Validations.finite_number!(x, field: 'x')
          @y = Validations.finite_number!(y, field: 'y')
          @z = Validations.finite_number!(z, field: 'z')
        end

        def self.coerce(value, field: 'origin_mm')
          return value if value.is_a?(self)

          unless value.is_a?(Hash)
            raise Validations.validation_error("#{field} must be a Point3Mm or {x,y,z} object", field)
          end

          extra_keys = value.keys.map(&:to_s) - %w[x y z]
          unless extra_keys.empty?
            raise Validations.validation_error("#{field} contains unsupported coordinates: #{extra_keys.join(', ')}", field)
          end

          coords = %w[x y z].map do |key|
            if value.key?(key)
              value[key]
            elsif value.key?(key.to_sym)
              value[key.to_sym]
            else
              raise Validations.validation_error("#{field}.#{key} is required", "#{field}.#{key}")
            end
          end

          new(x: coords[0], y: coords[1], z: coords[2])
        end

        def to_h
          { 'x' => @x, 'y' => @y, 'z' => @z }
        end

        def ==(other)
          other.is_a?(self.class) && to_h == other.to_h
        end
        alias eql? ==

        def hash
          [self.class, @x, @y, @z].hash
        end

        def inspect
          "#<#{self.class} x=#{@x} y=#{@y} z=#{@z}>"
        end
      end
    end
  end
end
