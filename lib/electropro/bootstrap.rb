# frozen_string_literal: true

module ElectroPro
  module Bootstrap
    EXTENSION_NAME = 'ElectroPro'
    EXTENSION_CREATOR = 'ElectroPro'
    EXTENSION_DESCRIPTION = 'Electrical design extension for SketchUp.'

    module_function

    def extension_metadata
      {
        name: EXTENSION_NAME,
        version: ElectroPro::VERSION,
        creator: EXTENSION_CREATOR,
        description: EXTENSION_DESCRIPTION
      }
    end

    def register!(sketchup:, extension_class:, extension_path:, loaded: false, auto_load: true)
      return nil if loaded

      extension = extension_class.new(EXTENSION_NAME, extension_path)
      extension.version = ElectroPro::VERSION
      extension.creator = EXTENSION_CREATOR
      extension.description = EXTENSION_DESCRIPTION
      sketchup.register_extension(extension, auto_load)
      extension
    end

    def install_ui!(ui:, command_class:, toolbar_class:, dialog:, localization: ElectroPro.localization, locale: 'en')
      labels = {
        open: localization.translate(locale, 'menu.open'),
        open_tooltip: localization.translate(locale, 'menu.open_tooltip'),
        toolbar: localization.translate(locale, 'toolbar.name')
      }

      command = command_class.new(labels[:open]) { dialog.show }
      command.tooltip = labels[:open_tooltip] if command.respond_to?(:tooltip=)
      command.status_bar_text = labels[:open] if command.respond_to?(:status_bar_text=)
      command.menu_text = labels[:open] if command.respond_to?(:menu_text=)

      ui.menu('Extensions').add_item(command)
      toolbar = toolbar_class.new(labels[:toolbar])
      toolbar.add_item(command)
      toolbar.show

      { command: command, toolbar: toolbar }
    end
  end
end
