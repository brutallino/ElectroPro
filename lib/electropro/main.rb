# frozen_string_literal: true

require 'sketchup.rb'
require_relative '../electropro'

module ElectroPro
  module Main
    module_function

    def install!
      return true if @installed

      localization = ElectroPro.localization
      dialog = ElectroPro::UI::Dialog.new(
        ui: ::UI,
        html_dialog_class: ::UI::HtmlDialog,
        html_path: ElectroPro.root_path('ui', 'dialog.html'),
        title: localization.translate('en', 'ui.dialog.title')
      )
      ElectroPro::Bootstrap.install_ui!(
        ui: ::UI,
        command_class: ::UI::Command,
        toolbar_class: ::UI::Toolbar,
        dialog: dialog,
        localization: localization,
        locale: 'en'
      )
      @installed = true
      dialog
    end
  end
end

unless file_loaded?(__FILE__)
  ElectroPro::Main.install!
  file_loaded(__FILE__)
end
