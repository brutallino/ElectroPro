# frozen_string_literal: true

module ElectroProPrototype
  module BenchmarkHelpers
    module_function

    def monotonic_time
      Process.clock_gettime(Process::CLOCK_MONOTONIC)
    rescue NameError
      Time.now.to_f
    end

    def measure(label)
      started = monotonic_time
      value = yield
      {
        label: label,
        seconds: monotonic_time - started,
        value: value
      }
    end

    def measure_seconds
      started = monotonic_time
      value = yield
      [monotonic_time - started, value]
    end

    def file_size_bytes(path)
      File.file?(path) ? File.size(path) : nil
    end

    def process_usage
      if Process.respond_to?(:getrusage)
        usage = Process.getrusage
        {
          source: 'Process.getrusage',
          max_rss_kb: usage.maxrss,
          user_cpu_seconds: usage.utime,
          system_cpu_seconds: usage.stime
        }
      elsif Process.respond_to?(:times)
        times = Process.times
        {
          source: 'Process.times',
          user_cpu_seconds: times.utime,
          system_cpu_seconds: times.stime,
          note: 'max RSS is not exposed by this Ruby runtime through Process.times'
        }
      else
        { source: nil, note: 'Process resource usage API is unavailable' }
      end
    rescue StandardError => e
      { error: "#{e.class}: #{e.message}" }
    end

    def gc_snapshot
      return { available: false } unless defined?(GC)

      stats = {}
      %i[count heap_live_slots heap_free_slots heap_allocated_pages total_allocated_objects].each do |key|
        next unless GC.respond_to?(:stat)

        begin
          stats[key] = GC.stat(key)
        rescue StandardError
          next
        end
      end
      { available: true, stats: stats }
    end
  end
end
