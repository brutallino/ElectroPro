# frozen_string_literal: true

require 'sketchup.rb'
require 'json'

module ElectroProPrototypeP01
  EXTENSION_NAME = 'ElectroPro Prototype P-01'
  DIALOG_TITLE = 'ElectroPro Prototype P-01'
  PING_CALLBACK = 'p01_ping'
  EVENT_CALLBACK = 'p01_js_event'
  REPORT_CALLBACK = 'p01_report'

  class << self
    attr_reader :dialog, :ruby_handler_registration_count, :last_report

    def show_dialog
      if @dialog && dialog_visible?(@dialog)
        @dialog.bring_to_front if @dialog.respond_to?(:bring_to_front)
        return @dialog
      end

      dialog = UI::HtmlDialog.new(
        dialog_title: DIALOG_TITLE,
        preferences_key: 'ElectroProPrototypeP01',
        resizable: true,
        width: 620,
        height: 520
      )
      dialog.set_file(File.join(__dir__, 'dialog.html'))
      register_callbacks(dialog)
      @ruby_handler_registration_count = @ruby_handler_registration_count.to_i + 1
      if dialog.respond_to?(:set_on_closed)
        dialog.set_on_closed do
          @dialog = nil if @dialog.equal?(dialog)
        end
      end
      @dialog = dialog
      dialog.show
      dialog
    end

    def register_callbacks(dialog)
      dialog.add_action_callback(PING_CALLBACK) do |_action_context, payload_json|
        request = parse_payload(payload_json)
        response = {
          api_version: '1.0',
          request_id: request['request_id'],
          success: true,
          data: {
            echo: request['payload'],
            ruby_version: RUBY_VERSION,
            sketchup_version: Sketchup.version,
            handler_registration_count: @ruby_handler_registration_count
          },
          error: nil
        }
        dispatch_to_js(dialog, 'p01_response', response)
      end

      dialog.add_action_callback(EVENT_CALLBACK) do |_action_context, payload_json|
        request = parse_payload(payload_json)
        dispatch_to_js(
          dialog,
          'p01_event_received',
          request_id: request['request_id'],
          received: request['payload'],
          handler_registration_count: @ruby_handler_registration_count
        )
      end

      dialog.add_action_callback(REPORT_CALLBACK) do |_action_context, payload_json|
        @last_report = parse_payload(payload_json)
        puts("[ElectroPro P-01] JS report: #{JSON.generate(@last_report)}")
        dispatch_to_js(
          dialog,
          'p01_report_acked',
          api_version: '1.0',
          request_id: @last_report['request_id'],
          received: true
        )
      end
    end

    def dispatch_to_js(dialog, name, payload)
      return false unless dialog
      return false if dialog.respond_to?(:visible?) && !dialog.visible?

      script = "window.__protoDispatch(#{JSON.generate(name: name, payload: payload)});"
      dialog.execute_script(script)
      true
    rescue StandardError => e
      puts("[ElectroPro P-01] dispatch error: #{e.class}: #{e.message}")
      false
    end

    def parse_payload(payload_json)
      value = payload_json.is_a?(String) ? JSON.parse(payload_json) : payload_json
      value.is_a?(Hash) ? value : {}
    rescue JSON::ParserError => e
      { parse_error: "#{e.class}: #{e.message}" }
    end

    def dialog_visible?(dialog)
      return true unless dialog.respond_to?(:visible?)

      dialog.visible?
    end

    def register_menu_and_toolbar
      return if @ui_registered

      command = UI::Command.new('Open P-01 test dialog') { show_dialog }
      command.tooltip = 'Open ElectroPro Prototype P-01 HtmlDialog'
      command.status_bar_text = 'Open ElectroPro Prototype P-01 test dialog'
      command.menu_text = 'Open P-01 test dialog'
      icon_path = File.join(__dir__, 'icon.png')
      if File.exist?(icon_path)
        command.small_icon = icon_path
        command.large_icon = icon_path
      end

      UI.menu('Extensions').add_item(command)
      @toolbar = UI::Toolbar.new('ElectroPro Prototype P-01')
      @toolbar.add_item(command)
      @toolbar.show
      @ui_registered = true
    end
  end
end

unless file_loaded?(__FILE__)
  ElectroProPrototypeP01.register_menu_and_toolbar
  file_loaded(__FILE__)
end
