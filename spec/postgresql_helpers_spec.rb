# frozen_string_literal: true

RSpec.describe "PostgreSQLHelpers" do
  describe ".env_flag?" do
    [nil, "", "   ", "0", "false", "FALSE", "no", "No"].each do |value|
      it "returns false for #{value.inspect}" do
        expect(PostgreSQLHelpers.env_flag?(value)).to be(false)
      end
    end

    %w[1 true yes].each do |value|
      it "returns true for #{value.inspect}" do
        expect(PostgreSQLHelpers.env_flag?(value)).to be(true)
      end
    end
  end
end
