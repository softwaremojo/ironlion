# frozen_string_literal: true

require "active_record"
require "active_support/core_ext/module/delegation"
require "rails/application"
require "rake"

RSpec.describe "ironlion rake tasks" do
  let(:rake) { Rake::Application.new }
  let(:task_path) { File.expand_path("../../../lib/ironlion/uuid/tasks/ironlion.rake", __dir__) }
  let(:connection) { instance_double(ActiveRecord::ConnectionAdapters::AbstractAdapter) }
  let(:pool) { instance_double(ActiveRecord::ConnectionAdapters::ConnectionPool) }
  let(:rails_app) { instance_double(Rails::Application, eager_load!: nil) }

  around do |example|
    previous = Rake.application
    Rake.application = rake
    example.run
  ensure
    Rake.application = previous
  end

  before do
    rake.define_task(Rake::Task, :environment)
    load task_path

    allow(pool).to receive(:with_connection).and_yield(connection)
    allow(ActiveRecord::Base).to receive(:connection_pool).and_return(pool)
    allow(Rails).to receive(:application).and_return(rails_app)
  end

  describe "ironlion:install" do
    it "prints a notice when no tables use IronLion ids yet" do
      report = IronLion::UUID::Installer::Report.new([], [])
      installer = instance_double(IronLion::UUID::Installer, call: report)
      allow(IronLion::UUID::Installer).to receive(:new).with(connection).and_return(installer)

      expect { rake["ironlion:install"].invoke }
        .to output("IronLion: installed; no tables use IronLion ids yet\n").to_stdout
      expect(rails_app).to have_received(:eager_load!)
    end

    it "prints the installer report when tables were installed or skipped" do
      report = IronLion::UUID::Installer::Report.new([%w[orders Order]], [["payments", "has default"]])
      installer = instance_double(IronLion::UUID::Installer, call: report)
      allow(IronLion::UUID::Installer).to receive(:new).with(connection).and_return(installer)

      expect { rake["ironlion:install"].invoke }
        .to output("IronLion:\n#{report}\n").to_stdout
      expect(rails_app).to have_received(:eager_load!)
    end
  end

  describe "ironlion:uninstall" do
    it "uninstalls IronLion functions and triggers via the installer" do
      installer = instance_double(IronLion::UUID::Installer, uninstall: nil)
      allow(IronLion::UUID::Installer).to receive(:new).with(connection).and_return(installer)

      rake["ironlion:uninstall"].invoke

      expect(installer).to have_received(:uninstall)
    end
  end
end
