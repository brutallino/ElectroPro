# frozen_string_literal: true

module ElectroPro
  ROOT_PATH = File.expand_path('..', __dir__)

  class << self
    def root_path(*parts)
      File.join(ROOT_PATH, *parts)
    end

    def localization
      @localization ||= Localization::Catalog.new
    end
  end
end

require_relative 'electropro/version'
require_relative 'electropro/errors'
require_relative 'electropro/domain/uuid'
require_relative 'electropro/domain/json_compatible'
require_relative 'electropro/domain/validations'
require_relative 'electropro/domain/value_objects'
require_relative 'electropro/domain/entity'
require_relative 'electropro/domain/project'
require_relative 'electropro/domain/spatial'
require_relative 'electropro/domain/spatial_hierarchy_validator'
require_relative 'electropro/localization'
require_relative 'electropro/bootstrap'
require_relative 'electropro/ui/dialog'
