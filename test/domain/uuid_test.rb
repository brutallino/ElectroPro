# frozen_string_literal: true

require_relative '../test_helper'

class UUIDTest < Minitest::Test
  def test_generate_returns_canonical_lowercase_uuid_v4
    uuid = ElectroPro::Domain::UUID.generate

    assert_match(ElectroPro::Domain::UUID::V4_PATTERN, uuid)
    assert_equal uuid, uuid.downcase
    assert ElectroPro::Domain::UUID.valid?(uuid)
  end

  def test_valid_rejects_non_v4_and_uppercase_values
    refute ElectroPro::Domain::UUID.valid?('not-a-uuid')
    refute ElectroPro::Domain::UUID.valid?('7C8F2B1E-3A4D-4E5F-9A10-112233445566')
    refute ElectroPro::Domain::UUID.valid?(nil)
    refute ElectroPro::Domain::UUID.valid?('7c8f2b1e-3a4d-1e5f-9a10-112233445566')
  end
end
