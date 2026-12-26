# frozen_string_literal: true

require 'sketchup.rb'

module ElectroProPrototypeP01Registrar
  EXTENSION_NAME = 'ElectroPro Prototype P-01'
  EXTENSION_PATH = File.join(__dir__, 'electropro_prototype_p01', 'main.rb')

  unless file_loaded?(__FILE__)
    extension = SketchupExtension.new(EXTENSION_NAME, EXTENSION_PATH)
    extension.version = '1.0.0'
    extension.creator = 'ElectroPro Phase 0.8'
    extension.description = 'Minimal SketchUp API environment and HtmlDialog bridge prototype.'
    Sketchup.register_extension(extension, true)
    file_loaded(__FILE__)
  end
end
