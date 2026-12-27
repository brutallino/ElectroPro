# frozen_string_literal: true

module ElectroPro
  module Domain
    class Entity
      attr_reader :project_uuid, :entity_uuid, :entity_type, :schema_version, :revision,
                  :created_at, :updated_at, :deleted, :deleted_at, :deleted_revision, :properties

      def initialize(
        project_uuid:,
        entity_type:,
        entity_uuid: UUID.generate,
        schema_version: 1,
        revision: 0,
        created_at: nil,
        updated_at: nil,
        deleted: false,
        deleted_at: nil,
        deleted_revision: nil,
        properties: {}
      )
        @project_uuid = Validations.uuid!(project_uuid, field: 'project_uuid')
        @entity_uuid = Validations.uuid!(entity_uuid, field: 'entity_uuid')
        @entity_type = Validations.string!(entity_type, field: 'entity_type')
        @schema_version = Validations.integer!(schema_version, field: 'schema_version', min: 1)
        @revision = Validations.integer!(revision, field: 'revision', min: 0)

        now = Validations.now_utc
        @created_at = Validations.timestamp!(created_at || now, field: 'created_at')
        @updated_at = Validations.timestamp!(updated_at || @created_at, field: 'updated_at')
        Validations.not_before!(@updated_at, @created_at)

        @deleted = Validations.boolean!(deleted, field: 'deleted')
        if @deleted
          @deleted_at = Validations.timestamp!(deleted_at, field: 'deleted_at')
          @deleted_revision = Validations.integer!(deleted_revision, field: 'deleted_revision', min: 0)
        else
          unless deleted_at.nil? && deleted_revision.nil?
            raise Validations.validation_error('Active entity must not have tombstone fields', 'deleted')
          end

          @deleted_at = nil
          @deleted_revision = nil
        end

        @properties = Validations.json_object!(properties, field: 'properties')
      end

      def deleted?
        @deleted
      end

      def active?
        !@deleted
      end

      def to_h
        common_fields.dup
      end

      protected

      def common_fields
        {
          'project_uuid' => @project_uuid,
          'entity_uuid' => @entity_uuid,
          'entity_type' => @entity_type,
          'schema_version' => @schema_version,
          'revision' => @revision,
          'created_at' => @created_at,
          'updated_at' => @updated_at,
          'deleted' => @deleted,
          'deleted_at' => @deleted_at,
          'deleted_revision' => @deleted_revision,
          'properties' => @properties
        }
      end
    end
  end
end
