# frozen_string_literal: true

require_relative '../test_helper'

class DialogTest < Minitest::Test
  class FakeHtmlDialog
    attr_reader :options, :file, :shown, :closed, :front_calls
    attr_accessor :visible_state

    def initialize(options)
      @options = options
      @visible_state = true
      @shown = 0
      @closed = 0
      @front_calls = 0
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
      @visible_state
    end

    def bring_to_front
      @front_calls += 1
    end

    def close
      @closed += 1
      @visible_state = false
      @on_closed&.call
    end
  end

  def setup
    @html_path = ElectroPro.root_path('ui', 'dialog.html')
    @dialog = ElectroPro::UI::Dialog.new(
      ui: Object.new,
      html_dialog_class: FakeHtmlDialog,
      html_path: @html_path,
      title: 'ElectroPro'
    )
  end

  def test_ui_skeleton_files_exist_and_are_linked
    assert File.file?(@html_path)
    assert File.file?(ElectroPro.root_path('ui', 'dialog.css'))
    assert File.file?(ElectroPro.root_path('ui', 'dialog.js'))
    html = File.read(@html_path, encoding: 'UTF-8')
    assert_includes html, 'ElectroPro'
    assert_includes html, 'Phase 1 UI skeleton'
    assert_includes html, 'dialog.css'
    assert_includes html, 'dialog.js'
  end

  def test_show_creates_dialog_with_expected_options_and_reuses_visible_dialog
    first = @dialog.show

    assert_instance_of FakeHtmlDialog, first
    assert_equal 'ElectroPro', first.options[:dialog_title]
    assert_equal 'ElectroPro', first.options[:preferences_key]
    assert_equal true, first.options[:resizable]
    assert_equal @html_path, first.file
    assert_equal 1, first.shown
    assert @dialog.visible?

    second = @dialog.show
    assert_same first, second
    assert_equal 1, first.shown
    assert_equal 1, first.front_calls
  end

  def test_close_closes_and_clears_dialog
    first = @dialog.show
    assert_equal true, @dialog.close
    assert_equal 1, first.closed
    assert_nil @dialog.dialog
    refute @dialog.visible?
    assert_equal false, @dialog.close
  end
end
