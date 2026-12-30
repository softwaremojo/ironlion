# frozen_string_literal: true

require "prism"
require "active_support/core_ext/module/delegation"
require "rails/railtie"
require "generators/ironlion/install_generator"

RSpec.describe IronLion::UUID::Generators::InstallGenerator do
  let(:app_module) do
    mod = Module.new
    stub_const("SampleApp", mod)
    app_class = Class.new
    stub_const("SampleApp::Application", app_class)
    app_class
  end

  before do
    allow(Rails).to receive(:application).and_return(app_module.new)
  end

  it "generates a valid Ruby initializer and YAML model table" do
    Dir.mktmpdir do |dir|
      expect do
        described_class.start([], destination_root: dir)
      end.to output(/IronLion is set up/).to_stdout

      initializer = File.read(File.join(dir, "config/initializers/ironlion.rb"))
      expect(Prism.parse(initializer).success?).to be(true)
      expect(initializer).to include("sample_app_production")

      model_table = YAML.safe_load_file(File.join(dir, "config/ironlion.yml"))
      expect(model_table).to eq("models" => {})
    end
  end
end
