# frozen_string_literal: true

module ElectroPro
  module Domain
    class Building < Entity
      attr_reader :name, :description

      def initialize(project_uuid:, name:, description: nil, properties: {}, **common)
        super(project_uuid: project_uuid, entity_type: 'building', properties: properties, **common)
        @name = Validations.string!(name, field: 'name')
        @description = Validations.optional_string!(description, field: 'description')
      end

      def to_h
        common_fields.merge('name' => @name, 'description' => @description)
      end
    end

    class Floor < Entity
      attr_reader :building_uuid, :name, :elevation_mm, :sort_order

      def initialize(project_uuid:, building_uuid:, name:, elevation_mm: 0.0, sort_order: 0, properties: {}, **common)
        super(project_uuid: project_uuid, entity_type: 'floor', properties: properties, **common)
        @building_uuid = Validations.uuid!(building_uuid, field: 'building_uuid')
        @name = Validations.string!(name, field: 'name')
        @elevation_mm = Validations.finite_number!(elevation_mm, field: 'elevation_mm')
        @sort_order = Validations.integer!(sort_order, field: 'sort_order', min: 0)
      end

      def to_h
        common_fields.merge(
          'building_uuid' => @building_uuid,
          'name' => @name,
          'elevation_mm' => @elevation_mm,
          'sort_order' => @sort_order
        )
      end
    end

    class Zone < Entity
      attr_reader :floor_uuid, :name, :zone_type

      def initialize(project_uuid:, floor_uuid:, name:, zone_type:, properties: {}, **common)
        super(project_uuid: project_uuid, entity_type: 'zone', properties: properties, **common)
        @floor_uuid = Validations.uuid!(floor_uuid, field: 'floor_uuid')
        @name = Validations.string!(name, field: 'name')
        @zone_type = Validations.string!(zone_type, field: 'zone_type')
      end

      def to_h
        common_fields.merge(
          'floor_uuid' => @floor_uuid,
          'name' => @name,
          'zone_type' => @zone_type
        )
      end
    end

    class Space < Entity
      attr_reader :floor_uuid, :name, :number, :purpose, :area_m2

      def initialize(
        project_uuid:,
        floor_uuid:,
        name:,
        number: nil,
        purpose: nil,
        area_m2: nil,
        properties: {},
        **common
      )
        super(project_uuid: project_uuid, entity_type: 'space', properties: properties, **common)
        @floor_uuid = Validations.uuid!(floor_uuid, field: 'floor_uuid')
        @name = Validations.string!(name, field: 'name')
        @number = Validations.optional_string!(number, field: 'number')
        @purpose = Validations.optional_string!(purpose, field: 'purpose')
        @area_m2 = area_m2.nil? ? nil : Validations.finite_number!(area_m2, field: 'area_m2', min: 0.0)
      end

      def to_h
        common_fields.merge(
          'floor_uuid' => @floor_uuid,
          'name' => @name,
          'number' => @number,
          'purpose' => @purpose,
          'area_m2' => @area_m2
        )
      end
    end

    class ZoneSpace < Entity
      attr_reader :zone_uuid, :space_uuid

      def initialize(project_uuid:, zone_uuid:, space_uuid:, properties: {}, **common)
        super(project_uuid: project_uuid, entity_type: 'zone_space', properties: properties, **common)
        @zone_uuid = Validations.uuid!(zone_uuid, field: 'zone_uuid')
        @space_uuid = Validations.uuid!(space_uuid, field: 'space_uuid')
      end

      def to_h
        common_fields.merge('zone_uuid' => @zone_uuid, 'space_uuid' => @space_uuid)
      end
    end
  end
end
