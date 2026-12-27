# frozen_string_literal: true

require_relative 'test_helper'

class BootstrapTest < Minitest::Test
  FakeExtension = Struct.new(:name, :path, :version, :creator, :description)

  class FakeSketchup
    attr_reader :registrations

    def initialize
      @registrations = []
    end

    def register_extension(extension, auto_load)
      @registrations << [extension, auto_load]
    end
  end

  class FakeCommand
    attr_accessor :name, :block, :tooltip, :status_bar_text, :menu_text

    def initialize(name, &block)
      @name = name
      @block = block
    end
  end

  class FakeToolbar
    attr_reader :name, :items, :shown

    def initialize(name)
      @name = name
      @items = []
      @shown = false
    end

    def add_item(item)
      @items << item
    end

    def show
      @shown = true
    end
  end

  class FakeMenu
    attr_reader :items

    def initialize
      @items = []
    end

    def add_item(item)
      @items << item
    end
  end

  class FakeUI
    attr_reader :menus

    def initialize
      @menus = {}
    end

    def menu(name)
      @menus[name] ||= FakeMenu.new
    end
  end

  class FakeDialog
    attr_reader :shown

    def initialize
      @shown = 0
    end

    def show
      @shown += 1
      :shown
    end
  end

  def test_extension_metadata_uses_package_version
    metadata = ElectroPro::Bootstrap.extension_metadata

    assert_equal 'ElectroPro', metadata[:name]
    assert_equal ElectroPro::VERSION, metadata[:version]
    assert_equal 'ElectroPro', metadata[:creator]
  end

  def test_register_sets_metadata_and_registers_extension
    sketchup = FakeSketchup.new
    extension = ElectroPro::Bootstrap.register!(
      sketchup: sketchup,
      extension_class: FakeExtension,
      extension_path: '/tmp/electropro/main.rb'
    )

    assert_equal 'ElectroPro', extension.name
    assert_equal '/tmp/electropro/main.rb', extension.path
    assert_equal ElectroPro::VERSION, extension.version
    assert_equal 'ElectroPro', extension.creator
    assert_equal 1, sketchup.registrations.length
    assert_equal [extension, true], sketchup.registrations.first
  end

  def test_register_does_not_duplicate_when_loaded
    sketchup = FakeSketchup.new

    result = ElectroPro::Bootstrap.register!(
      sketchup: sketchup,
      extension_class: FakeExtension,
      extension_path: '/tmp/electropro/main.rb',
      loaded: true
    )

    assert_nil result
    assert_empty sketchup.registrations
  end

  def test_install_ui_registers_menu_command_and_toolbar
    ui = FakeUI.new
    dialog = FakeDialog.new

    result = ElectroPro::Bootstrap.install_ui!(
      ui: ui,
      command_class: FakeCommand,
      toolbar_class: FakeToolbar,
      dialog: dialog,
      locale: 'ru'
    )

    assert_equal 'Extensions', ui.menus.keys.first
    assert_equal 1, ui.menus['Extensions'].items.length
    command = ui.menus['Extensions'].items.first
    assert_equal 'Открыть ElectroPro', command.name
    assert_equal 'Открыть интерфейс ElectroPro', command.tooltip
    assert_equal command, result[:command]
    assert_equal 'ElectroPro', result[:toolbar].name
    assert_equal [command], result[:toolbar].items
    assert result[:toolbar].shown

    command.block.call
    assert_equal 1, dialog.shown
  end
end
