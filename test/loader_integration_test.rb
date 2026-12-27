# frozen_string_literal: true

require_relative 'test_helper'
require 'tmpdir'
require 'fileutils'

class LoaderIntegrationTest < Minitest::Test
  SKETCHUP_STUB = <<~'RUBY'
    module Sketchup
      class << self
        attr_accessor :registered_extensions
        def register_extension(extension, auto_load)
          self.registered_extensions ||= []
          self.registered_extensions << [extension, auto_load]
        end
        def version
          '27.0.267'
        end
      end
    end

    class SketchupExtension
      attr_reader :name, :path
      attr_accessor :version, :creator, :description

      def initialize(name, path)
        @name = name
        @path = path
      end
    end

    module UI
      class HtmlDialog
        class << self
          attr_accessor :last
        end

        attr_reader :options, :file, :shown, :front_calls, :closed

        def initialize(options)
          @options = options
          @shown = 0
          @front_calls = 0
          @closed = 0
          self.class.last = self
        end

        def set_file(path)
          @file = path
        end

        def set_on_closed(&block)
          @on_closed = block
        end

        def show
          @shown += 1
        end

        def visible?
          @shown.positive?
        end

        def bring_to_front
          @front_calls += 1
        end

        def close
          @closed += 1
          @shown = 0
          @on_closed&.call
        end
      end

      class Command
        attr_reader :name, :block
        attr_accessor :tooltip, :status_bar_text, :menu_text

        def initialize(name, &block)
          @name = name
          @block = block
        end
      end

      class Toolbar
        class << self
          attr_accessor :last
        end

        attr_reader :name, :items
        attr_accessor :shown

        def initialize(name)
          @name = name
          @items = []
          @shown = false
          self.class.last = self
        end

        def add_item(item)
          @items << item
        end

        def show
          @shown = true
        end
      end

      class Menu
        attr_reader :items

        def initialize
          @items = []
        end

        def add_item(item)
          @items << item
        end
      end

      class << self
        attr_accessor :menus

        def menu(name)
          self.menus ||= {}
          self.menus[name] ||= Menu.new
        end
      end
    end

    $electropro_loaded_files = {}
    def file_loaded?(path)
      $electropro_loaded_files[path]
    end
    def file_loaded(path)
      $electropro_loaded_files[path] = true
    end
  RUBY

  def test_extension_registration_and_main_ui_bootstrap_with_sketchup_stub
    Dir.mktmpdir('electropro-sketchup-stub') do |dir|
      File.write(File.join(dir, 'sketchup.rb'), SKETCHUP_STUB)
      $LOAD_PATH.unshift(dir)
      begin
        load ElectroPro.root_path('electropro.rb')
        registered = Sketchup.registered_extensions
        assert_equal 1, registered.length
        extension, auto_load = registered.first
        assert_equal true, auto_load
        assert_equal 'ElectroPro', extension.name
        assert_equal File.join(ElectroPro::ROOT_PATH, 'lib', 'electropro', 'main.rb'), extension.path
        assert_equal ElectroPro::VERSION, extension.version

        load ElectroPro.root_path('lib', 'electropro', 'main.rb')
        menu = UI.menus['Extensions']
        assert_equal 1, menu.items.length
        command = menu.items.first
        assert_equal 'Open ElectroPro', command.name
        assert_equal 'Open ElectroPro UI', command.tooltip
        assert UI::Toolbar.last.shown
        assert_equal [command], UI::Toolbar.last.items

        assert_nil UI::HtmlDialog.last

        command.block.call
        html_dialog = UI::HtmlDialog.last
        assert_instance_of UI::HtmlDialog, html_dialog
        assert_equal File.join(ElectroPro::ROOT_PATH, 'ui', 'dialog.html'), html_dialog.file
        assert_equal 1, html_dialog.shown

        command.block.call
        assert_equal 1, html_dialog.shown
        assert_equal 1, html_dialog.front_calls
      ensure
        $LOAD_PATH.delete(dir)
      end
    end
  end
end
