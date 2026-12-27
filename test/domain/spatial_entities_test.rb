# frozen_string_literal: true

require_relative '../test_helper'

class SpatialEntitiesTest < Minitest::Test
  def setup
    @project_uuid = ElectroPro::Domain::UUID.generate
    @building_uuid = ElectroPro::Domain::UUID.generate
    @floor_uuid = ElectroPro::Domain::UUID.generate
    @zone_uuid = ElectroPro::Domain::UUID.generate
    @space_uuid = ElectroPro::Domain::UUID.generate
    @timestamp = '2026-12-27T10:00:00Z'
  end

  def common
    {
      project_uuid: @project_uuid,
      created_at: @timestamp,
      updated_at: @timestamp
    }
  end

  def test_spatial_entities_expose_expected_identity_and_fields
    building = ElectroPro::Domain::Building.new(name: 'House', description: 'Main', **common)
    floor = ElectroPro::Domain::Floor.new(building_uuid: @building_uuid, name: 'Ground', elevation_mm: 0, **common)
    zone = ElectroPro::Domain::Zone.new(floor_uuid: @floor_uuid, name: 'Living', zone_type: 'electrical', **common)
    space = ElectroPro::Domain::Space.new(floor_uuid: @floor_uuid, name: 'Living room', number: '101', **common)
    link = ElectroPro::Domain::ZoneSpace.new(zone_uuid: @zone_uuid, space_uuid: @space_uuid, **common)

    assert_equal 'building', building.entity_type
    assert_equal 'floor', floor.entity_type
    assert_equal 'zone', zone.entity_type
    assert_equal 'space', space.entity_type
    assert_equal 'zone_space', link.entity_type

    assert_equal 'House', building.to_h['name']
    assert_equal @building_uuid, floor.to_h['building_uuid']
    assert_equal 0.0, floor.to_h['elevation_mm']
    assert_equal 'electrical', zone.to_h['zone_type']
    assert_equal '101', space.to_h['number']
    assert_equal @zone_uuid, link.to_h['zone_uuid']
    assert_equal @space_uuid, link.to_h['space_uuid']
  end

  def test_entity_validation_rejects_invalid_references_and_values
    assert_raises(ElectroPro::Errors::ValidationError) do
      ElectroPro::Domain::Floor.new(building_uuid: 'bad', name: 'Ground', **common)
    end
    assert_raises(ElectroPro::Errors::ValidationError) do
      ElectroPro::Domain::Zone.new(floor_uuid: @floor_uuid, name: '', zone_type: 'functional', **common)
    end
    assert_raises(ElectroPro::Errors::ValidationError) do
      ElectroPro::Domain::Space.new(floor_uuid: @floor_uuid, name: 'Room', area_m2: -1, **common)
    end
  end

  def test_tombstone_fields_are_validated
    deleted = ElectroPro::Domain::Building.new(
      name: 'Old',
      deleted: true,
      deleted_at: @timestamp,
      deleted_revision: 3,
      **common
    )
    assert deleted.deleted?
    refute deleted.active?
    assert_equal 3, deleted.deleted_revision

    assert_raises(ElectroPro::Errors::ValidationError) do
      ElectroPro::Domain::Building.new(name: 'Old', deleted: true, **common)
    end
    assert_raises(ElectroPro::Errors::ValidationError) do
      ElectroPro::Domain::Building.new(name: 'Active', deleted_at: @timestamp, **common)
    end
  end

  def test_entities_generate_distinct_uuids_by_default
    first = ElectroPro::Domain::Building.new(name: 'A', **common)
    second = ElectroPro::Domain::Building.new(name: 'B', **common)

    refute_equal first.entity_uuid, second.entity_uuid
  end
end
