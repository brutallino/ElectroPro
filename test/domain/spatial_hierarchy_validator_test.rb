# frozen_string_literal: true

require_relative '../test_helper'

class SpatialHierarchyValidatorTest < Minitest::Test
  def setup
    @project_uuid = ElectroPro::Domain::UUID.generate
    @timestamp = '2026-12-27T10:00:00Z'
    @project = ElectroPro::Domain::Project.new(
      project_uuid: @project_uuid,
      created_at: @timestamp,
      updated_at: @timestamp
    )
    @building_uuid = ElectroPro::Domain::UUID.generate
    @floor_uuid = ElectroPro::Domain::UUID.generate
    @zone_uuid = ElectroPro::Domain::UUID.generate
    @space_uuid = ElectroPro::Domain::UUID.generate
  end

  def common
    { project_uuid: @project_uuid, created_at: @timestamp, updated_at: @timestamp }
  end

  def build_valid_set
    building = ElectroPro::Domain::Building.new(entity_uuid: @building_uuid, name: 'House', **common)
    floor = ElectroPro::Domain::Floor.new(
      entity_uuid: @floor_uuid,
      building_uuid: @building_uuid,
      name: 'Ground',
      **common
    )
    zone = ElectroPro::Domain::Zone.new(
      entity_uuid: @zone_uuid,
      floor_uuid: @floor_uuid,
      name: 'Electrical',
      zone_type: 'electrical',
      **common
    )
    space = ElectroPro::Domain::Space.new(
      entity_uuid: @space_uuid,
      floor_uuid: @floor_uuid,
      name: 'Kitchen',
      **common
    )
    link = ElectroPro::Domain::ZoneSpace.new(zone_uuid: @zone_uuid, space_uuid: @space_uuid, **common)
    { buildings: [building], floors: [floor], zones: [zone], spaces: [space], zone_spaces: [link] }
  end

  def test_valid_spatial_hierarchy_passes
    data = build_valid_set
    validator = ElectroPro::Domain::SpatialHierarchyValidator.new(project: @project, **data)

    assert validator.valid?
    assert_equal [], validator.violations
    assert_equal true, validator.validate!
  end

  def test_missing_building_parent_is_rejected
    data = build_valid_set
    validator = ElectroPro::Domain::SpatialHierarchyValidator.new(
      project: @project,
      floors: data[:floors],
      zones: data[:zones],
      spaces: data[:spaces],
      zone_spaces: data[:zone_spaces]
    )

    refute validator.valid?
    error = assert_raises(ElectroPro::Errors::ValidationError) { validator.validate! }
    assert_equal 'SPATIAL_INVALID_PARENT', error.code
    assert_equal 'building_uuid', error.details[:field]
  end

  def test_zone_space_across_floors_is_rejected
    data = build_valid_set
    second_floor = ElectroPro::Domain::Floor.new(
      building_uuid: @building_uuid,
      name: 'Upper',
      **common
    )
    other_space = ElectroPro::Domain::Space.new(
      floor_uuid: second_floor.entity_uuid,
      name: 'Bedroom',
      **common
    )
    link = ElectroPro::Domain::ZoneSpace.new(
      zone_uuid: @zone_uuid,
      space_uuid: other_space.entity_uuid,
      **common
    )
    validator = ElectroPro::Domain::SpatialHierarchyValidator.new(
      project: @project,
      buildings: data[:buildings],
      floors: data[:floors] + [second_floor],
      zones: data[:zones],
      spaces: data[:spaces] + [other_space],
      zone_spaces: [link]
    )

    error = assert_raises(ElectroPro::Errors::ValidationError) { validator.validate! }
    assert_equal 'SPATIAL_ZONE_SPACE_FLOOR_MISMATCH', error.code
  end

  def test_duplicate_active_zone_space_pair_is_rejected
    data = build_valid_set
    second_link = ElectroPro::Domain::ZoneSpace.new(
      zone_uuid: @zone_uuid,
      space_uuid: @space_uuid,
      **common
    )
    validator = ElectroPro::Domain::SpatialHierarchyValidator.new(
      project: @project,
      **data.merge(zone_spaces: data[:zone_spaces] + [second_link])
    )

    error = assert_raises(ElectroPro::Errors::ValidationError) { validator.validate! }
    assert_equal 'DOMAIN_INVARIANT_VIOLATION', error.code
  end

  def test_duplicate_entity_uuid_is_rejected
    data = build_valid_set
    duplicate = ElectroPro::Domain::Building.new(
      entity_uuid: data[:buildings].first.entity_uuid,
      name: 'Duplicate',
      **common
    )
    validator = ElectroPro::Domain::SpatialHierarchyValidator.new(
      project: @project,
      **data.merge(buildings: data[:buildings] + [duplicate])
    )

    error = assert_raises(ElectroPro::Errors::ValidationError) { validator.validate! }
    assert_equal 'DOMAIN_DUPLICATE_ENTITY', error.code
  end

  def test_active_child_of_deleted_parent_is_rejected
    data = build_valid_set
    deleted_building = ElectroPro::Domain::Building.new(
      entity_uuid: @building_uuid,
      name: 'House',
      deleted: true,
      deleted_at: @timestamp,
      deleted_revision: 1,
      **common
    )
    validator = ElectroPro::Domain::SpatialHierarchyValidator.new(
      project: @project,
      **data.merge(buildings: [deleted_building])
    )

    error = assert_raises(ElectroPro::Errors::ValidationError) { validator.validate! }
    assert_equal 'SPATIAL_INVALID_PARENT', error.code
  end

  def test_project_mismatch_is_rejected
    data = build_valid_set
    other_project_uuid = ElectroPro::Domain::UUID.generate
    wrong_project_building = ElectroPro::Domain::Building.new(
      project_uuid: other_project_uuid,
      name: 'Other project',
      created_at: @timestamp,
      updated_at: @timestamp
    )
    validator = ElectroPro::Domain::SpatialHierarchyValidator.new(
      project: @project,
      **data.merge(buildings: data[:buildings] + [wrong_project_building])
    )

    error = assert_raises(ElectroPro::Errors::ValidationError) { validator.validate! }
    assert_equal 'DOMAIN_INVARIANT_VIOLATION', error.code
    assert_equal 'project_uuid', error.details[:field]
  end
end
