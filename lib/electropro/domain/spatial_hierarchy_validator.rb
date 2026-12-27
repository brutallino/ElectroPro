# frozen_string_literal: true

module ElectroPro
  module Domain
    class SpatialHierarchyValidator
      attr_reader :project, :buildings, :floors, :zones, :spaces, :zone_spaces

      def initialize(project:, buildings: [], floors: [], zones: [], spaces: [], zone_spaces: [])
        @project = project
        @buildings = Array(buildings)
        @floors = Array(floors)
        @zones = Array(zones)
        @spaces = Array(spaces)
        @zone_spaces = Array(zone_spaces)
      end

      def valid?
        violations.empty?
      end

      def violations
        result = []
        all_records = buildings + floors + zones + spaces + zone_spaces
        result.concat(project_mismatches(all_records))
        result.concat(duplicate_identity_violations(all_records))

        active_buildings = index_active(buildings)
        active_floors = index_active(floors)
        active_zones = index_active(zones)
        active_spaces = index_active(spaces)

        floors.reject(&:deleted?).each do |floor|
          unless active_buildings.key?(floor.building_uuid)
            result << violation(
              'SPATIAL_INVALID_PARENT',
              'building_uuid',
              "Floor #{floor.entity_uuid} references missing or deleted Building #{floor.building_uuid}",
              floor.entity_uuid
            )
          end
        end

        (zones + spaces).reject(&:deleted?).each do |record|
          unless active_floors.key?(record.floor_uuid)
            result << violation(
              'SPATIAL_INVALID_PARENT',
              'floor_uuid',
              "#{record.entity_type.capitalize} #{record.entity_uuid} references missing or deleted Floor #{record.floor_uuid}",
              record.entity_uuid
            )
          end
        end

        active_zone_spaces = zone_spaces.reject(&:deleted?)
        active_zone_spaces.each do |link|
          zone = active_zones[link.zone_uuid]
          space = active_spaces[link.space_uuid]
          if zone.nil? || space.nil?
            result << violation(
              'SPATIAL_INVALID_PARENT',
              zone.nil? ? 'zone_uuid' : 'space_uuid',
              "ZoneSpace #{link.entity_uuid} references missing or deleted #{zone.nil? ? 'Zone' : 'Space'}",
              link.entity_uuid
            )
            next
          end

          if zone.floor_uuid != space.floor_uuid
            result << violation(
              'SPATIAL_ZONE_SPACE_FLOOR_MISMATCH',
              'floor_uuid',
              "ZoneSpace #{link.entity_uuid} links Zone #{zone.entity_uuid} and Space #{space.entity_uuid} from different floors",
              link.entity_uuid
            )
          end
        end

        active_zone_spaces.group_by { |link| [link.zone_uuid, link.space_uuid] }.each_value do |links|
          next if links.length == 1

          result << violation(
            'DOMAIN_INVARIANT_VIOLATION',
            'zone_uuid',
            "Duplicate active ZoneSpace pair (#{links.first.zone_uuid}, #{links.first.space_uuid})",
            links.first.entity_uuid,
            zone_space_uuids: links.map(&:entity_uuid)
          )
        end

        result
      end

      def validate!
        found = violations
        return true if found.empty?

        first = found.first
        raise ElectroPro::Errors::ValidationError.new(
          first[:message],
          code: first[:code],
          details: {
            field: first[:field],
            entity_uuid: first[:entity_uuid],
            violations: found
          }
        )
      end

      private

      def project_mismatches(records)
        records.each_with_object([]) do |record, result|
          next if record.project_uuid == project.project_uuid

          result << violation(
            'DOMAIN_INVARIANT_VIOLATION',
            'project_uuid',
            "Entity #{record.entity_uuid} belongs to a different project",
            record.entity_uuid
          )
        end
      end

      def duplicate_identity_violations(records)
        records.group_by(&:entity_uuid).each_with_object([]) do |(uuid, list), result|
          next if list.length == 1

          result << violation(
            'DOMAIN_DUPLICATE_ENTITY',
            'entity_uuid',
            "Duplicate entity_uuid #{uuid}",
            uuid,
            entity_types: list.map(&:entity_type)
          )
        end
      end

      def index_active(records)
        records.reject(&:deleted?).each_with_object({}) { |record, index| index[record.entity_uuid] = record }
      end

      def violation(code, field, message, entity_uuid, extra = {})
        {
          code: code,
          field: field,
          message: message,
          entity_uuid: entity_uuid
        }.merge(extra)
      end
    end
  end
end
