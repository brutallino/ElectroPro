# frozen_string_literal: true

module ElectroPro
  module UI
    class Dialog
      DEFAULT_PREFERENCES_KEY = 'ElectroPro'
      DEFAULT_WIDTH = 960
      DEFAULT_HEIGHT = 640

      attr_reader :title, :html_path, :dialog

      def initialize(
        ui:,
        html_dialog_class:,
        html_path:,
        title:,
        preferences_key: DEFAULT_PREFERENCES_KEY,
        width: DEFAULT_WIDTH,
        height: DEFAULT_HEIGHT
      )
        @ui = ui
        @html_dialog_class = html_dialog_class
        @html_path = html_path
        @title = title
        @preferences_key = preferences_key
        @width = width
        @height = height
        @dialog = nil
      end

      def show
        if @dialog && visible_dialog?(@dialog)
          @dialog.bring_to_front if @dialog.respond_to?(:bring_to_front)
          return @dialog
        end

        new_dialog = @html_dialog_class.new(
          dialog_title: @title,
          preferences_key: @preferences_key,
          resizable: true,
          width: @width,
          height: @height
        )
        new_dialog.set_file(@html_path) if new_dialog.respond_to?(:set_file)
        if new_dialog.respond_to?(:set_on_closed)
          new_dialog.set_on_closed { @dialog = nil if @dialog.equal?(new_dialog) }
        end
        @dialog = new_dialog
        new_dialog.show
        new_dialog
      end

      def close
        return false unless @dialog

        @dialog.close if @dialog.respond_to?(:close)
        @dialog = nil
        true
      end

      def visible?
        @dialog && visible_dialog?(@dialog)
      end

      private

      def visible_dialog?(candidate)
        return true unless candidate.respond_to?(:visible?)

        candidate.visible?
      end
    end
  end
end
