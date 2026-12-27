# frozen_string_literal: true

require_relative '../test_helper'

class ProjectTest < Minitest::Test
  def setup
    @project_uuid = ElectroPro::Domain::UUID.generate
    @timestamp = '2026-12-27T10:00:00Z'
  end

  def test_default_project_is_valid_and_serializable
    project = ElectroPro::Domain::Project.new(
      project_uuid: @project_uuid,
      created_at: @timestamp,
      updated_at: @timestamp
    )

    assert_equal @project_uuid, project.project_uuid
    assert_equal 1, project.schema_version
    assert_equal 0, project.revision
    assert_equal 'en', project.locale
    assert_equal 'mm', project.units
    assert_equal ElectroPro::VERSION, project.app_version
    assert_equal({ 'x' => 0.0, 'y' => 0.0, 'z' => 0.0 }, project.origin_mm.to_h)

    hash = project.to_h
    assert_equal @project_uuid, hash['project_uuid']
    assert_equal({ 'x' => 0.0, 'y' => 0.0, 'z' => 0.0 }, hash['origin_mm'])
    assert_equal({}, hash['axes'])
    assert_equal({}, hash['settings'])
  end

  def test_project_accepts_supported_locale_and_origin_hash
    project = ElectroPro::Domain::Project.new(
      project_uuid: @project_uuid,
      locale: 'uk',
      origin_mm: { x: 10, y: 20, z: 0 },
      created_at: @timestamp,
      updated_at: @timestamp
    )

    assert_equal 'uk', project.locale
    assert_equal({ 'x' => 10.0, 'y' => 20.0, 'z' => 0.0 }, project.origin_mm.to_h)
  end

  def test_rejects_invalid_locale_units_and_uuid
    assert_raises(ElectroPro::Errors::ValidationError) do
      ElectroPro::Domain::Project.new(locale: 'de')
    end
    assert_raises(ElectroPro::Errors::ValidationError) do
      ElectroPro::Domain::Project.new(units: 'inch')
    end
    assert_raises(ElectroPro::Errors::ValidationError) do
      ElectroPro::Domain::Project.new(project_uuid: 'bad')
    end
  end

  def test_rejects_non_json_settings_and_unknown_origin_coordinate
    assert_raises(ElectroPro::Errors::ValidationError) do
      ElectroPro::Domain::Project.new(settings: { key: 'symbol keys are not JSON-compatible' })
    end
    assert_raises(ElectroPro::Errors::ValidationError) do
      ElectroPro::Domain::Project.new(origin_mm: { x: 0, y: 0, z: 0, extra: 1 })
    end
  end
end
