# frozen_string_literal: true

require 'csv'
require 'json'
require 'zlib'
require_relative '../shared/test_helpers'
require_relative '../shared/benchmark_helpers'
require_relative '../shared/result_helpers'

module ElectroProPrototype
  module P11Export
    THIRD_PARTY_CANDIDATES = %w[zip rubyzip write_xlsx caxlsx axlsx nokogiri rexml/document].freeze
    ZIP_DOS_TIME = 0
    ZIP_DOS_DATE = ((2026 - 1980) << 9) | (1 << 5) | 1
    ZIP_UTF8_FLAG = 0x0800
    ZIP_VERSION = 20
    ZIP_METHOD_DEFLATE = 8

    module_function

    def run
      TestHelpers.assert_sketchup!
      TestHelpers.assert_blank_model!
      run_dir = ResultHelpers.create_run_directory('P-11_export')
      checks = []
      measurements = {}
      observations = {}

      observations[:dependency_probe] = probe_dependencies
      observations[:stdlib] = {
        csv: observations[:dependency_probe]['csv'],
        zlib: observations[:dependency_probe]['zlib'],
        rexml: observations[:dependency_probe]['rexml/document'],
        json: observations[:dependency_probe]['json']
      }

      TestHelpers.create_check(checks, 'dependency probes recorded without failing prototype') do
        TestHelpers.assert(observations[:dependency_probe].is_a?(Hash), 'dependency probe missing')
        TestHelpers.assert(observations[:dependency_probe].key?('csv'), 'csv probe missing')
        observations[:dependency_probe]
      end

      TestHelpers.create_check(checks, 'CSV stdlib export/import round-trip with RU/UK/Unicode') do
        csv_result = run_csv_probe(run_dir, measurements)
        TestHelpers.assert(csv_result[:roundtrip_ok], 'CSV round-trip mismatch')
        TestHelpers.assert(csv_result[:bom_roundtrip_ok], 'CSV BOM round-trip mismatch')
        csv_result
      end

      xlsx_result = nil
      TestHelpers.create_check(checks, 'minimal OOXML XLSX can be generated with stdlib zlib and verified') do
        xlsx_result = run_xlsx_probe(run_dir, measurements, observations)
        TestHelpers.assert(xlsx_result[:zip_magic_ok], 'generated XLSX lacks ZIP magic')
        TestHelpers.assert(xlsx_result[:zip_entries_valid], 'generated ZIP entries failed verification')
        TestHelpers.assert(xlsx_result[:required_entries_present], 'required OOXML entries missing')
        if xlsx_result[:xml_parse_available]
          TestHelpers.assert(xlsx_result[:xml_parse_ok], 'generated OOXML XML parse failed')
        end
        xlsx_result
      end

      data = {
        measurements: measurements,
        observations: observations,
        xlsx_result: xlsx_result,
        decision_support: {
          csv: {
            available_in_runtime: observations[:dependency_probe]['csv'][:available],
            capability: 'UTF-8 CSV with quoted fields, Unicode content and optional UTF-8 BOM',
            limitations: 'No multi-sheet workbook, formatting or formulas by itself; CSV is the guaranteed fallback.'
          },
          pure_ruby_ooxml_zip: {
            probe_feasible: xlsx_result ? xlsx_result[:zip_entries_valid] : false,
            external_dependency: false,
            runtime_requirement: 'stdlib zlib + hand-written ZIP/OOXML writer',
            verified_in_excel_or_libreoffice: false,
            limitations: 'Minimal probe only; full formatting, styles, totals, shared strings and compliance require much more code and cross-application validation.'
          },
          third_party_gems: observations[:dependency_probe],
          recommendation_for_architect: {
            status: 'No architecture decision made by prototype.',
            options: [
              'Use CSV only until XLSX scope/dependency is approved.',
              'Approve pure-Ruby minimal OOXML+ZIP implementation with dedicated format test matrix in Excel/LibreOffice.',
              'Vendor/package an approved gem or external converter with license/size/compatibility review.'
            ]
          }
        },
        notes: [
          'Probe does not implement production export formatting/totals/sheets; it is decision support for M1 dependency spike.',
          'Excel/LibreOffice compatibility of probe.xlsx is NOT verified by this script and must be checked manually on Windows and macOS.',
          'CSV UTF-8 BOM variant is included because spreadsheet applications often need BOM for Cyrillic detection.',
          'No gems are installed; availability is only probed with require.'
        ]
      }
      summary = ResultHelpers.write_run_result('P-11_export', run_dir, checks, data)
      ResultHelpers.output("P-11 export results written to #{run_dir}")
      summary
    end

    def probe_dependencies
      names = (%w[csv zlib json] + THIRD_PARTY_CANDIDATES).uniq
      names.each_with_object({}) do |name, result|
        begin
          require name
          result[name] = { available: true, error: nil }
        rescue LoadError, StandardError => e
          result[name] = { available: false, error: "#{e.class}: #{e.message}" }
        end
      end
    end

    def csv_rows
      [
        ['code', 'name_ru', 'name_uk', 'name_en', 'length_mm', 'notes'],
        ['DEV-001', 'Розетка двойная', 'Розетка подвійна', 'Double socket', 12.5, "Line1\nLine2, with comma"],
        ['DEV-002', 'Выключатель "клавишный"', "Вимикач 'клавішний'", 'Single switch', 0.0, 'Special: ; | & < > — ✓'],
        ['DEV-003', 'Світильник / Светильник', 'Світильник', 'Luminaire', 1500.25, 'Кириллица и Українська']
      ]
    end

    def run_csv_probe(run_dir, measurements)
      rows = csv_rows
      csv_path = File.join(run_dir, 'export_probe.csv')
      bom_csv_path = File.join(run_dir, 'export_probe_bom.csv')
      TestHelpers.assert_safe_output_path!(csv_path, run_dir)
      TestHelpers.assert_safe_output_path!(bom_csv_path, run_dir)

      csv_text = nil
      generate_seconds, = BenchmarkHelpers.measure_seconds do
        csv_text = CSV.generate(encoding: 'UTF-8') { |csv| rows.each { |row| csv << row } }
      end
      write_seconds, = BenchmarkHelpers.measure_seconds { File.write(csv_path, csv_text, encoding: 'UTF-8') }
      read_seconds, read_text = BenchmarkHelpers.measure_seconds { File.read(csv_path, encoding: 'UTF-8') }
      parse_seconds, parsed = BenchmarkHelpers.measure_seconds { CSV.parse(read_text, encoding: 'UTF-8') }

      bom_text = "\uFEFF#{csv_text}"
      File.write(bom_csv_path, bom_text, encoding: 'UTF-8')
      bom_parsed = CSV.parse(File.read(bom_csv_path, encoding: 'bom|utf-8'))
      bom_without_bom = CSV.parse(File.read(bom_csv_path, encoding: 'bom|utf-8'))

      expected_rows = rows.map { |row| row.map(&:to_s) }
      result = {
        path: csv_path,
        bom_path: bom_csv_path,
        row_count: parsed.length,
        column_count: parsed.first ? parsed.first.length : 0,
        bytes: File.size(csv_path),
        bom_bytes: File.size(bom_csv_path),
        bom_present: File.binread(bom_csv_path, 3) == "\xEF\xBB\xBF".b,
        roundtrip_ok: parsed == expected_rows,
        bom_roundtrip_ok: bom_without_bom == expected_rows,
        unicode_preserved: parsed.flatten.any? { |value| value.to_s.include?('Розетка') } && parsed.flatten.any? { |value| value.to_s.include?('Світильник') },
        special_characters_preserved: parsed.flatten.any? { |value| value.to_s.include?("\n") } && parsed.flatten.any? { |value| value.to_s.include?('"') }
      }
      measurements[:csv] = {
        generate_seconds: generate_seconds,
        write_seconds: write_seconds,
        read_seconds: read_seconds,
        parse_seconds: parse_seconds,
        bytes: result[:bytes],
        bom_bytes: result[:bom_bytes]
      }
      result
    end

    def run_xlsx_probe(run_dir, measurements, observations)
      xlsx_path = File.join(run_dir, 'probe.xlsx')
      TestHelpers.assert_safe_output_path!(xlsx_path, run_dir)
      entries = build_ooxml_entries
      write_seconds, = BenchmarkHelpers.measure_seconds { write_zip(xlsx_path, entries) }
      verify_seconds, verified = BenchmarkHelpers.measure_seconds { verify_zip(xlsx_path) }
      required = [
        '[Content_Types].xml', '_rels/.rels', 'xl/workbook.xml', 'xl/_rels/workbook.xml.rels',
        'xl/styles.xml', 'xl/worksheets/sheet1.xml', 'xl/worksheets/sheet2.xml'
      ]
      xml_parse = verify_xml_entries(verified[:entries])
      result = {
        path: xlsx_path,
        bytes: File.size(xlsx_path),
        zip_magic_ok: File.binread(xlsx_path, 2) == 'PK',
        zip_entries_valid: verified[:valid],
        entry_names: verified[:entries].keys,
        entry_count: verified[:entries].length,
        required_entries_present: (required - verified[:entries].keys).empty?,
        xml_parse_available: xml_parse[:available],
        xml_parse_ok: xml_parse[:ok],
        xml_parse_errors: xml_parse[:errors],
        entry_crc_ok: verified[:crc_ok],
        write_seconds: write_seconds,
        verify_seconds: verify_seconds
      }
      measurements[:minimal_xlsx] = {
        write_seconds: write_seconds,
        verify_seconds: verify_seconds,
        bytes: result[:bytes],
        entries: result[:entry_count]
      }
      observations[:minimal_xlsx_entries] = verified[:entries].keys
      observations[:excel_compatibility_verified] = false
      result
    end

    def build_ooxml_entries
      devices = [
        ['Code', 'Name (RU)', 'Name (UK)', 'Name (EN)', 'Length mm'],
        ['DEV-001', 'Розетка двойная', 'Розетка подвійна', 'Double socket', 12.5],
        ['DEV-002', 'Выключатель "клавишный"', "Вимикач 'клавішний'", 'Single switch', 0.0]
      ]
      cables = [
        ['Cable code', 'Conductor', 'Length mm', 'Note'],
        ['CBL-001', '3x2.5', 12345.67, 'Медный кабель / Мідний кабель'],
        ['CBL-002', '5x4.0', 620.0, 'Line with & < > characters']
      ]
      {
        '[Content_Types].xml' => content_types_xml,
        '_rels/.rels' => root_rels_xml,
        'xl/workbook.xml' => workbook_xml,
        'xl/_rels/workbook.xml.rels' => workbook_rels_xml,
        'xl/styles.xml' => styles_xml,
        'xl/worksheets/sheet1.xml' => worksheet_xml(devices),
        'xl/worksheets/sheet2.xml' => worksheet_xml(cables)
      }
    end

    def content_types_xml
      <<~XML
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
        <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
        <Default Extension="xml" ContentType="application/xml"/>
        <Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>
        <Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>
        <Override PartName="/xl/worksheets/sheet2.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>
        <Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>
        </Types>
      XML
    end

    def root_rels_xml
      <<~XML
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
        <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>
        </Relationships>
      XML
    end

    def workbook_xml
      <<~XML
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
        <sheets>
        <sheet name="Devices" sheetId="1" r:id="rId1"/>
        <sheet name="Cables" sheetId="2" r:id="rId2"/>
        </sheets>
        </workbook>
      XML
    end

    def workbook_rels_xml
      <<~XML
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
        <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>
        <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet2.xml"/>
        <Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>
        </Relationships>
      XML
    end

    def styles_xml
      <<~XML
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
        <fonts count="1"><font><sz val="11"/><name val="Calibri"/></font></fonts>
        <fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills>
        <borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>
        <cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>
        <cellXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/></cellXfs>
        </styleSheet>
      XML
    end

    def worksheet_xml(rows)
      rows_xml = rows.each_with_index.map do |row, row_index|
        cells = row.each_with_index.map do |value, column_index|
          ref = "#{column_letter(column_index)}#{row_index + 1}"
          if value.is_a?(Numeric)
            %(<c r="#{ref}"><v>#{value}</v></c>)
          else
            escaped = xml_escape(value.to_s)
            %(<c r="#{ref}" t="inlineStr"><is><t xml:space="preserve">#{escaped}</t></is></c>)
          end
        end.join
        "<row r=\"#{row_index + 1}\">#{cells}</row>"
      end.join("\n")
      <<~XML
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
        <sheetData>
        #{rows_xml}
        </sheetData>
        </worksheet>
      XML
    end

    def column_letter(index)
      result = ''
      current = index + 1
      while current > 0
        remainder = (current - 1) % 26
        result = ('A'.ord + remainder).chr + result
        current = (current - remainder - 1) / 26
      end
      result
    end

    def xml_escape(text)
      text.to_s
          .gsub('&', '&amp;')
          .gsub('<', '&lt;')
          .gsub('>', '&gt;')
          .gsub('"', '&quot;')
          .gsub("'", '&apos;')
    end

    def write_zip(path, entries)
      local_parts = []
      central_parts = []
      offset = 0
      entries.each do |name, content|
        name_bytes = name.to_s.encode('UTF-8').b
        content_bytes = content.to_s.encode('UTF-8').b
        deflater = Zlib::Deflate.new(Zlib::DEFAULT_COMPRESSION, -Zlib::MAX_WBITS)
        compressed = deflater.deflate(content_bytes, Zlib::FINISH)
        deflater.close
        crc = Zlib.crc32(content_bytes)
        local_header = [
          0x04034b50, ZIP_VERSION, ZIP_UTF8_FLAG, ZIP_METHOD_DEFLATE,
          ZIP_DOS_TIME, ZIP_DOS_DATE, crc, compressed.bytesize, content_bytes.bytesize,
          name_bytes.bytesize, 0
        ].pack('VvvvvvVVVvv')
        local_parts << local_header << name_bytes << compressed
        central_header = [
          0x02014b50, ZIP_VERSION, ZIP_VERSION, ZIP_UTF8_FLAG, ZIP_METHOD_DEFLATE,
          ZIP_DOS_TIME, ZIP_DOS_DATE, crc, compressed.bytesize, content_bytes.bytesize,
          name_bytes.bytesize, 0, 0, 0, 0, 0, offset
        ].pack('VvvvvvvVVVvvvvvVV')
        central_parts << central_header << name_bytes
        offset += local_header.bytesize + name_bytes.bytesize + compressed.bytesize
      end
      central_directory = central_parts.join
      eocd = [
        0x06054b50, 0, 0, entries.length, entries.length,
        central_directory.bytesize, offset, 0
      ].pack('VvvvvVVv')
      File.open(path, 'wb') do |file|
        local_parts.each { |part| file.write(part) }
        file.write(central_directory)
        file.write(eocd)
      end
      path
    end

    def verify_zip(path)
      data = File.binread(path)
      eocd_index = data.rindex("PK\x05\x06".b)
      return { valid: false, entries: {}, crc_ok: false, error: 'EOCD not found' } unless eocd_index

      signature, _disk, _cd_disk, _entries_disk, entries_total, _cd_size, cd_offset, _comment_len =
        data[eocd_index, 22].unpack('VvvvvVVv')
      return { valid: false, entries: {}, crc_ok: false, error: 'Bad EOCD signature' } unless signature == 0x06054b50

      entries = {}
      crc_ok = true
      position = cd_offset
      entries_total.times do
        fields = data[position, 46].unpack('VvvvvvvVVVvvvvvVV')
        signature = fields[0]
        return { valid: false, entries: entries, crc_ok: false, error: 'Bad central directory signature' } unless signature == 0x02014b50

        method = fields[4]
        expected_crc = fields[7]
        compressed_size = fields[8]
        uncompressed_size = fields[9]
        name_len = fields[10]
        extra_len = fields[11]
        comment_len = fields[12]
        local_offset = fields[16]
        name = data[position + 46, name_len].force_encoding('UTF-8')
        position += 46 + name_len + extra_len + comment_len

        local_fields = data[local_offset, 30].unpack('VvvvvvVVVvv')
        local_name_len = local_fields[9]
        local_extra_len = local_fields[10]
        payload_start = local_offset + 30 + local_name_len + local_extra_len
        compressed = data[payload_start, compressed_size]
        content = case method
                  when ZIP_METHOD_DEFLATE
                    inflater = Zlib::Inflate.new(-Zlib::MAX_WBITS)
                    begin
                      inflater.inflate(compressed) + inflater.finish
                    ensure
                      inflater.close
                    end
                  when 0
                    compressed
                  else
                    return { valid: false, entries: entries, crc_ok: false, error: "Unsupported ZIP method #{method}" }
                  end
        if content.bytesize != uncompressed_size || Zlib.crc32(content) != expected_crc
          crc_ok = false
        end
        entries[name] = content.force_encoding('UTF-8')
      end
      { valid: true, entries: entries, crc_ok: crc_ok, error: nil }
    rescue StandardError => e
      { valid: false, entries: {}, crc_ok: false, error: "#{e.class}: #{e.message}" }
    end

    def verify_xml_entries(entries)
      begin
        require 'rexml/document'
        available = true
      rescue LoadError, StandardError => e
        return { available: false, ok: false, errors: ["rexml unavailable: #{e.class}: #{e.message}"] }
      end
      errors = []
      xml_entries = entries.select { |name, _content| name.end_with?('.xml') || name.end_with?('.rels') }
      xml_entries.each do |name, content|
        begin
          REXML::Document.new(content)
        rescue StandardError => e
          errors << "#{name}: #{e.class}: #{e.message}"
        end
      end
      { available: available, ok: errors.empty? && !xml_entries.empty?, errors: errors, parsed_count: xml_entries.length }
    end
  end
end

unless ENV['ELECTROPRO_PROTO_NO_AUTORUN'] == '1'
  ElectroProPrototype::P11Export.run
end
