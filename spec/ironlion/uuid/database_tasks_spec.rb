# frozen_string_literal: true

require "active_record"
require "active_record/database_configurations"
require "active_support/core_ext/module/delegation"
require "rails/application"
require "ironlion/uuid/railtie"

RSpec.describe IronLion::UUID::DatabaseTasks do
  def db_config(name)
    ActiveRecord::DatabaseConfigurations::HashConfig.new("test", name, { adapter: "postgresql" })
  end

  def build_tasks(primary_pool, pools)
    base = Class.new do
      define_singleton_method(:migration_connection_pool) { primary_pool }
      define_singleton_method(:migrate) { |*_args, **_kwargs| :migrated }
      define_singleton_method(:load_schema) { |_db_config, *_args, **_kwargs| :loaded }
      define_singleton_method(:with_temporary_pool) { |config, &block| block.call(pools.fetch(config)) }
      private_class_method :with_temporary_pool
    end
    base.singleton_class.prepend(IronLion::UUID::DatabaseTasks)
    base
  end

  describe ".load_schema" do
    let(:primary_config) { db_config("primary") }
    let(:secondary_config) { db_config("secondary") }
    let(:primary_pool) { instance_double(ActiveRecord::ConnectionAdapters::ConnectionPool, db_config: primary_config) }
    let(:secondary_pool) do
      instance_double(ActiveRecord::ConnectionAdapters::ConnectionPool, db_config: secondary_config)
    end
    let(:tasks) { build_tasks(primary_pool, primary_config => primary_pool, secondary_config => secondary_pool) }

    before { allow(described_class).to receive(:install) }

    it "installs on the secondary db_config's pool rather than an unrelated primary pool" do
      expect(tasks.load_schema(secondary_config, :ruby, "db/secondary_schema.rb")).to eq(:loaded)
      expect(described_class).to have_received(:install).with(secondary_pool)
    end

    it "uses migration_connection_pool directly when db_config matches it" do
      expect(tasks.load_schema(primary_config, :ruby, "db/schema.rb")).to eq(:loaded)
      expect(described_class).to have_received(:install).with(primary_pool)
    end

    it "falls back to migration_connection_pool when db_config is nil" do
      expect(tasks.load_schema(nil)).to eq(:loaded)
      expect(described_class).to have_received(:install).with(primary_pool)
    end
  end

  describe ".migrate" do
    it "installs on migration_connection_pool after migrating" do
      primary_pool = instance_double(ActiveRecord::ConnectionAdapters::ConnectionPool, db_config: db_config("primary"))
      tasks = build_tasks(primary_pool, {})
      allow(described_class).to receive(:install)

      expect(tasks.migrate).to eq(:migrated)
      expect(described_class).to have_received(:install).with(primary_pool)
    end
  end

  describe ".install" do
    let(:connection) { instance_double(ActiveRecord::ConnectionAdapters::AbstractAdapter) }
    let(:pool) { instance_double(ActiveRecord::ConnectionAdapters::ConnectionPool) }
    let(:rails_app) { instance_double(Rails::Application, eager_load!: nil) }

    before do
      allow(pool).to receive(:with_connection).and_yield(connection)
      allow(Rails).to receive(:application).and_return(rails_app)
    end

    it "does nothing when IronLion::UUID is not configured" do
      allow(IronLion::UUID::Installer).to receive(:new)

      described_class.install(pool)

      expect(rails_app).not_to have_received(:eager_load!)
      expect(IronLion::UUID::Installer).not_to have_received(:new)
    end

    it "prints nothing when the installer report is empty" do
      IronLion::UUID.configure { tenant bits: 8 }
      report = IronLion::UUID::Installer::Report.new([], [])
      installer = instance_double(IronLion::UUID::Installer, call: report)
      allow(IronLion::UUID::Installer).to receive(:new).with(connection).and_return(installer)

      expect { described_class.install(pool) }.not_to output.to_stdout
      expect(rails_app).to have_received(:eager_load!)
    end

    it "prints the report when migrations are verbose and the report is non-empty" do
      IronLion::UUID.configure { tenant bits: 8 }
      report = IronLion::UUID::Installer::Report.new([%w[orders Order]], [["payments", "has default"]])
      installer = instance_double(IronLion::UUID::Installer, call: report)
      allow(IronLion::UUID::Installer).to receive(:new).with(connection).and_return(installer)
      allow(ActiveRecord::Migration).to receive(:verbose).and_return(true)

      expect { described_class.install(pool) }.to output("IronLion:\n#{report}\n").to_stdout
    end

    it "stays silent when migrations are not verbose" do
      IronLion::UUID.configure { tenant bits: 8 }
      report = IronLion::UUID::Installer::Report.new([%w[orders Order]], [["payments", "has default"]])
      installer = instance_double(IronLion::UUID::Installer, call: report)
      allow(IronLion::UUID::Installer).to receive(:new).with(connection).and_return(installer)
      allow(ActiveRecord::Migration).to receive(:verbose).and_return(false)

      expect { described_class.install(pool) }.not_to output.to_stdout
    end
  end
end
