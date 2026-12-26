# frozen_string_literal: true

require 'json'
require_relative '../shared/test_helpers'
require_relative '../shared/benchmark_helpers'
require_relative '../shared/result_helpers'

module ElectroProPrototype
  module P06Geometry
    PLACEMENT_COUNT = (ENV['ELECTROPRO_P06_PLACEMENTS'] || 1000).to_i
    TOLERANCE_MM = 0.01
    DICT_NAME = 'ElectroProPrototypeP06'

    module_function

    def run
      TestHelpers.assert_sketchup!
      model = TestHelpers.assert_blank_model!
      run_dir = ResultHelpers.create_run_directory('P-06_geometry')
      checks = []
      measurements = {}
      observations = {}

      surfaces = build_test_surfaces(model)
      observations[:surface_normals] = surfaces.map { |item| { name: item[:name], normal: vector_to_a(item[:normal]) } }

      TestHelpers.create_check(checks, 'units round-trip accuracy on 1000 coordinates') do
        errors = []
        values = Array.new(1000) { |index| index * 123.4567 }
        values.each do |mm|
          point = Geom::Point3d.new(mm.mm, (mm / 3.0).mm, (-mm / 7.0).mm)
          errors << (TestHelpers.mm_value(point.x) - mm).abs
          errors << (TestHelpers.mm_value(point.y) - (mm / 3.0)).abs
          errors << (TestHelpers.mm_value(point.z) - (-mm / 7.0)).abs
        end
        max_error = errors.max || 0.0
        TestHelpers.assert(max_error <= TOLERANCE_MM, "unit conversion error #{max_error} mm exceeds #{TOLERANCE_MM} mm")
        { max_error_mm: max_error, samples: errors.length }
      end

      TestHelpers.create_check(checks, 'raycast finds top-level wall/floor/ceiling surfaces with expected normals') do
        results = surfaces.map do |surface|
          hit = model.raytest([surface[:ray_origin], surface[:ray_direction]])
          TestHelpers.assert(hit && hit[0] && hit[1], "raycast missed surface #{surface[:name]}")
          face = find_face(hit[1])
          TestHelpers.assert(face, "no face in hit path for #{surface[:name]}")
          normal = world_normal(face, hit[1])
          dot = normal.dot(surface[:normal])
          TestHelpers.assert(dot > 0.99, "normal mismatch for #{surface[:name]}: dot=#{dot}")
          {
            name: surface[:name],
            hit_point_mm: point_to_mm(hit[0]),
            normal: vector_to_a(normal),
            expected_normal: vector_to_a(surface[:normal]),
            dot: dot
          }
        end
        { results: results }
      end

      TestHelpers.create_check(checks, 'raycast resolves nested group face and instance path') do
        nested = surfaces.find { |item| item[:name] == 'nested_wall' }
        TestHelpers.assert(nested, 'nested surface not initialized')
        hit = model.raytest([nested[:ray_origin], nested[:ray_direction]])
        TestHelpers.assert(hit && hit[1], 'raycast missed nested group wall')
        face = find_face(hit[1])
        normal = face ? world_normal(face, hit[1]) : nil
        dot = normal ? normal.dot(nested[:normal]) : nil
        TestHelpers.assert(face && dot && dot > 0.99, 'nested face normal mismatch')
        {
          hit_point_mm: point_to_mm(hit[0]),
          path_classes: hit[1].map { |entity| entity.class.name },
          normal: vector_to_a(normal),
          dot: dot
        }
      end

      definition = build_symbol_definition(model)
      root = model.entities.add_group
      root.name = 'P06_Root'
      placement_seconds, placements = BenchmarkHelpers.measure_seconds do
        place_components(model, root, definition, surfaces)
      end
      measurements[:placements] = {
        count: placements.length,
        seconds: placement_seconds,
        per_placement_ms: placements.empty? ? nil : (placement_seconds * 1000.0 / placements.length)
      }

      TestHelpers.create_check(checks, '1000 placements have position error <= 0.01 mm') do
        max_error = placements.map { |item| item[:position_error_mm] }.max || 0.0
        TestHelpers.assert_equal(PLACEMENT_COUNT, placements.length, 'unexpected placement count')
        TestHelpers.assert(max_error <= TOLERANCE_MM, "placement position error #{max_error} mm exceeds tolerance")
        { max_error_mm: max_error, count: placements.length }
      end

      TestHelpers.create_check(checks, '1000 placements have expected surface orientation') do
        min_dot = placements.map { |item| item[:normal_dot] }.min || 0.0
        TestHelpers.assert(min_dot > 0.99, "orientation dot #{min_dot} below threshold")
        { min_normal_dot: min_dot, count: placements.length }
      end

      TestHelpers.create_check(checks, 'mirrored and scaled instance transforms are observed') do
        origin = Geom::Point3d.new(100.mm, 100.mm, 100.mm)
        transform = Geom::Transformation.translation(origin.to_a) * Geom::Transformation.scaling(-1.0, 1.0, 1.0)
        mirrored_instance = root.entities.add_instance(definition, transform)
        mirrored_instance.set_attribute(DICT_NAME, 'role', 'mirrored_probe')
        world_origin = mirrored_instance.transformation.origin
        x_axis = mirrored_instance.transformation.xaxis
        observations[:mirrored_probe] = {
          origin_mm: point_to_mm(world_origin),
          x_axis: vector_to_a(x_axis),
          determinant_negative: transform.xaxis.dot(transform.yaxis.cross(transform.zaxis)) < 0
        }
        observations[:mirrored_probe]
      end

      skp_path = File.join(run_dir, 'P-06_geometry_test.skp')
      TestHelpers.assert_safe_output_path!(skp_path, run_dir)
      save_seconds, saved = BenchmarkHelpers.measure_seconds { model.save(skp_path) }
      measurements[:save] = {
        seconds: save_seconds,
        saved: saved,
        file_bytes: BenchmarkHelpers.file_size_bytes(skp_path)
      }

      data = {
        placement_count: PLACEMENT_COUNT,
        tolerance_mm: TOLERANCE_MM,
        measurements: measurements,
        observations: observations,
        sample_placements: placements.first(5),
        notes: [
          'Position error is measured in millimeters after SketchUp internal unit conversion.',
          'Mirrored/scaled instances are recorded as observed behaviour, not assumed to be supported uniformly.'
        ]
      }
      summary = ResultHelpers.write_run_result('P-06_geometry', run_dir, checks, data)
      ResultHelpers.output("P-06 geometry results written to #{run_dir}")
      summary
    end

    def build_test_surfaces(model)
      floor_normal = Geom::Vector3d.new(0, 0, 1)
      wall_normal = Geom::Vector3d.new(0, -1, 0)
      ceiling_normal = Geom::Vector3d.new(0, 0, -1)

      floor_group = model.entities.add_group
      floor_group.name = 'P06_Floor'
      floor_face = add_oriented_face(floor_group, [
        [0, 0, 0], [10.m, 0, 0], [10.m, 10.m, 0], [0, 10.m, 0]
      ], floor_normal)

      wall_group = model.entities.add_group
      wall_group.name = 'P06_Wall'
      wall_face = add_oriented_face(wall_group, [
        [0, 0, 4.m], [10.m, 0, 4.m], [10.m, 0, 0], [0, 0, 0]
      ], wall_normal)

      ceiling_group = model.entities.add_group
      ceiling_group.name = 'P06_Ceiling'
      ceiling_face = add_oriented_face(ceiling_group, [
        [0, 0, 3.m], [10.m, 0, 3.m], [10.m, 10.m, 3.m], [0, 10.m, 3.m]
      ], ceiling_normal)

      nested_group = model.entities.add_group
      nested_group.name = 'P06_Nested_Wall_Group'
      nested_group.transform!(Geom::Transformation.translation([0, 5.m, 0]))
      nested_face = add_oriented_face(nested_group, [
        [0, 0, 4.m], [10.m, 0, 4.m], [10.m, 0, 0], [0, 0, 0]
      ], wall_normal)

      [
        {
          name: 'floor', group: floor_group, face: floor_face, normal: floor_normal,
          ray_origin: Geom::Point3d.new(5.m, 5.m, 10.m),
          ray_direction: Geom::Vector3d.new(0, 0, -1)
        },
        {
          name: 'wall', group: wall_group, face: wall_face, normal: wall_normal,
          ray_origin: Geom::Point3d.new(5.m, 10.m, 2.m),
          ray_direction: Geom::Vector3d.new(0, -1, 0)
        },
        {
          name: 'ceiling', group: ceiling_group, face: ceiling_face, normal: ceiling_normal,
          ray_origin: Geom::Point3d.new(5.m, 5.m, 1.m),
          ray_direction: Geom::Vector3d.new(0, 0, 1)
        },
        {
          name: 'nested_wall', group: nested_group, face: nested_face, normal: wall_normal,
          ray_origin: Geom::Point3d.new(5.m, 10.m, 2.m),
          ray_direction: Geom::Vector3d.new(0, -1, 0)
        }
      ]
    end

    def add_oriented_face(group, points, expected_normal)
      face = group.entities.add_face(points)
      TestHelpers.assert(face, 'failed to create test face')
      if face.respond_to?(:normal) && face.normal.dot(expected_normal) < 0
        face.reverse! if face.respond_to?(:reverse!)
      end
      face
    end

    def build_symbol_definition(model)
      definition = model.definitions.add('P06_Symbol_Prototype')
      definition.entities.add_line([0, 0, 0], [5.mm, 0, 0])
      definition.entities.add_line([0, 0, 0], [0, 5.mm, 0])
      definition
    end

    def place_components(_model, root, definition, surfaces)
      surfaces_for_placement = surfaces.reject { |item| item[:name] == 'nested_wall' }
      Array.new(PLACEMENT_COUNT) do |index|
        surface = surfaces_for_placement[index % surfaces_for_placement.length]
        hit = raytest_for_surface(surface, index)
        TestHelpers.assert(hit && hit[0], "raycast missed during placement #{index}")
        hit_point = hit[0]
        normal = surface[:normal].normalize
        offset_mm = (index % 5) * 10.0
        expected_position = hit_point + normal * offset_mm.mm
        transform = Geom::Transformation.axes(
          expected_position,
          *basis_axes(normal)
        )
        instance = root.entities.add_instance(definition, transform)
        instance.set_attribute(DICT_NAME, 'placement_index', index)
        instance.set_attribute(DICT_NAME, 'surface', surface[:name])
        actual_origin = instance.transformation.origin
        position_error = distance_mm(expected_position, actual_origin)
        local_z_dot = instance.transformation.zaxis.normalize.dot(normal)
        {
          index: index,
          surface: surface[:name],
          expected_mm: point_to_mm(expected_position),
          actual_mm: point_to_mm(actual_origin),
          position_error_mm: position_error,
          normal_dot: local_z_dot
        }
      end
    end

    def raytest_for_surface(surface, index)
      point = surface[:ray_origin].clone
      # Spread rays across the face area while keeping them inside the test geometry.
      case surface[:name]
      when 'floor', 'ceiling'
        point.x = (1.m + (index % 90) * 0.1.m)
        point.y = (1.m + ((index / 90) % 90) * 0.1.m)
      when 'wall'
        point.x = (1.m + (index % 90) * 0.1.m)
        point.z = (0.5.m + ((index / 90) % 40) * 0.05.m)
      else
        point.x = (1.m + (index % 90) * 0.1.m)
        point.z = (0.5.m + ((index / 90) % 40) * 0.05.m)
      end
      surface[:group] # keep reference clear for reader; actual ray uses surface direction only
      TestHelpers.assert_sketchup!
      Sketchup.active_model.raytest([point, surface[:ray_direction]])
    end

    def basis_axes(normal)
      z_axis = normal.normalize
      reference = z_axis.z.abs > 0.9 ? Geom::Vector3d.new(0, 1, 0) : Geom::Vector3d.new(0, 0, 1)
      x_axis = reference.cross(z_axis).normalize
      y_axis = z_axis.cross(x_axis).normalize
      [x_axis, y_axis, z_axis]
    end

    def find_face(path)
      path.reverse.find { |entity| entity.respond_to?(:normal) && entity.respond_to?(:vertices) }
    end

    def world_normal(face, path)
      normal = face.normal
      path.each do |entity|
        next if entity.equal?(face)
        next unless entity.respond_to?(:transformation)

        normal = normal.transform(entity.transformation)
      end
      normal.normalize
    end

    def distance_mm(point_a, point_b)
      dx = TestHelpers.mm_value(point_a.x) - TestHelpers.mm_value(point_b.x)
      dy = TestHelpers.mm_value(point_a.y) - TestHelpers.mm_value(point_b.y)
      dz = TestHelpers.mm_value(point_a.z) - TestHelpers.mm_value(point_b.z)
      Math.sqrt(dx * dx + dy * dy + dz * dz)
    end

    def point_to_mm(point)
      {
        x: TestHelpers.mm_value(point.x),
        y: TestHelpers.mm_value(point.y),
        z: TestHelpers.mm_value(point.z)
      }
    end

    def vector_to_a(vector)
      [vector.x, vector.y, vector.z]
    end
  end
end

unless ENV['ELECTROPRO_PROTO_NO_AUTORUN'] == '1'
  ElectroProPrototype::P06Geometry.run
end
