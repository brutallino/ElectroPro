# frozen_string_literal: true

module ElectroPro
  module Domain
    class Project
      SUPPORTED_LOCALES = %w[ru uk en].freeze
      UNITS = 'mm'

      attr_reader :project_uuid, :schema_version, :revision, :created_at, :updated_at,
                  :app_version, :locale, :units, :active_standards_profile_uuid,
                  :origin_mm, :axes, :settings

      def initialize(
        project_uuid: UUID.generate,
        schema_version: 1,
        revision: 0,
        created_at: nil,
        updated_at: nil,
        app_version: ElectroPro::VERSION,
        locale: 'en',
        units: UNITS,
        active_standards_profile_uuid: nil,
        origin_mm: nil,
        axes: {},
        settings: {}
      )
        @project_uuid = Validations.uuid!(project_uuid, field: 'project_uuid')
        @schema_version = Validations.integer!(schema_version, field: 'schema_version', min: 1)
        @revision = Validations.integer!(revision, field: 'revision', min: 0)
        @app_version = Validations.string!(app_version, field: 'app_version')

        now = Validations.now_utc
        @created_at = Validations.timestamp!(created_at || now, field: 'created_at')
        @updated_at = Validations.timestamp!(updated_at || @created_at, field: 'updated_at')
        Validations.not_before!(@updated_at, @created_at)

        @locale = locale.to_s
        unless SUPPORTED_LOCALES.include?(@locale)
          raise Validations.validation_error("locale must be one of: #{SUPPORTED_LOCALES.join(', ')}", 'locale')
        end

        @units = units.to_s
        unless @units == UNITS
          raise Validations.validation_error("units must be #{UNITS}", 'units')
        end

        @active_standards_profile_uuid = Validations.optional_uuid!(
          active_standards_profile_uuid,
          field: 'active_standards_profile_uuid'
        )
        @origin_mm = origin_mm.nil? ? ValueObjects::Point3Mm.new : ValueObjects::Point3Mm.coerce(origin_mm)
        @axes = Validations.json_object!(axes, field: 'axes')
        @settings = Validations.json_object!(settings, field: 'settings')
      end

      def to_h
        {
          'project_uuid' => @project_uuid,
          'schema_version' => @schema_version,
          'revision' => @revision,
          'created_at' => @created_at,
          'updated_at' => @updated_at,
          'app_version' => @app_version,
          'locale' => @locale,
          'units' => @units,
          'active_standards_profile_uuid' => @active_standards_profile_uuid,
          'origin_mm' => @origin_mm.to_h,
          'axes' => @axes,
          'settings' => @settings
        }
      end
    end
  end
end
