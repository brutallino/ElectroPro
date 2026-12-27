# frozen_string_literal: true

require 'sketchup.rb'
require_relative 'lib/electropro'

unless file_loaded?(__FILE__)
  ElectroPro::Bootstrap.register!(
    sketchup: Sketchup,
    extension_class: SketchupExtension,
    extension_path: File.join(__dir__, 'lib', 'electropro', 'main.rb')
  )
  file_loaded(__FILE__)
end
