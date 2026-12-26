# frozen_string_literal: true

require 'json'
require 'zlib'
require_relative '../shared/test_helpers'
require_relative '../shared/result_helpers'

module ElectroProPrototype
  module P08Bridge
    API_VERSION = '1.0'
    DIALOG_TITLE = 'ElectroPro Prototype P-08 Bridge'
    ALLOWED_METHODS = %w[
      bridge.echo bridge.hang bridge.delayed_echo bridge.timer_progress
      bridge.blocking_progress bridge.close_reopen bridge.session_info
      bridge.was_received bridge.js_report
    ].freeze

    class << self
      def start
        reset_state
        TestHelpers.assert_sketchup!
        @run_dir = ResultHelpers.create_run_directory('P-08_bridge')
        @log_path = File.join(@run_dir, 'bridge.log')
        log("P-08 bridge started; run_dir=#{@run_dir}")
        open_dialog
        @run_dir
      rescue StandardError => e
        puts("[ElectroPro P-08] startup error: #{e.class}: #{e.message}")
        puts(e.backtrace.first(10).join("\n")) if e.backtrace
        raise
      end

      def reset_state
        @run_dir = nil
        @log_path = nil
        @dialog = nil
        @open_count = 0
        @request_counts = {}
        @request_methods = {}
        @received_requests = []
        @completed_responses = {}
        @replayed_request_ids = []
        @reports = {}
        @closed_events = []
        @dropped_deliveries = []
        @active_timers = []
        @deliveries = []
        @final_result_written = false
      end

      def open_dialog
        dialog = UI::HtmlDialog.new(
          dialog_title: DIALOG_TITLE,
          preferences_key: 'ElectroProPrototypeP08Bridge',
          resizable: true,
          width: 760,
          height: 760
        )
        dialog.set_file(File.join(__dir__, 'bridge_test.html'))
        register_callbacks(dialog)
        if dialog.respond_to?(:set_on_closed)
          dialog.set_on_closed do
            @closed_events << { at_utc: Time.now.utc.iso8601(3), open_count: @open_count }
            log("dialog on_closed event; open_count=#{@open_count}")
            @dialog = nil if @dialog.equal?(dialog)
          end
        end
        @dialog = dialog
        @open_count += 1
        dialog.show
        log("dialog shown; open_count=#{@open_count}")
        dialog
      end

      def register_callbacks(dialog)
        dialog.add_action_callback('p08_request') do |_action_context, payload_json|
          handle_request(dialog, payload_json)
        end
      end

      def handle_request(dialog, payload_json)
        request = parse_json(payload_json)
        request_id = request.is_a?(Hash) ? request['request_id'] : nil
        method_name = request.is_a?(Hash) ? request['method'] : nil
        log("request received request_id=#{request_id.inspect} method=#{method_name.inspect}")

        unless request.is_a?(Hash)
          respond_error(dialog, nil, 'API_INVALID_ENVELOPE', 'Request must be a JSON object.')
          return
        end
        unless request['api_version'] == API_VERSION
          respond_error(dialog, request_id, 'API_UNSUPPORTED_VERSION', 'Unsupported api_version.', { supported: API_VERSION, received: request['api_version'] })
          return
        end
        unless request_id.is_a?(String) && !request_id.empty?
          respond_error(dialog, nil, 'API_INVALID_ENVELOPE', 'Missing request_id.')
          return
        end
        unless ALLOWED_METHODS.include?(method_name)
          respond_error(dialog, request_id, 'API_UNKNOWN_METHOD', 'Unknown method.', { method: method_name })
          return
        end
        payload = request['payload']
        unless payload.is_a?(Hash)
          respond_error(dialog, request_id, 'API_VALIDATION_ERROR', 'payload must be a JSON object.')
          return
        end

        @request_counts[request_id] = @request_counts.fetch(request_id, 0) + 1
        @request_methods[request_id] = method_name
        @received_requests << {
          request_id: request_id,
          method: method_name,
          received_at_utc: Time.now.utc.iso8601(3),
          payload_bytes: payload_json.to_s.bytesize
        }

        if @completed_responses.key?(request_id)
          @replayed_request_ids << request_id
          log("replaying completed response for request_id=#{request_id} method=#{method_name}")
          dispatch_response(dialog, @completed_responses[request_id])
          return
        end

        dispatch_method(dialog, request_id, method_name, payload)
      rescue StandardError => e
        log("handler exception for request_id=#{request_id.inspect}: #{e.class}: #{e.message}")
        respond_error(dialog, request_id, 'API_INTERNAL_ERROR', "#{e.class}: #{e.message}")
      end

      def dispatch_method(dialog, request_id, method_name, payload)
        case method_name
        when 'bridge.echo'
          text = payload['echo']
          respond(dialog, request_id, {
            echo: text,
            echo_bytes: text.is_a?(String) ? text.bytesize : nil,
            echo_chars: text.is_a?(String) ? text.length : nil,
            checksum_crc32: text.is_a?(String) ? Zlib.crc32(text) : nil,
            payload_index: payload['index'],
            payload_label: payload['label'],
            payload_tag: payload['tag'],
            ruby_received_count: @request_counts[request_id],
            ruby_time_utc: Time.now.utc.iso8601(3)
          })
        when 'bridge.hang'
          log("bridge.hang intentionally sends no response request_id=#{request_id}")
        when 'bridge.delayed_echo'
          delay_ms = [[(payload['delay_ms'] || 0).to_i, 0].max, 30_000].min
          log("bridge.delayed_echo request_id=#{request_id} delay_ms=#{delay_ms}")
          timer = UI.start_timer(delay_ms / 1000.0, false) do
            respond(dialog, request_id, {
              echo: payload['echo'],
              index: payload['index'],
              payload_index: payload['index'],
              delayed: true,
              delay_ms: delay_ms,
              delivered_after_scheduling_ms: delay_ms,
              ruby_time_utc: Time.now.utc.iso8601(3)
            })
          end
          @active_timers << timer
        when 'bridge.timer_progress'
          start_timer_progress(dialog, request_id, payload)
        when 'bridge.blocking_progress'
          start_blocking_progress(dialog, request_id, payload)
        when 'bridge.session_info'
          respond(dialog, request_id, session_info)
        when 'bridge.was_received'
          target_id = payload['request_id']
          record = @received_requests.find { |item| item[:request_id] == target_id }
          respond(dialog, request_id, {
            target_request_id: target_id,
            received: !record.nil?,
            count: @request_counts[target_id].to_i,
            method: @request_methods[target_id],
            record: record
          })
        when 'bridge.close_reopen'
          respond(dialog, request_id, { scheduled: true, open_count: @open_count })
          schedule_close_and_reopen(dialog)
        when 'bridge.js_report'
          report = payload['report']
          store_js_report(report)
          respond(dialog, request_id, { accepted: true, stage: report.is_a?(Hash) ? report['stage'] : nil })
        else
          respond_error(dialog, request_id, 'API_UNKNOWN_METHOD', 'Unknown method.', { method: method_name })
        end
      end

      def start_timer_progress(dialog, request_id, payload)
        steps = [[(payload['steps'] || 10).to_i, 1].max, 200].min
        interval_ms = [[(payload['interval_ms'] || 200).to_i, 20].max, 5000].min
        log("bridge.timer_progress request_id=#{request_id} steps=#{steps} interval_ms=#{interval_ms}")
        state = { step: 0, timer: nil, start: monotonic, emitted: [] }
        state[:timer] = UI.start_timer(interval_ms / 1000.0, true) do
          state[:step] += 1
          emitted_at = monotonic
          event_payload = {
            request_id: request_id,
            state: 'running',
            step: state[:step],
            total_steps: steps,
            progress: (state[:step] * 100.0 / steps).round(2),
            emitted_elapsed_ms: ((emitted_at - state[:start]) * 1000.0).round(2),
            emitted_at_utc: Time.now.utc.iso8601(3)
          }
          state[:emitted] << event_payload[:emitted_elapsed_ms]
          dispatch_event(dialog, 'operation.progress', event_payload)
          next unless state[:step] >= steps

          UI.stop_timer(state[:timer]) if state[:timer]
          total_ms = ((monotonic - state[:start]) * 1000.0).round(2)
          dispatch_event(dialog, 'operation.completed', {
            request_id: request_id,
            state: 'completed',
            step: state[:step],
            total_steps: steps,
            progress: 100.0,
            emitted_elapsed_ms: total_ms,
            emitted_at_utc: Time.now.utc.iso8601(3)
          })
          respond(dialog, request_id, {
            steps: steps,
            interval_ms: interval_ms,
            total_ms: total_ms,
            emitted_elapsed_ms: state[:emitted]
          })
        end
        @active_timers << state[:timer]
      end

      def start_blocking_progress(dialog, request_id, payload)
        steps = [[(payload['steps'] || 20).to_i, 1].max, 500].min
        step_ms = [[(payload['step_ms'] || 100).to_i, 1].max, 5000].min
        log("bridge.blocking_progress request_id=#{request_id} steps=#{steps} step_ms=#{step_ms}")
        started = monotonic
        emitted = []
        steps.times do |index|
          sleep(step_ms / 1000.0)
          emitted_at = monotonic
          elapsed_ms = ((emitted_at - started) * 1000.0).round(2)
          emitted << elapsed_ms
          dispatch_event(dialog, 'operation.progress', {
            request_id: request_id,
            state: 'running',
            step: index + 1,
            total_steps: steps,
            progress: ((index + 1) * 100.0 / steps).round(2),
            emitted_elapsed_ms: elapsed_ms,
            emitted_at_utc: Time.now.utc.iso8601(3)
          })
        end
        total_ms = ((monotonic - started) * 1000.0).round(2)
        respond(dialog, request_id, {
          steps: steps,
          step_ms: step_ms,
          total_ms: total_ms,
          emitted_elapsed_ms: emitted,
          note: 'Ruby callback slept and called execute_script before returning.'
        })
      end

      def schedule_close_and_reopen(dialog)
        log('scheduling dialog close/delayed event/reopen lifecycle probe')
        UI.start_timer(0.25, false) do
          log("closing dialog; open_count=#{@open_count}")
          if dialog.respond_to?(:close)
            dialog.close
          else
            log('dialog.close is unavailable')
          end
        end
        UI.start_timer(0.55, false) do
          log('attempting dispatch to closed dialog reference')
          delivered = dispatch_to_js(dialog, { type: 'event', event: envelope_event('probe.after_close', { noted: true }) }, purpose: 'after_close_probe')
          @dropped_deliveries << { purpose: 'after_close_probe', delivered: delivered, at_utc: Time.now.utc.iso8601(3) }
        end
        UI.start_timer(1.2, false) do
          log('reopening dialog for lifecycle probe')
          open_dialog
        end
      end

      def session_info
        {
          open_count: @open_count,
          is_reopened_session: @open_count > 1,
          closed_events: @closed_events,
          dropped_deliveries: @dropped_deliveries,
          reports_received: @reports.keys,
          request_count: @received_requests.length,
          replayed_request_ids: @replayed_request_ids,
          ruby_version: RUBY_VERSION,
          sketchup_version: Sketchup.version
        }
      end

      def store_js_report(report)
        unless report.is_a?(Hash)
          log('bridge.js_report received non-hash report')
          return
        end
        stage = report['stage'].to_s
        @reports[stage] = report
        path = File.join(@run_dir, "js_report_#{stage}.json")
        ResultHelpers.write_json(path, report)
        log("stored JS report stage=#{stage} checks=#{Array(report['checks']).length}")
        if @reports.key?('initial') && @reports.key?('reopened')
          write_final_result
        end
      end

      def write_final_result
        return if @final_result_written

        initial = @reports['initial'] || {}
        reopened = @reports['reopened'] || {}
        checks = []
        [initial, reopened].each do |report|
          Array(report['checks']).each do |item|
            next unless item.is_a?(Hash)

            checks << {
              name: item['name'].to_s,
              passed: !!item['passed'],
              details: item['details']
            }
          end
        end
        measurements = {}
        measurements['initial'] = initial['measurements'] if initial.key?('measurements')
        measurements['reopened'] = reopened['measurements'] if reopened.key?('measurements')
        data = {
          measurements: measurements,
          initial_report: initial,
          reopened_report: reopened,
          bridge_state: {
            open_count: @open_count,
            closed_events: @closed_events,
            dropped_deliveries: @dropped_deliveries,
            request_count: @received_requests.length,
            request_counts: @request_counts,
            replayed_request_ids: @replayed_request_ids,
            active_timers_count: @active_timers.length
          },
          notes: [
            'Payload sizes 1 KB, 100 KB, 1 MB and 10 MB are attempted in both directions; failures are recorded, not hidden.',
            'Progress events are tested both with UI.start_timer scheduling and with a blocking callback.',
            'JS timeout does not cancel a Ruby operation; late responses and receiver state are logged.',
            'Run on a new blank SketchUp model and save screenshots/logs with the prototype report.'
          ]
        }
        ResultHelpers.write_run_result('P-08_bridge', @run_dir, checks, data)
        @final_result_written = true
        log("final result written to #{File.join(@run_dir, 'result.json')}")
      end

      def respond(dialog, request_id, data, meta = {})
        response = {
          api_version: API_VERSION,
          request_id: request_id,
          success: true,
          data: data,
          error: nil,
          meta: meta
        }
        @completed_responses[request_id] = response
        dispatch_response(dialog, response)
      end

      def respond_error(dialog, request_id, code, message, details = {})
        response = {
          api_version: API_VERSION,
          request_id: request_id,
          success: false,
          data: nil,
          error: {
            code: code,
            message: message,
            details: details
          },
          meta: {}
        }
        @completed_responses[request_id] = response if request_id
        log("error response request_id=#{request_id.inspect} code=#{code} message=#{message}")
        dispatch_response(dialog, response)
      end

      def dispatch_response(dialog, response)
        dispatch_to_js(dialog, { type: 'response', response: response }, purpose: "response:#{response[:request_id]}")
      end

      def dispatch_event(dialog, name, payload)
        event = envelope_event(name, payload)
        dispatch_to_js(dialog, { type: 'event', event: event }, purpose: "event:#{name}")
      end

      def envelope_event(name, payload)
        {
          api_version: API_VERSION,
          name: name,
          payload: payload
        }
      end

      def dispatch_to_js(dialog, message, purpose: 'unknown')
        unless dialog
          @deliveries << { purpose: purpose, delivered: false, reason: 'no_dialog', at_utc: Time.now.utc.iso8601(3) }
          return false
        end
        unless dialog_alive?(dialog)
          @deliveries << { purpose: purpose, delivered: false, reason: 'dialog_closed_or_not_visible', at_utc: Time.now.utc.iso8601(3) }
          log("dropped JS delivery purpose=#{purpose} reason=dialog_closed_or_not_visible")
          return false
        end
        script = "window.__p08Dispatch(#{JSON.generate(message)});"
        dialog.execute_script(script)
        @deliveries << { purpose: purpose, delivered: true, at_utc: Time.now.utc.iso8601(3) }
        true
      rescue StandardError => e
        @deliveries << { purpose: purpose, delivered: false, reason: "#{e.class}: #{e.message}", at_utc: Time.now.utc.iso8601(3) }
        log("JS delivery exception purpose=#{purpose}: #{e.class}: #{e.message}")
        false
      end

      def dialog_alive?(dialog)
        return false if @closed_events.any? && @dialog.nil?
        return true unless dialog.respond_to?(:visible?)

        dialog.visible? ? true : false
      rescue StandardError
        false
      end

      def parse_json(value)
        return value if value.is_a?(Hash)
        return {} if value.nil? || value.to_s.empty?

        JSON.parse(value)
      rescue JSON::ParserError => e
        log("JSON parse error: #{e.message}")
        nil
      end

      def monotonic
        Process.clock_gettime(Process::CLOCK_MONOTONIC)
      rescue NameError
        Time.now.to_f
      end

      def log(message)
        puts("[ElectroPro P-08] #{message}")
        ResultHelpers.append_log(@log_path, message) if @log_path
      rescue StandardError
        nil
      end
    end
  end
end

unless ENV['ELECTROPRO_PROTO_NO_AUTORUN'] == '1'
  ElectroProPrototype::P08Bridge.start
end
